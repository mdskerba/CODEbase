FactoryBot.define do
  factory :investor do
    sequence(:name) { |n| "Fund #{n}" }
    kind { "fund" }
    one_liner { "An early-stage fund." }
    state { "published" }
    stages { %w[pre_seed seed] }

    # An individual, and therefore not rateable. Named as a trait rather than
    # inlined because "an angel cannot be rated" is asserted from several specs
    # and should read the same in each.
    trait :angel do
      kind { "angel" }
      sequence(:name) { |n| "Angel #{n}" }
    end

    trait :proposed do
      state { "proposed" }
    end

    trait :curated do
      curated { true }
    end
  end

  factory :investor_rating do
    investor

    # Consented by default, because that is the only state in which a rating
    # normally exists — a rating whose author has withdrawn the purpose is
    # invisible, and a factory that built those by default would make every
    # aggregate spec pass without asserting anything.
    association :author, factory: %i[person rates_investors]
    interaction_kind { "pitched" }
    interaction_at { 3.months.ago.to_date }
    overall { 4 }
    state { "published" }

    trait :withdrawn do
      state { "withdrawn" }
    end

    trait :hidden do
      state { "hidden_by_moderator" }
      moderation_note { "Named an individual partner." }
    end
  end

  factory :investor_list do
    sequence(:title) { |n| "List #{n}" }
    state { "published" }
  end
end
