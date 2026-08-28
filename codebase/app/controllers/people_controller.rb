class PeopleController < ApplicationController
  before_action :load_person, only: %i[show]
  before_action :load_own_profile, only: %i[edit update]

  def show
    presented = PersonPresenter.new(@person, viewer: current_person).as_json

    # A hidden or suspended profile is a 404, not a 403. "That member exists but
    # you may not see them" is itself information about membership.
    return render_not_found if presented.nil?

    render inertia: "People/Show", props: {
      person: presented,
      isSelf: @person.id == current_person.id,
      # Whether the relay will accept a message. Note this exposes only a
      # boolean — never why, and never the address itself (P0-6 AC 2).
      canContact: @person.id != current_person.id && @person.accepts_contact?
    }
  end

  def edit
    render inertia: "People/Edit", props: edit_props
  end

  def update
    result = Profiles::Update.call(@person, profile_params)

    if result.success?
      redirect_to person_path(@person), notice: "Profile updated."
    else
      redirect_to edit_profile_path, inertia: { errors: result.errors.to_hash(true) }
    end
  end

  private

  def load_person
    @person = Person.find_by(id: params[:id])
    render_not_found if @person.nil?
  end

  def load_own_profile
    @person = current_person
  end

  def render_not_found
    render inertia: "Errors/NotFound", props: {}, status: :not_found
  end

  def edit_props
    {
      person: PersonPresenter.new(@person, viewer: @person).as_json,
      form: {
        fullName: @person.full_name,
        pronouns: @person.pronouns,
        programme: @person.programme,
        cohortId: @person.cohort_id,
        graduationSemesterId: @person.graduation_semester_id,
        headline: @person.headline,
        bio: @person.bio,
        cityId: @person.city_id,
        cityLabel: @person.city&.label,
        currentRoleTitle: @person.current_role_title,
        currentRoleOrg: @person.current_role_org,
        currentRoleOrgUrl: @person.current_role_org_url,
        canHelpWith: @person.can_help_with,
        lookingFor: @person.looking_for,
        links: @person.links,
        skills: @person.skill_tags.map(&:label),
        statusHidden: @person.status_hidden,
        fieldVisibility: @person.field_visibility
      },
      options: form_options
    }
  end

  def form_options
    {
      programmes: Person::PROGRAMMES.map { |code| { value: code, label: programme_label(code) } },
      semesters: Semester.chronological.map { |s| { value: s.id, label: s.label, code: s.code } },
      lookingFor: Person::LOOKING_FOR_OPTIONS.map { |v| { value: v, label: Person::LOOKING_FOR_LABELS[v] } },
      visibilityLevels: [
        { value: "all_members", label: "All members" },
        { value: "alumni_only", label: "Alumni only" },
        { value: "hidden", label: "Hidden" }
      ],
      controllableFields: Privacy::Visibility::CONTROLLABLE_FIELDS,
      curatedSkills: Tag.curated.canonical.where(kind: %w[skill tech]).order(:label).pluck(:label),
      maxCanHelpWith: Person::MAX_CAN_HELP_WITH
    }
  end

  def programme_label(code)
    {
      "se" => "Software Engineering",
      "ddi" => "Digital Design & Innovation",
      "bme" => "Business & Marketing Engineering",
      "msc_tm" => "MSc Technology & Management"
    }.fetch(code, code)
  end

  def profile_params
    params.expect(profile: [
      :full_name, :pronouns, :programme, :cohort_id, :graduation_semester_id,
      :headline, :bio, :city_id, :country, :current_role_title, :current_role_org,
      :current_role_org_url, :current_role_since, :contact_email, :status_hidden,
      { can_help_with: [], looking_for: [], skills: [],
        links: {}, field_visibility: {} }
    ])
  end
end
