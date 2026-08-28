FactoryBot.define do
  factory :person do
    sequence(:full_name) { |n| "Member #{n}" }
    status { "student" }

    trait :alumnus do
      status { "alumnus" }
    end

    trait :paused do
      status { "paused" }
    end

    trait :suspended do
      suspended_at { Time.current }
      suspension_reason { "spec" }
    end

    trait :with_workspace_identity do
      after(:create) { |person| create(:identity, :google, person: person) }
    end

    trait :with_personal_identity do
      after(:create) { |person| create(:identity, :email_link, person: person) }
    end

    trait :admin do
      after(:create) { |person| person.grant_role!("admin") }
    end

    # Reachable through the contact relay: has an address to relay to, and has
    # consented to the purpose. Without both, ContactRequest refuses to save.
    trait :contactable do
      sequence(:contact_email) { |n| "contactable#{n}@code.berlin" }

      after(:create) do |person|
        Consent.record!(person: person, purpose: "contact_relay", granted: true)
      end
    end

    # Permits their ratings to be shown, the same way :contactable permits the
    # relay: the consent record AND the denormalised flag that reads it, because
    # a rating is only visible when both agree.
    trait :rates_investors do
      investor_ratings_listed { true }

      after(:create) do |person|
        Consent.record!(person: person, purpose: "investor_ratings", granted: true)
      end
    end
  end
end
