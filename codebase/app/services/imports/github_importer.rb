module Imports
  # P1-3's GitHub half: turn a list of public repositories into project entries.
  #
  # NOTE ON DATA PROTECTION. This is the only place the application makes an
  # outbound request to a third party, so it is worth being precise about what
  # it does and does not do:
  #
  #   * It is admin-initiated and never runs on a member's behalf.
  #   * It sends only repository names that the administrator typed in.
  #   * It sends no member data. GitHub learns that someone asked about a public
  #     repository, which they could learn from any visitor.
  #   * It reads public metadata only, unauthenticated.
  #
  # It is nonetheless an outbound call to a US service, so it stays an explicit,
  # occasional, administrator-run seeding action rather than anything automatic.
  # The offline route — export the same fields to CSV and use CsvImporter — is
  # always available and is the recommended one.
  class GithubImporter
    API_ROOT = "https://api.github.com/repos/".freeze
    TIMEOUT = 10

    # Accepts "owner/repo" or a full GitHub URL, one per line.
    def initialize(repo_list, created_by: nil)
      @repo_list = repo_list
      @created_by = created_by
    end

    def call
      batch = ImportBatch.create!(source: "github", created_by: created_by, state: "pending")

      repos = parse_list
      errors = []
      created = 0
      updated = 0

      repos.each_with_index do |repo, index|
        result = import_repo(repo)

        case result
        when :created then created += 1
        when :updated then updated += 1
        else errors << { row: index + 1, title: repo, error: result.to_s }
        end
      end

      batch.update!(
        state: "completed", row_count: repos.size, created_count: created,
        updated_count: updated, failed_count: errors.size, errors_report: errors
      )
      batch
    end

    private

    attr_reader :repo_list, :created_by

    def parse_list
      repo_list.to_s.lines.filter_map do |line|
        value = line.strip
        next if value.blank?

        value.sub(%r{\Ahttps?://(www\.)?github\.com/}i, "").sub(/\.git\z/, "").delete_suffix("/")
      end.uniq
    end

    def import_repo(repo)
      data = fetch(repo)
      return "Could not fetch #{repo}" if data.nil?

      project = Project.find_or_initialize_by(import_key: "github:#{repo.downcase}")
      was_new = project.new_record?

      project.assign_attributes(
        title: project.title.presence || data["name"].to_s.titleize,
        one_liner: (data["description"].presence || "A project from #{repo}.").truncate(Project::MAX_ONE_LINER),
        type_of: project.type_of.presence || "study_project",
        # Imported repositories are historical by default. Somebody who is
        # actively working on one can say so; assuming "active" would fill the
        # directory with projects nobody is really running.
        #
        # Keyed on was_new rather than `project.status.presence`, which never
        # falls through: `status` has a database default of "active", so a
        # new record already has one and every imported repo landed as active —
        # the exact outcome this line exists to prevent. On re-import the
        # stored value wins, so a member who set theirs to active keeps it.
        status: was_new ? "dormant" : project.status,
        links: project.links.merge("repo" => data["html_url"]).compact
      )
      project.created_by ||= created_by

      return project.errors.full_messages.to_sentence unless project.save

      apply_language_tag(project, data["language"])

      was_new ? :created : :updated
    rescue StandardError => e
      "#{e.class}: #{e.message}"
    end

    def fetch(repo)
      uri = URI.parse("#{API_ROOT}#{repo}")
      response = Net::HTTP.start(uri.host, uri.port, use_ssl: true,
        open_timeout: TIMEOUT, read_timeout: TIMEOUT) do |http|
        http.get(uri.request_uri, { "Accept" => "application/vnd.github+json",
                                    "User-Agent" => "CODEbase-import" })
      end

      return nil unless response.is_a?(Net::HTTPSuccess)

      JSON.parse(response.body)
    rescue StandardError
      nil
    end

    def apply_language_tag(project, language)
      return if language.blank?

      tag = Tag.normalize_and_find_or_create(language, kind: "tech")
      project.taggings.find_or_create_by!(tag: tag) if tag
    end
  end
end
