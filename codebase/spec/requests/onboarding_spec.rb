require "rails_helper"

# P0-5. The acceptance criteria are unusually specific about what must remain
# possible, so these are written as those criteria rather than as a happy path.
RSpec.describe "Onboarding", type: :request do
  let(:person) { create(:person, full_name: "New Member", programme: nil, cohort: nil, headline: nil) }
  let!(:cohort) { create(:semester, season: "winter", year: 2022) }

  before { sign_in_as(person) }

  describe "the shape of the flow (AC 1)" do
    it "is at most four steps" do
      expect(OnboardingController::STEPS.length).to be <= 4
    end

    it "renders each step" do
      OnboardingController::STEPS.each do |step|
        get onboarding_path(step: step)

        expect(response).to have_http_status(:ok), "step #{step} did not render"
      end
    end

    it "falls back to the first step rather than erroring on a bogus one" do
      get onboarding_path(step: "not-a-step")

      expect(response).to have_http_status(:ok)
    end

    it "keeps the directory reachable throughout" do
      get onboarding_path

      # No redirect away from the directory: a member mid-onboarding is a
      # member, not a half-created account.
      get root_path
      expect(response).to have_http_status(:ok)
    end
  end

  describe "skipping" do
    it "moves to the next step without writing anything" do
      # last_seen_at is bookkeeping for the dormancy check, not profile data.
      expect {
        post onboarding_skip_path(step: "identity")
      }.not_to change { person.reload.attributes.except("updated_at", "last_seen_at") }

      expect(response).to redirect_to(onboarding_path(step: "programme"))
    end

    it "lands on the directory after the last step" do
      post onboarding_skip_path(step: OnboardingController::STEPS.last)

      expect(response).to redirect_to(root_path)
    end

    it "can bail out entirely at any point" do
      post onboarding_finish_path

      expect(response).to redirect_to(root_path)
    end
  end

  # AC 5, and the resolution of the P0-2 / P0-5 tension recorded in the profile
  # migration: skipping everything leaves a real, findable profile — just an
  # incomplete one.
  describe "skipping the entire flow (AC 5)" do
    before do
      OnboardingController::STEPS.each { |step| post onboarding_skip_path(step: step) }
      person.reload
    end

    it "leaves a valid profile" do
      expect(person).to be_valid
      expect(person).to be_persisted
    end

    it "leaves it listed rather than hidden" do
      expect(Person.listed).to include(person)
    end

    it "leaves it renderable without gaps or exceptions" do
      payload = PersonPresenter.new(person, viewer: create(:person)).as_json

      expect(payload[:fullName]).to eq("New Member")
      expect(payload.values).not_to include("")
    end

    it "records the profile as incomplete, which is what the freshness loop works on" do
      expect(person.completeness).to be < 100
    end
  end

  describe "filling a step in" do
    it "saves and advances" do
      patch onboarding_path(step: "programme"),
        params: { profile: { programme: "se", cohort_id: cohort.id } }

      expect(person.reload).to have_attributes(programme: "se", cohort_id: cohort.id)
      expect(response).to redirect_to(onboarding_path(step: "work"))
    end

    it "counts as confirming the profile is current (P0-7)" do
      expect {
        patch onboarding_path(step: "work"), params: { profile: { headline: "Building a thing" } }
      }.to change { person.reload.freshness_confirmed_at }.from(nil)
    end

    it "caps can_help_with at five rather than erroring" do
      patch onboarding_path(step: "help"),
        params: { profile: { can_help_with: %w[a b c d e f g] } }

      expect(person.reload.can_help_with.length).to eq(Person::MAX_CAN_HELP_WITH)
    end

    it "ignores a looking_for value outside the vocabulary" do
      patch onboarding_path(step: "help"),
        params: { profile: { looking_for: [ "co-founder", "world-domination" ] } }

      expect(person.reload.looking_for).to eq([ "co-founder" ])
    end

    it "routes skills through the shared tag vocabulary so they dedupe (P0-2 AC 4)" do
      create(:tag, kind: "tech", label: "React", curated: true)

      patch onboarding_path(step: "help"), params: { profile: { skills: [ "react", "REACT" ] } }

      expect(person.reload.skill_tags.map(&:label)).to eq([ "React" ])
      expect(Tag.where(kind: "tech", slug: "react").count).to eq(1)
    end
  end

  describe "programme and cohort are chosen, never typed (AC 3)" do
    it "refuses a programme outside the enumerated set" do
      patch onboarding_path(step: "programme"), params: { profile: { programme: "underwater-basketry" } }

      expect(person.reload.programme).to be_nil
    end
  end
end
