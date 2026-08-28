require "rails_helper"

RSpec.describe "Moderation (P0-10)", type: :request do
  let(:reporter) { create(:person, full_name: "Reporting Person") }
  let(:admin) { create(:person, :admin, full_name: "Admin Person") }

  # let!, not let: several examples only reference this inside a matcher or an
  # `expect { }` block, so a lazy let would create the person AFTER the thing
  # being measured had already run.
  let!(:subject_person) { create(:person, full_name: "Reported Person", headline: "Findable headline") }

  describe "reporting (AC 1)" do
    before { sign_in_as(reporter) }

    it "accepts a reason from the fixed list" do
      expect {
        post reports_path, params: { type: "Person", id: subject_person.id, reason: "impersonation" }
      }.to change(Report, :count).by(1)

      expect(Report.last).to have_attributes(reason: "impersonation", state: "open")
    end

    it "accepts free text alongside the reason" do
      post reports_path, params: {
        type: "Person", id: subject_person.id, reason: "inaccurate",
        details: "The cohort is wrong — they were WS21, not WS22."
      }

      expect(Report.last.details).to include("WS21")
    end

    it "insists on detail when the reason is 'other'" do
      expect {
        post reports_path, params: { type: "Person", id: subject_person.id, reason: "other" }
      }.not_to change(Report, :count)
    end

    it "can report a project too" do
      project = create(:project)

      expect {
        post reports_path, params: { type: "Project", id: project.id, reason: "spam" }
      }.to change(Report, :count).by(1)
    end

    # AC 2. Pushed on creation rather than left in a queue nobody is told about.
    it "notifies a named administrator" do
      expect {
        post reports_path, params: { type: "Person", id: subject_person.id, reason: "abusive" }
      }.to have_enqueued_mail(ModerationMailer, :new_report)
    end
  end

  describe "the admin queue" do
    it "is invisible to an ordinary member — as a 404, not a 403" do
      sign_in_as(reporter)

      get admin_reports_path

      expect(response).to have_http_status(:not_found)
    end

    it "is visible to a moderator" do
      sign_in_as(admin)

      get admin_reports_path

      expect(response).to have_http_status(:ok)
    end

    it "keeps the audit log to admins only" do
      moderator = create(:person).tap { |p| p.grant_role!("moderator") }
      sign_in_as(moderator)

      get admin_audit_index_path

      expect(response).to have_http_status(:not_found)
    end
  end

  # AC 3: suspend from search WITHOUT deleting data.
  describe "suspension" do
    before { sign_in_as(admin) }

    it "removes the profile from search" do
      viewer = create(:person)
      expect(Search::Query.call(viewer: viewer, filters: { q: "Findable" }).people).to include(subject_person)

      post admin_suspend_person_path(person_id: subject_person.id), params: { reason: "Impersonation upheld" }

      expect(Search::Query.call(viewer: viewer, filters: { q: "Findable" }).people).not_to include(subject_person)
    end

    it "deletes nothing" do
      expect {
        post admin_suspend_person_path(person_id: subject_person.id), params: { reason: "spam" }
      }.not_to change(Person, :count)

      expect(subject_person.reload.headline).to eq("Findable headline")
    end

    it "ends their live sessions, so suspension is not merely cosmetic" do
      sign_in_as(subject_person)
      expect(Session.where(person: subject_person).active.count).to eq(1)

      sign_in_as(admin)
      post admin_suspend_person_path(person_id: subject_person.id), params: { reason: "spam" }

      expect(Session.where(person: subject_person).active.count).to eq(0)
    end

    it "is reversible" do
      post admin_suspend_person_path(person_id: subject_person.id), params: { reason: "mistake" }
      post admin_unsuspend_person_path(person_id: subject_person.id), params: { reason: "resolved" }

      expect(subject_person.reload.suspended?).to be(false)
    end

    it "cannot be done by an ordinary member" do
      sign_in_as(reporter)

      post admin_suspend_person_path(person_id: subject_person.id), params: { reason: "because" }

      expect(subject_person.reload.suspended?).to be(false)
    end
  end

  # AC 4: every administrator action logged with actor, timestamp and reason.
  describe "the audit trail" do
    before { sign_in_as(admin) }

    it "records a suspension with who, what and why" do
      expect {
        post admin_suspend_person_path(person_id: subject_person.id), params: { reason: "Impersonation upheld" }
      }.to change(AdminAuditEvent, :count).by(1)

      expect(AdminAuditEvent.last).to have_attributes(
        action: "suspend_person",
        actor_name: "Admin Person",
        target_label: "Reported Person",
        reason: "Impersonation upheld"
      )
    end

    it "records a reinstatement too" do
      post admin_suspend_person_path(person_id: subject_person.id), params: { reason: "x" }

      expect {
        post admin_unsuspend_person_path(person_id: subject_person.id), params: { reason: "Appeal upheld" }
      }.to change(AdminAuditEvent, :count).by(1)
    end

    it "records resolving a report" do
      report = Report.create!(reporter: reporter, reportable: subject_person, reason: "spam")

      expect {
        post resolve_admin_report_path(report), params: { state: "dismissed", resolution: "No case to answer" }
      }.to change(AdminAuditEvent, :count).by(1)

      expect(report.reload.state).to eq("dismissed")
      expect(report.handled_by).to eq(admin)
    end
  end
end
