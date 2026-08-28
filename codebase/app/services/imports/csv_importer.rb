require "csv"

module Imports
  # P1-3. The tool behind the PRD's Phase 0: "import 50–100 past projects from
  # public repos and thesis lists so the archive is non-empty at launch. A
  # directory that launches empty does not recover."
  #
  # Two properties matter more than throughput:
  #
  #   * **Idempotent.** Re-running the same file updates rather than
  #     duplicating, keyed on `import_key`. Whoever is seeding the archive will
  #     run it more than once, with corrections, and a tool that produces 200
  #     duplicates the second time will simply not be used.
  #   * **Per-row errors.** One malformed row reports itself and the rest
  #     import. An all-or-nothing import of a hand-assembled CSV means fixing
  #     one typo at a time.
  class CsvImporter
    REQUIRED_HEADERS = %w[import_key title one_liner].freeze

    OPTIONAL_HEADERS = %w[
      description type status start_semester end_semester
      tech_tags domain_tags repo demo deck writeup members visibility
    ].freeze

    def initialize(csv_content, created_by: nil)
      @csv_content = csv_content
      @created_by = created_by
    end

    def call
      batch = ImportBatch.create!(source: "csv", created_by: created_by, state: "pending")

      rows = parse
      return fail_batch(batch, "Could not read the file as CSV") if rows.nil?

      missing = REQUIRED_HEADERS - (rows.headers || [])
      return fail_batch(batch, "Missing required column(s): #{missing.join(', ')}") if missing.any?

      import_rows(rows, batch)

      batch.update!(state: "completed")
      batch
    end

    private

    attr_reader :csv_content, :created_by

    def parse
      CSV.parse(csv_content, headers: true)
    rescue CSV::MalformedCSVError
      nil
    end

    def import_rows(rows, batch)
      errors = []
      created = 0
      updated = 0

      rows.each_with_index do |row, index|
        result = import_row(row)

        case result
        when :created then created += 1
        when :updated then updated += 1
        else
          # +2: one for the header row, one because humans count from 1.
          errors << { row: index + 2, title: row["title"], error: result.to_s }
        end
      end

      batch.update!(
        row_count: rows.size, created_count: created, updated_count: updated,
        failed_count: errors.size, errors_report: errors
      )
    end

    def import_row(row)
      key = row["import_key"].to_s.strip
      return "import_key is blank" if key.blank?

      project = Project.find_or_initialize_by(import_key: key)
      was_new = project.new_record?

      project.assign_attributes(attributes_for(row))
      project.created_by ||= created_by
      project.demo_record = false

      return project.errors.full_messages.to_sentence unless project.save

      apply_tags(project, row)
      apply_members(project, row)

      was_new ? :created : :updated
    rescue StandardError => e
      "#{e.class}: #{e.message}"
    end

    def attributes_for(row)
      {
        title: row["title"].to_s.strip,
        one_liner: row["one_liner"].to_s.strip.truncate(Project::MAX_ONE_LINER),
        description: row["description"].presence,
        type_of: Project::TYPES.include?(row["type"]) ? row["type"] : "study_project",
        status: Project::STATUSES.include?(row["status"]) ? row["status"] : "dormant",
        visibility: Project::VISIBILITIES.include?(row["visibility"]) ? row["visibility"] : "all_members",
        start_semester: Semester.parse(row["start_semester"]),
        end_semester: Semester.parse(row["end_semester"]),
        links: {
          "repo" => row["repo"].presence,
          "demo" => row["demo"].presence,
          "deck" => row["deck"].presence,
          "writeup" => row["writeup"].presence
        }.compact
      }.compact
    end

    def apply_tags(project, row)
      [ [ "tech_tags", "tech" ], [ "domain_tags", "domain" ] ].each do |column, kind|
        split(row[column]).each do |label|
          tag = Tag.normalize_and_find_or_create(label, kind: kind)
          project.taggings.find_or_create_by!(tag: tag) if tag
        end
      end
    end

    # Members are matched by name and always land as PENDING, never confirmed —
    # story 17 does not stop applying because the attribution arrived in a
    # spreadsheet. A name nobody in the directory matches is skipped silently;
    # the project is still worth having without a complete credit list.
    def apply_members(project, row)
      split(row["members"]).each do |name|
        person = Person.listed.find_by(full_name: name)
        next if person.nil?

        project.invite!(person, invited_by: created_by)
      end
    end

    def split(value)
      value.to_s.split(/[;,]/).map(&:strip).reject(&:blank?)
    end

    def fail_batch(batch, message)
      batch.update!(state: "failed", errors_report: [ { row: 0, error: message } ])
      batch
    end
  end
end
