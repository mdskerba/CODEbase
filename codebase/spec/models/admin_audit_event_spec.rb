require "rails_helper"

# P0-10 AC 4: "All administrator actions are logged immutably with actor,
# timestamp, and reason."
RSpec.describe AdminAuditEvent do
  let(:admin) { create(:person, :admin, full_name: "Admin Person") }
  let(:target) { create(:person, full_name: "Target Person") }

  it "records who did what to whom, and why" do
    event = described_class.record!(action: described_class::SUSPEND_PERSON, actor: admin,
      target: target, reason: "Impersonation report upheld")

    expect(event).to have_attributes(
      action: "suspend_person",
      actor_name: "Admin Person",
      target_label: "Target Person",
      reason: "Impersonation report upheld"
    )
    expect(event.created_at).to be_present
  end

  # The important part. A Ruby-level `readonly?` would be trivially bypassed by
  # update_column, update_all, or a console session — so the guarantee lives in
  # the database, and this spec goes around Active Record to prove it.
  describe "immutability, enforced by the database" do
    let!(:event) do
      described_class.record!(action: described_class::SUSPEND_PERSON, actor: admin,
        target: target, reason: "Original reason")
    end

    # A failed statement aborts the surrounding transaction, so each attempt
    # runs inside its own savepoint — otherwise the first failure would poison
    # every later assertion in the example.
    def attempt
      described_class.transaction(requires_new: true) { yield }
    rescue ActiveRecord::StatementInvalid => e
      e
    end

    it "rejects an UPDATE issued in raw SQL" do
      error = attempt do
        described_class.connection.execute(
          described_class.sanitize_sql([ "UPDATE admin_audit_events SET reason = 'rewritten' WHERE id = ?", event.id ])
        )
      end

      expect(error).to be_a(ActiveRecord::StatementInvalid)
      expect(error.message).to match(/append-only/)
    end

    it "rejects a DELETE issued in raw SQL" do
      error = attempt do
        described_class.connection.execute(
          described_class.sanitize_sql([ "DELETE FROM admin_audit_events WHERE id = ?", event.id ])
        )
      end

      expect(error).to be_a(ActiveRecord::StatementInvalid)
      expect(error.message).to match(/append-only/)
    end

    it "rejects update_all, which bypasses the model entirely" do
      error = attempt { described_class.where(id: event.id).update_all(reason: "rewritten") }

      expect(error).to be_a(ActiveRecord::StatementInvalid)
    end

    it "leaves the original intact after a failed rewrite" do
      attempt { described_class.where(id: event.id).update_all(reason: "rewritten") }

      expect(described_class.find(event.id).reason).to eq("Original reason")
    end

    it "also refuses at the model level, so the error arrives early" do
      expect { event.update!(reason: "rewritten") }.to raise_error(ActiveRecord::ReadOnlyRecord)
    end
  end

  # An administrator who later erases their own account must not take the
  # record of their moderation decisions with them.
  describe "outliving the actor" do
    it "keeps the actor's name after the actor is erased" do
      described_class.record!(action: described_class::SUSPEND_PERSON, actor: admin,
        target: target, reason: "Upheld")

      Privacy::Eraser.new(admin).call

      event = described_class.last
      expect(event.actor_name).to eq("Admin Person")
      expect(event.actor_id).to be_nil
    end

    it "keeps the decision itself intact" do
      described_class.record!(action: described_class::SUSPEND_PERSON, actor: admin,
        target: target, reason: "Upheld")

      Privacy::Eraser.new(admin).call

      expect(described_class.last).to have_attributes(
        action: "suspend_person", reason: "Upheld", target_label: "Target Person"
      )
    end

    # Severing the actor link is the ONLY update the trigger permits. Anything
    # that also changes the content is still rejected, so this cannot be used
    # as a back door to rewrite history.
    it "does not let a nullifying update smuggle in a content change" do
      event = described_class.record!(action: described_class::SUSPEND_PERSON, actor: admin,
        target: target, reason: "Upheld")

      error = begin
        described_class.transaction(requires_new: true) do
          described_class.connection.execute(
            described_class.sanitize_sql([
              "UPDATE admin_audit_events SET actor_id = NULL, reason = 'rewritten' WHERE id = ?",
              event.id
            ])
          )
        end
      rescue ActiveRecord::StatementInvalid => e
        e
      end

      expect(error).to be_a(ActiveRecord::StatementInvalid)
      expect(described_class.find(event.id).reason).to eq("Upheld")
    end
  end
end
