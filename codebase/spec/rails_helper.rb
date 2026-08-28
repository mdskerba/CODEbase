# This file is copied to spec/ when you run 'rails generate rspec:install'
require "spec_helper"
ENV["RAILS_ENV"] ||= "test"
require_relative "../config/environment"
# Prevent database truncation if the environment is production
abort("The Rails environment is running in production mode!") if Rails.env.production?
require "rspec/rails"
require "shoulda/matchers"

Rails.root.glob("spec/support/**/*.rb").sort_by(&:to_s).each { |f| require f }

# Ensures that the test database schema matches the current schema file.
begin
  ActiveRecord::Migration.maintain_test_schema!
rescue ActiveRecord::PendingMigrationError => e
  abort e.to_s.strip
end

RSpec.configure do |config|
  config.fixture_paths = [ Rails.root.join("spec/fixtures") ]
  config.use_transactional_fixtures = true
  config.infer_spec_type_from_file_location!
  config.filter_rails_from_backtrace!

  # `create`/`build` without the FactoryBot:: prefix.
  config.include FactoryBot::Syntax::Methods

  # `travel` / `freeze_time`. Token expiry, the 30-day session window, the
  # 180-day freshness prompt and the 36-month re-consent cycle are all
  # time-dependent, and none of them can be tested by waiting.
  config.include ActiveSupport::Testing::TimeHelpers

  # Mail goes out via deliver_later, so assertions use have_enqueued_mail and
  # perform_enqueued_jobs rather than inspecting deliveries directly.
  config.include ActiveJob::TestHelper

  # The performance spec (P0-4 AC 1: p95 < 500 ms over 2,000 people and 1,500
  # projects) seeds a large corpus and is far too slow for the normal loop.
  # Run it explicitly with: bundle exec rspec --tag performance
  config.filter_run_excluding :performance unless ENV["RUN_PERFORMANCE_SPECS"]
end

Shoulda::Matchers.configure do |config|
  config.integrate do |with|
    with.test_framework :rspec
    with.library :rails
  end
end
