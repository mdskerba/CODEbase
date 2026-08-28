# The chokepoint for projects, mirroring PersonPresenter.
#
# Projects carry a single record-level visibility rather than per-field
# controls (P0-3's table), so this is simpler than the person case — but it is
# still the only place a project is serialised, for the same reason.
class ProjectPresenter
  def initialize(project, viewer:)
    @project = project
    @viewer = viewer
  end

  def as_json(*)
    return nil unless project.visible_to?(viewer)

    {
      id: project.id,
      title: project.title,
      oneLiner: project.one_liner,
      description: project.description.presence,
      type: project.type_of,
      typeLabel: TYPE_LABELS.fetch(project.type_of, project.type_of),
      status: project.status,
      semesters: project.semester_range_label,
      visibility: project.visibility,
      techTags: tag_payload(project.tech_tags),
      domainTags: tag_payload(project.domain_tags),
      links: project.links.compact_blank.presence,
      lookingFor: project.looking_for.presence,
      coverImageUrl: cover_image_url,
      members: member_payload,
      pendingCount: project.memberships.pending.count,
      isMember: project.member?(viewer),
      canEdit: project.member?(viewer)
    }.compact
  end

  TYPE_LABELS = {
    "study_project" => "Study project",
    "startup" => "Startup",
    "thesis" => "Thesis",
    "client_work" => "Client work",
    "hackathon" => "Hackathon",
    "side_project" => "Side project"
  }.freeze

  private

  attr_reader :project, :viewer

  def tag_payload(tags)
    tags.map { |tag| { slug: tag.slug, label: tag.label } }.presence
  end

  # Only confirmed members are credited. A pending invitation is shown to the
  # project's own members as a count, so they can see an invitation is
  # outstanding, but never as an attribution (story 17).
  def member_payload
    project.memberships.confirmed.map do |membership|
      if membership.anonymised?
        { name: membership.display_name, role: membership.role, anonymised: true }
      else
        {
          id: membership.person_id,
          name: membership.person.full_name,
          role: membership.role,
          anonymised: false
        }
      end
    end
  end

  def cover_image_url
    return nil unless project.cover_image.attached?

    Rails.application.routes.url_helpers.rails_representation_path(
      project.cover_image.variant(resize_to_limit: [ 800, 450 ]), only_path: true
    )
  end
end
