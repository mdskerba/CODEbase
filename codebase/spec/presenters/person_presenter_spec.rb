require "rails_helper"

# THE most important spec file in this codebase.
#
# Every person rendered to any screen goes through this presenter. If it is
# wrong, a member who set a field to "hidden" has it shown anyway — which is
# both a broken promise and, since the legal basis here is consent, a
# processing purpose nobody agreed to.
#
# P0-2 AC 2: every optional field has an independent visibility toggle
#            (all members / alumni only / hidden).
# P0-6 AC 2: the recipient's email address is never rendered in the UI or
#            exposed via any API response.
RSpec.describe PersonPresenter do
  let(:city) { create(:city, :berlin) }
  let(:cohort) { create(:semester, season: "winter", year: 2022) }

  let(:subject_person) do
    create(:person,
      full_name: "Subject Person",
      headline: "Building a thing",
      bio: "A longer description.",
      pronouns: "they/them",
      programme: "se",
      cohort: cohort,
      city: city,
      country: "Germany",
      current_role_title: "Engineer",
      current_role_org: "ACME",
      can_help_with: [ "React Native", "German freelancing" ],
      looking_for: [ "co-founder" ],
      links: { "github" => "https://github.com/example" },
      contact_email: "subject@code.berlin")
  end

  let(:student) { create(:person, status: "student") }
  let(:alumnus) { create(:person, status: "alumnus") }
  let(:admin) { create(:person, :admin) }

  def render_for(viewer)
    described_class.new(subject_person, viewer: viewer).as_json
  end

  describe "contact_email" do
    # This is the one that must never regress. The relay works precisely
    # because the address is not in the payload.
    it "never appears, for any viewer, under any visibility setting" do
      [ subject_person, student, alumnus, admin, nil ].each do |viewer|
        payload = render_for(viewer).to_json

        expect(payload).not_to include("subject@code.berlin"),
          "contact_email leaked to viewer #{viewer&.full_name || 'anonymous'}"
        expect(payload).not_to include("contactEmail")
      end
    end

    # There is no visibility level at which the relay address is renderable, so
    # the model refuses to record a toggle for it at all rather than accepting
    # one and quietly ignoring it.
    it "cannot even be given a visibility setting" do
      subject_person.field_visibility = { "contact_email" => "all_members" }

      expect(subject_person).not_to be_valid
      expect(subject_person.errors[:field_visibility].join).to match(/cannot control/)
    end
  end

  describe "default visibility" do
    it "shows the profile to any signed-in member" do
      payload = render_for(student)

      expect(payload[:fullName]).to eq("Subject Person")
      expect(payload[:headline]).to eq("Building a thing")
      expect(payload[:programme]).to eq("se")
    end
  end

  describe "hidden fields" do
    before { subject_person.update!(field_visibility: { "bio" => "hidden", "city" => "hidden" }) }

    it "omits them from another member's view" do
      payload = render_for(student)

      expect(payload).not_to have_key(:bio)
      expect(payload).not_to have_key(:city)
    end

    it "omits them from an alumnus's view too — hidden means hidden" do
      expect(render_for(alumnus)).not_to have_key(:bio)
    end

    it "omits them from an administrator's view of the profile" do
      # Moderation acts on reports and suspension, not on reading private
      # fields. An admin has no business seeing a field set to hidden.
      expect(render_for(admin)).not_to have_key(:bio)
    end

    it "still shows them to the owner, who needs to edit them" do
      payload = render_for(subject_person)

      expect(payload[:bio]).to eq("A longer description.")
    end
  end

  describe "alumni-only fields" do
    before { subject_person.update!(field_visibility: { "current_role" => "alumni_only" }) }

    it "hides them from a current student" do
      expect(render_for(student)).not_to have_key(:currentRole)
    end

    it "shows them to an alumnus" do
      expect(render_for(alumnus)[:currentRole]).to include(title: "Engineer", org: "ACME")
    end

    it "shows them to the owner" do
      expect(render_for(subject_person)[:currentRole]).to be_present
    end
  end

  describe "per-link visibility (P0-2: links have a per-field toggle)" do
    it "can hide one link while showing another" do
      subject_person.update!(
        links: { "github" => "https://github.com/x", "linkedin" => "https://linkedin.com/in/x" },
        field_visibility: { "links.linkedin" => "hidden" }
      )

      payload = render_for(student)

      expect(payload[:links]).to have_key(:github)
      expect(payload[:links]).not_to have_key(:linkedin)
    end
  end

  describe "status suppression (story 14)" do
    it "omits status entirely when the member has hidden it" do
      subject_person.update!(status_hidden: true)

      expect(render_for(student)).not_to have_key(:status)
    end

    it "still tells the owner what it is" do
      subject_person.update!(status_hidden: true)

      expect(render_for(subject_person)[:status]).to eq("student")
    end
  end

  describe "profile completeness" do
    it "is shown to the owner" do
      expect(render_for(subject_person)).to have_key(:completeness)
    end

    # P0-2 AC 5: completeness is owner-only. Publishing it would turn a
    # directory into a leaderboard on a small campus.
    it "is never shown to anyone else" do
      [ student, alumnus, admin ].each do |viewer|
        expect(render_for(viewer)).not_to have_key(:completeness)
      end

      # An anonymous viewer gets no payload at all, so there is nothing to leak.
      expect(render_for(nil)).to be_nil
    end
  end

  describe "suspended members (P0-10)" do
    before { subject_person.update!(suspended_at: Time.current) }

    it "renders nothing to an ordinary member" do
      expect(described_class.new(subject_person, viewer: student).as_json).to be_nil
    end

    it "is still visible to a moderator, who has to act on the report" do
      moderator = create(:person).tap { |p| p.grant_role!("moderator") }

      expect(described_class.new(subject_person, viewer: moderator).as_json).to be_present
    end
  end

  describe "an anonymous viewer" do
    # NG5 means this should be unreachable, but the presenter is the last line
    # of defence and must not depend on that.
    it "gets nothing at all" do
      expect(described_class.new(subject_person, viewer: nil).as_json).to be_nil
    end
  end

  describe "a profile with only the minimum" do
    let(:sparse) { create(:person, full_name: "Sparse Person") }

    # P0-2 AC 1: optional fields can be empty and the profile still renders
    # without visible gaps.
    it "renders without raising and without empty keys" do
      payload = described_class.new(sparse, viewer: student).as_json

      expect(payload[:fullName]).to eq("Sparse Person")
      expect(payload.values).not_to include("")
      expect(payload).not_to have_key(:headline)
      expect(payload).not_to have_key(:bio)
    end
  end

  describe "the full visibility matrix" do
    OPTIONAL_FIELDS = %w[
      pronouns headline bio city current_role skills can_help_with looking_for links
      graduation_semester
    ].freeze

    VIEWERS = { student: :student, alumnus: :alumnus, owner: :owner }.freeze

    # Exhaustive rather than representative: the failure mode here is one
    # field being forgotten, which a sampled test would not catch.
    OPTIONAL_FIELDS.each do |field|
      context "when #{field} is hidden" do
        it "is absent for every viewer except the owner" do
          subject_person.update!(field_visibility: { field => "hidden" })

          key = field.camelize(:lower).to_sym

          expect(render_for(student)).not_to have_key(key), "#{field} leaked to a student"
          expect(render_for(alumnus)).not_to have_key(key), "#{field} leaked to an alumnus"
          expect(render_for(admin)).not_to have_key(key), "#{field} leaked to an admin"
        end
      end

      context "when #{field} is alumni_only" do
        it "is absent for a current student" do
          subject_person.update!(field_visibility: { field => "alumni_only" })

          expect(render_for(student)).not_to have_key(field.camelize(:lower).to_sym),
            "#{field} leaked to a current student"
        end
      end
    end
  end
end
