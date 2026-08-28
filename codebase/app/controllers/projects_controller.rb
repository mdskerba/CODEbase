class ProjectsController < ApplicationController
  before_action :load_project, only: %i[show edit update destroy]
  before_action :require_membership, only: %i[edit update destroy]

  def index
    projects = Project.listed
      .includes(:tags, :start_semester, :end_semester, memberships: :person)
      .order(updated_at: :desc)
      .limit(60)

    render inertia: "Projects/Index", props: {
      projects: projects.filter_map { |project| ProjectPresenter.new(project, viewer: current_person).as_json }
    }
  end

  def show
    presented = ProjectPresenter.new(@project, viewer: current_person).as_json

    # A project the viewer may not see is a 404, not a 403 — same reasoning as
    # profiles: "it exists but is hidden from you" is itself information.
    return render_not_found if presented.nil?

    render inertia: "Projects/Show", props: {
      project: presented,
      pendingInvites: pending_invite_payload
    }
  end

  def new
    render inertia: "Projects/New", props: { options: form_options }
  end

  def create
    project = Project.new(project_params.except(:tech_tags, :domain_tags))
    project.created_by = current_person

    if project.save
      project.memberships.create!(person: current_person, state: "confirmed", role: "Creator")
      apply_tags(project)
      Event.record(Event::PROJECT_LISTED, person: current_person,
        type_of: project.type_of, semester: project.start_semester&.code)
      redirect_to project_path(project), notice: "Project created."
    else
      redirect_to new_project_path, inertia: { errors: project.errors.to_hash(true) }
    end
  end

  def edit
    render inertia: "Projects/Edit", props: {
      project: ProjectPresenter.new(@project, viewer: current_person).as_json,
      form: {
        title: @project.title,
        oneLiner: @project.one_liner,
        description: @project.description,
        typeOf: @project.type_of,
        status: @project.status,
        visibility: @project.visibility,
        startSemesterId: @project.start_semester_id,
        endSemesterId: @project.end_semester_id,
        links: @project.links,
        lookingFor: @project.looking_for,
        techTags: @project.tech_tags.map(&:label),
        domainTags: @project.domain_tags.map(&:label)
      },
      options: form_options
    }
  end

  def update
    if @project.update(project_params.except(:tech_tags, :domain_tags))
      apply_tags(@project)
      @project.update(freshness_confirmed_at: Time.current)
      redirect_to project_path(@project), notice: "Project updated."
    else
      redirect_to edit_project_path(@project), inertia: { errors: @project.errors.to_hash(true) }
    end
  end

  def destroy
    @project.soft_delete!(by: current_person)
    redirect_to projects_path, notice: "Project archived. Any member can restore it."
  rescue Project::NotAMemberError
    redirect_to project_path(@project), alert: "Only a member of this project can archive it."
  end

  private

  def load_project
    @project = Project.kept.find_by(id: params[:id])
    render_not_found if @project.nil?
  end

  def require_membership
    return if @project&.member?(current_person)

    render_not_found
  end

  def render_not_found
    render inertia: "Errors/NotFound", props: {}, status: :not_found
  end

  def pending_invite_payload
    return [] unless @project.member?(current_person)

    @project.memberships.pending.filter_map do |membership|
      next if membership.person.nil?

      { id: membership.id, name: membership.person.full_name }
    end
  end

  def form_options
    {
      types: Project::TYPES.map { |t| { value: t, label: ProjectPresenter::TYPE_LABELS.fetch(t, t) } },
      statuses: Project::STATUSES.map { |s| { value: s, label: s.capitalize } },
      visibilities: [
        { value: "all_members", label: "All members" },
        { value: "alumni_only", label: "Alumni only" },
        { value: "private", label: "Only project members" }
      ],
      semesters: Semester.chronological.reverse.map { |s| { value: s.id, label: s.label } },
      curatedTech: Tag.curated.canonical.where(kind: "tech").order(:label).pluck(:label),
      curatedDomains: Tag.curated.canonical.where(kind: "domain").order(:label).pluck(:label),
      linkKinds: Project::LINK_KINDS
    }
  end

  def apply_tags(project)
    desired = []
    desired += Array(params.dig(:project, :tech_tags)).filter_map { |l| Tag.normalize_and_find_or_create(l, kind: "tech") }
    desired += Array(params.dig(:project, :domain_tags)).filter_map { |l| Tag.normalize_and_find_or_create(l, kind: "domain") }
    desired.uniq!

    project.taggings.where.not(tag_id: desired.map(&:id)).destroy_all
    desired.each { |tag| project.taggings.find_or_create_by!(tag: tag) }
  end

  def project_params
    params.expect(project: [
      :title, :one_liner, :description, :type_of, :status, :visibility,
      :start_semester_id, :end_semester_id,
      { links: {}, looking_for: [], tech_tags: [], domain_tags: [] }
    ])
  end
end
