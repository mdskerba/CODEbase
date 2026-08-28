FactoryBot.define do
  factory :identity do
    person
    provider { "google_oauth2" }
    sequence(:uid) { |n| "10800000000000000#{n}" }
    sequence(:email) { |n| "member#{n}@code.berlin" }
    email_verified_at { Time.current }
    hosted_domain { "code.berlin" }

    trait :google do
      provider { "google_oauth2" }
      hosted_domain { "code.berlin" }
      sequence(:email) { |n| "member#{n}@code.berlin" }
    end

    trait :email_link do
      provider { "email_link" }
      hosted_domain { nil }
      sequence(:email) { |n| "personal#{n}@gmail.com" }
      uid { email }
    end
  end
end
