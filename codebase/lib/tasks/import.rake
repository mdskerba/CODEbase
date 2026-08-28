# P1-3's entry point. The importers in app/services/imports/ were complete and
# unreachable — nothing outside their own specs referenced them — which meant
# the tool the PRD's Phase 0 depends on ("import 50–100 past projects ... a
# directory that launches empty does not recover") could not actually be run.
#
# A rake task rather than an admin screen, deliberately: seeding the archive is
# an occasional operator job done from a shell against a file, and the importers
# are already idempotent, so the run-read-errors-fix-rerun loop works without a
# UI. An upload screen is worth building when someone who does not have shell
# access needs to do this.
namespace :import do
  desc "Import projects from a CSV file: import:csv[path/to/file.csv,admin@example.com]"
  task :csv, %i[path email] => :environment do |_task, args|
    abort "Usage: bin/rails \"import:csv[path/to/file.csv]\"" if args[:path].blank?
    abort "No such file: #{args[:path]}" unless File.exist?(args[:path])

    batch = Imports::CsvImporter.new(File.read(args[:path]), created_by: Import::Cli.actor(args[:email])).call
    Import::Cli.report(batch)
  end

  desc "Import projects from a list of GitHub repos, one per line: import:github[path/to/repos.txt,admin@example.com]"
  task :github, %i[path email] => :environment do |_task, args|
    abort "Usage: bin/rails \"import:github[path/to/repos.txt]\"" if args[:path].blank?
    abort "No such file: #{args[:path]}" unless File.exist?(args[:path])

    puts "Fetching public metadata from api.github.com — the only outbound"
    puts "request this application makes. No member data is sent.\n\n"

    batch = Imports::GithubImporter.new(File.read(args[:path]), created_by: Import::Cli.actor(args[:email])).call
    Import::Cli.report(batch)
  end

  desc "Print a CSV header row with every column the importer understands"
  task template: :environment do
    puts (Imports::CsvImporter::REQUIRED_HEADERS + Imports::CsvImporter::OPTIONAL_HEADERS).join(",")
  end

  desc "Show recent import batches and their errors"
  task history: :environment do
    batches = ImportBatch.newest_first.limit(20)
    next puts "No imports yet." if batches.empty?

    batches.each do |batch|
      puts "#{batch.created_at.strftime('%Y-%m-%d %H:%M')}  #{batch.source.ljust(6)}  " \
           "#{batch.state.ljust(9)}  #{batch.summary}"
    end
  end
end

module Import
  # Shared between the tasks above. Not in app/ because it is console output for
  # an operator, not application behaviour.
  module Cli
    # Attributing an import to a real admin is what makes `created_by` on the
    # resulting projects meaningful. Refuses a wrong address rather than
    # silently importing 200 projects credited to nobody.
    def self.actor(email)
      return nil if email.blank?

      identity = Identity.find_by(email: email.to_s.strip.downcase)
      abort "No account for #{email}. Omit the argument to import unattributed." if identity.nil?

      identity.person
    end

    def self.report(batch)
      puts "#{batch.source} import #{batch.state}: #{batch.summary}"

      return if batch.errors_report.blank?

      puts "\nRows that did not import:"
      batch.errors_report.each do |error|
        error = error.with_indifferent_access
        label = error[:title].presence || "(no title)"
        puts "  row #{error[:row]}  #{label}: #{error[:error]}"
      end
      puts "\nFix those rows and run the same file again — the import is keyed on"
      puts "import_key, so re-running updates rather than duplicating."
    end
  end
end
