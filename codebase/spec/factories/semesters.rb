FactoryBot.define do
  factory :semester do
    season { "winter" }
    sequence(:year) { |n| 2018 + (n % 10) }

    # Approximate CODE's calendar: winter runs Oct-Mar, summer Apr-Sep.
    starts_on { season == "winter" ? Date.new(year, 10, 1) : Date.new(year, 4, 1) }
    ends_on { season == "winter" ? Date.new(year + 1, 3, 31) : Date.new(year, 9, 30) }

    trait :summer do
      season { "summer" }
    end

    trait :current do
      starts_on { Date.current - 30 }
      ends_on { Date.current + 60 }
    end
  end
end
