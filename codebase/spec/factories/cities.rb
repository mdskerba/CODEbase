FactoryBot.define do
  factory :city do
    sequence(:name) { |n| "City #{n}" }
    country_code { "DE" }
    country { "Germany" }
    lat { 52.52 }
    lng { 13.405 }

    trait :berlin do
      name { "Berlin" }
      country_code { "DE" }
      country { "Germany" }
      lat { 52.5200 }
      lng { 13.4050 }
    end
  end
end
