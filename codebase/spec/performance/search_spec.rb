require "rails_helper"

# P0-4 AC 1: "Search returns results in under 500 ms at p95 for a 2,000-person,
# 1,500-project corpus."
#
# Excluded from the default run because seeding the corpus is slow. Run with:
#   RUN_PERFORMANCE_SPECS=1 bundle exec rspec spec/performance
RSpec.describe "Search performance", :performance, type: :model do
  PEOPLE = 2_000
  PROJECTS = 1_500
  BUDGET_MS = 500

  before(:all) do
    ActiveRecord::Base.logger = nil
    seed_corpus
  end

  # before(:all) runs OUTSIDE the per-example transaction, so nothing here is
  # rolled back automatically. Without this the corpus survives the run and
  # every other spec in the suite starts against a database with 2,000
  # strangers in it — which is exactly what happened the first time.
  after(:all) do
    ProjectMembership.where(project_id: Project.where(demo_record: true).select(:id)).delete_all
    Tagging.where(taggable_type: "Person", taggable_id: Person.where(demo_record: true).select(:id)).delete_all
    Project.where(demo_record: true).delete_all
    Person.where(demo_record: true).delete_all
    Tag.delete_all
    Semester.delete_all
  end

  let(:student) { Person.where(status: "student").first }
  let(:alumnus) { Person.where(status: "alumnus").first }

  def p95(runs: 20)
    timings = Array.new(runs) do
      started = Process.clock_gettime(Process::CLOCK_MONOTONIC)
      yield
      (Process.clock_gettime(Process::CLOCK_MONOTONIC) - started) * 1000
    end

    timings.sort[(runs * 0.95).ceil - 1]
  end

  it "has actually seeded a corpus of the specified size" do
    expect(Person.count).to be >= PEOPLE
    expect(Project.count).to be >= PROJECTS
  end

  it "answers a text query within budget" do
    measured = p95 { Search::Query.call(viewer: student, filters: { q: "react" }) }

    puts "  text query p95: #{measured.round(1)}ms"
    expect(measured).to be < BUDGET_MS
  end

  it "answers a faceted query within budget" do
    measured = p95 do
      Search::Query.call(viewer: student, filters: { programmes: [ "se" ], skills: [ "react" ] })
    end

    puts "  faceted query p95: #{measured.round(1)}ms"
    expect(measured).to be < BUDGET_MS
  end

  it "answers a combined text + facet query within budget" do
    measured = p95 do
      Search::Query.call(viewer: alumnus, filters: { q: "engineer", programmes: [ "se" ], statuses: [ "alumnus" ] })
    end

    puts "  combined query p95: #{measured.round(1)}ms"
    expect(measured).to be < BUDGET_MS
  end

  it "answers an empty query (the default directory view) within budget" do
    measured = p95 { Search::Query.call(viewer: student, filters: {}) }

    puts "  empty query p95: #{measured.round(1)}ms"
    expect(measured).to be < BUDGET_MS
  end

  def self.seed_corpus
    # Defined at class level so before(:all) can reach it.
  end

  def seed_corpus
    return if Person.count >= PEOPLE

    semesters = (2018..2027).flat_map do |year|
      %w[winter summer].map do |season|
        Semester.find_or_create_by!(season: season, year: year)
      end
    end

    tags = %w[React Rust Kubernetes Figma PostgreSQL Python Swift Design Research Marketing]
      .map { |label| Tag.normalize_and_find_or_create(label, kind: "tech") }

    programmes = Person::PROGRAMMES
    statuses = %w[student alumnus]

    puts "  seeding #{PEOPLE} people and #{PROJECTS} projects..."

    PEOPLE.times do |i|
      person = Person.create!(
        full_name: "Person #{i} Engineer",
        status: statuses[i % 2],
        programme: programmes[i % programmes.size],
        cohort: semesters[i % semesters.size],
        headline: "Working on #{tags[i % tags.size].label} things",
        bio: "A profile with enough text to make the tsvector realistic. #{tags[(i + 1) % tags.size].label}.",
        can_help_with: [ "#{tags[i % tags.size].label} questions" ],
        demo_record: true
      )
      person.taggings.create!(tag: tags[i % tags.size])
    end

    PROJECTS.times do |i|
      Project.create!(
        title: "Project #{i}",
        one_liner: "Does something with #{tags[i % tags.size].label}.",
        description: "A longer description mentioning #{tags[(i + 2) % tags.size].label}.",
        type_of: Project::TYPES[i % Project::TYPES.size],
        status: Project::STATUSES[i % Project::STATUSES.size],
        start_semester: semesters[i % semesters.size],
        demo_record: true
      )
    end

    ActiveRecord::Base.connection.execute("ANALYZE people; ANALYZE projects; ANALYZE taggings;")
  end
end
