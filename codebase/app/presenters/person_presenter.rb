# The single chokepoint through which every person reaches a screen.
#
# Nothing else in the application may serialise a Person. That rule is what
# makes the visibility promise in P0-2 checkable: there is one place to read,
# one spec file to trust, and one place a leak could come from.
#
# Design note: fields are OMITTED rather than nulled when not visible. A null
# tells the client "this member left it blank"; an absent key tells it nothing
# at all. On a small campus, "Ada has hidden her city" is itself information.
class PersonPresenter
  def initialize(person, viewer:)
    @person = person
    @viewer = viewer
  end

  def as_json(*)
    return nil if viewer.nil?
    return nil if person.suspended? && !viewer_moderates?

    payload = { id: person.id, fullName: person.full_name }

    put(payload, :photoUrl, photo_url, field: "photo")
    put(payload, :pronouns, person.pronouns, field: "pronouns")
    put(payload, :headline, person.headline, field: "headline")
    put(payload, :bio, person.bio, field: "bio")
    put(payload, :programme, person.programme, field: "programme")
    put(payload, :cohort, person.cohort&.code, field: "cohort")
    put(payload, :graduationSemester, person.graduation_semester&.code, field: "graduation_semester")
    put(payload, :city, city_payload, field: "city")
    put(payload, :currentRole, current_role_payload, field: "current_role")
    put(payload, :skills, skills, field: "skills")
    put(payload, :canHelpWith, person.can_help_with.presence, field: "can_help_with")
    put(payload, :lookingFor, person.looking_for.presence, field: "looking_for")
    put(payload, :links, links_payload, field: "links")

    # Status has its own switch rather than a visibility level, because story 14
    # is about publishing a sensitive fact (someone left without graduating),
    # not about audience.
    payload[:status] = person.status if owner? || !person.status_hidden?

    # P0-7 AC 3: never hidden, never deleted — just marked and demoted.
    payload[:mayBeOutOfDate] = true if person.stale?

    if owner?
      payload[:completeness] = person.completeness
      payload[:isOwner] = true
      payload[:fieldVisibility] = person.field_visibility
    end

    payload[:suspended] = true if person.suspended?

    payload
  end

  private

  attr_reader :person, :viewer

  def owner? = viewer.id == person.id

  # Moderators can see a suspended profile because they have to act on the
  # report that suspended it. This does NOT extend to hidden fields.
  def viewer_moderates? = viewer.moderator?

  def put(payload, key, value, field:)
    return if value.blank?
    return unless owner? || Privacy::Visibility.visible?(person, field, viewer)

    payload[key] = value
  end

  # No blanket `rescue StandardError` here, deliberately. An earlier version had
  # one, and when the Active Storage tables turned out to be missing it
  # swallowed the PG error, left the transaction aborted, and every subsequent
  # query in the request failed with something unrelated. A broken attachment
  # should be loud.
  def photo_url
    return nil unless person.photo.attached?

    Rails.application.routes.url_helpers.rails_representation_path(
      person.photo.variant(resize_to_limit: [ 400, 400 ]), only_path: true
    )
  end

  def city_payload
    return nil if person.city.nil?

    { name: person.city.name, country: person.city.country }
  end

  def current_role_payload
    return nil if person.current_role_title.blank? && person.current_role_org.blank?

    {
      title: person.current_role_title,
      org: person.current_role_org,
      orgUrl: person.current_role_org_url,
      since: person.current_role_since
    }.compact
  end

  def skills
    person.skill_tags.map { |tag| { slug: tag.slug, label: tag.label } }.presence
  end

  # Each link is independently toggleable ("links" per-field toggle in P0-2),
  # so a member can show GitHub and hide LinkedIn.
  def links_payload
    visible = person.links.filter_map do |name, url|
      next if url.blank?
      next unless owner? || Privacy::Visibility.visible?(person, "links.#{name}", viewer)

      [ name.to_sym, url ]
    end

    visible.to_h.presence
  end
end
