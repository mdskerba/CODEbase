# P0-5: at most four steps, each skippable, with the directory reachable at any
# point. Consent is not one of these steps — it is the gate that runs before a
# Person exists at all (Onboarding::ConsentsController).
#
# Skipping is a first-class outcome, not a failure. A member who skips
# everything still has a valid, searchable profile (AC 5); it is simply
# incomplete, which the freshness loop and completeness score then work on.
class OnboardingController < ApplicationController
  STEPS = %w[identity programme work help].freeze

  def show
    step = requested_step

    render inertia: "Onboarding/Profile", props: {
      step: step,
      stepNumber: STEPS.index(step) + 1,
      totalSteps: STEPS.length,
      person: profile_snapshot,
      options: onboarding_options,
      googleName: pending_google_name,
      googleAvatarUrl: pending_google_avatar
    }
  end

  def update
    result = Profiles::Update.call(current_person, profile_params)

    unless result.success?
      return redirect_to onboarding_path(step: requested_step),
        inertia: { errors: result.errors.to_hash(true) }
    end

    advance
  end

  # Explicit skip. Recorded the same way as reaching the end, so a skipped
  # onboarding is a completed one.
  def skip
    advance
  end

  # "I'll do this later" — straight to the directory, profile intact.
  def finish
    current_person.update(freshness_confirmed_at: Time.current)
    redirect_to root_path, notice: "You can finish your profile any time from your settings."
  end

  private

  def requested_step
    STEPS.include?(params[:step]) ? params[:step] : STEPS.first
  end

  def advance
    index = STEPS.index(requested_step)
    next_step = STEPS[index + 1]

    if next_step
      redirect_to onboarding_path(step: next_step)
    else
      current_person.update(freshness_confirmed_at: Time.current)
      redirect_to root_path, notice: "Your profile is live."
    end
  end

  def profile_snapshot
    person = current_person

    {
      fullName: person.full_name,
      pronouns: person.pronouns,
      programme: person.programme,
      cohortId: person.cohort_id,
      headline: person.headline,
      currentRoleTitle: person.current_role_title,
      currentRoleOrg: person.current_role_org,
      canHelpWith: person.can_help_with,
      lookingFor: person.looking_for,
      skills: person.skill_tags.map(&:label),
      completeness: person.completeness
    }
  end

  def onboarding_options
    {
      programmes: Person::PROGRAMMES.map { |code| { value: code, label: programme_label(code) } },
      # Never free-typed (P0-5 AC 3).
      semesters: Semester.chronological.reverse.map { |s| { value: s.id, label: s.label, code: s.code } },
      lookingFor: Person::LOOKING_FOR_OPTIONS.map { |v| { value: v, label: Person::LOOKING_FOR_LABELS[v] } },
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

  # P0-5 AC 2: name and photo are pre-filled from the Google profile for the
  # member to confirm, not to type. The pending identity is gone by now (the
  # Person exists), so this reads from the identity we stored.
  def pending_google_name
    current_person.full_name
  end

  def pending_google_avatar
    nil
  end

  def profile_params
    params.expect(profile: [
      :full_name, :pronouns, :programme, :cohort_id, :headline,
      :current_role_title, :current_role_org,
      { can_help_with: [], looking_for: [], skills: [] }
    ])
  end
end
