FactoryBot.define do
  factory :tag do
    kind { "skill" }
    sequence(:label) { |n| "Tag #{n}" }
    curated { false }

    trait :curated do
      curated { true }
    end

    trait :tech do
      kind { "tech" }
    end

    trait :domain do
      kind { "domain" }
    end
  end
end
