FactoryBot.define do
  factory :project do
    sequence(:title) { |n| "Project #{n}" }
    one_liner { "A short description of what it does." }
    type_of { "study_project" }
    status { "active" }
    visibility { "all_members" }
    created_by factory: :person

    # A project always has at least one confirmed member — the person who
    # created it. P0-3 requires members[] >= 1.
    after(:create) do |project|
      if project.created_by && project.memberships.none?
        project.memberships.create!(person: project.created_by, state: "confirmed", role: "Creator")
      end
    end

    trait :shipped do
      status { "shipped" }
    end

    trait :private_project do
      visibility { "private" }
    end

    trait :alumni_only do
      visibility { "alumni_only" }
    end
  end
end
