require "rails_helper"

# P0-7. §2.3: "Without something in this category, I would predict this project
# is dead by month five."
RSpec.describe Retention::Freshness do
  let(:person) { create(:person, headline: "Building a thesis finder") }

  def prompt_for(subject) = described_class.new(subject).prompt

  describe "when the prompt appears (AC 1)" do
    it "stays quiet for a profile confirmed recently" do
      person.update!(freshness_confirmed_at: 10.days.ago)

      expect(prompt_for(person)).to be_nil
    end

    it "appears once the profile is older than 180 days" do
      person.update!(freshness_confirmed_at: 200.days.ago)

      expect(prompt_for(person.reload)).to be_present
    end

    it "quotes their own headline back, so the question is answerable in a second" do
      person.update!(freshness_confirmed_at: 200.days.ago)

      expect(prompt_for(person.reload).headline).to include("Building a thesis finder")
    end

    it "falls back to a generic question when there is no headline" do
      person.update!(headline: nil, freshness_confirmed_at: 200.days.ago)

      expect(prompt_for(person.reload).headline).to eq("Is your profile still accurate?")
    end
  end

  describe "dismissal (AC 1: at most once per 30 days regardless of dismissals)" do
    before { person.update!(freshness_confirmed_at: 200.days.ago) }

    it "goes quiet after being dismissed" do
      described_class.new(person).dismiss!

      expect(prompt_for(person.reload)).to be_nil
    end

    it "stays quiet for 30 days" do
      described_class.new(person).dismiss!

      travel 29.days do
        expect(prompt_for(person.reload)).to be_nil
      end
    end

    it "comes back after 30 days" do
      described_class.new(person).dismiss!

      travel 31.days do
        expect(prompt_for(person.reload)).to be_present
      end
    end

    it "does not reset the clock by being dismissed repeatedly" do
      described_class.new(person).dismiss!

      travel 31.days do
        # A second dismissal starts its own 30 days — but the point is that
        # dismissing does not make it appear MORE often.
        expect(prompt_for(person.reload)).to be_present
        described_class.new(person.reload).dismiss!
        expect(prompt_for(person.reload)).to be_nil
      end
    end
  end

  # AC 2. One tap, no form.
  describe "confirming" do
    it "marks the profile current without touching anything else" do
      person.update!(freshness_confirmed_at: 200.days.ago)

      expect { described_class.new(person).confirm! }
        .to change { person.reload.freshness_confirmed_at }

      expect(person.reload.headline).to eq("Building a thesis finder")
    end

    it "silences the prompt" do
      person.update!(freshness_confirmed_at: 200.days.ago)
      described_class.new(person).confirm!

      expect(prompt_for(person.reload)).to be_nil
    end
  end

  # AC 3: marked and demoted, never hidden and never deleted.
  describe "an 18-month-old profile" do
    let(:stale) { create(:person).tap { |p| p.update_columns(freshness_confirmed_at: 20.months.ago) } }

    it "is marked as possibly out of date" do
      expect(stale.reload).to be_stale
    end

    it "is still listed" do
      expect(Person.listed).to include(stale)
    end

    it "is still findable by name — a stale profile is still the only route to that person" do
      stale.update_columns(full_name: "Findable Staleperson")
      Search::DocumentBuilder.new(stale.reload).call

      results = Search::Query.call(viewer: create(:person), filters: { q: "Staleperson" })

      expect(results.people).to include(stale)
    end
  end

  # AC 4 / story 7. The highest-leverage moment for G2: afterwards we are
  # chasing people at an address that no longer works.
  describe "the graduation prompt" do
    let(:final_semester) { create(:semester, :current) }
    let(:graduating) do
      create(:person, graduation_semester: final_semester).tap do |person|
        create(:identity, :google, person: person)
      end
    end

    it "appears in the final semester for someone with no durable credential" do
      expect(prompt_for(graduating)).to have_attributes(kind: "graduation")
    end

    it "does not appear for someone who has already linked a personal email" do
      create(:identity, :email_link, person: graduating, email_verified_at: Time.current)

      expect(prompt_for(graduating.reload)&.kind).not_to eq("graduation")
    end

    it "does not appear for someone with no graduation semester set" do
      person = create(:person, graduation_semester: nil)
      create(:identity, :google, person: person)

      expect(prompt_for(person)&.kind).not_to eq("graduation")
    end

    it "can be dismissed and does not return" do
      described_class.new(graduating).dismiss_graduation_prompt!

      expect(prompt_for(graduating.reload)&.kind).not_to eq("graduation")
    end

    it "takes precedence over the freshness prompt, so only one nag appears" do
      graduating.update_columns(freshness_confirmed_at: 300.days.ago)

      expect(prompt_for(graduating.reload).kind).to eq("graduation")
    end
  end
end
