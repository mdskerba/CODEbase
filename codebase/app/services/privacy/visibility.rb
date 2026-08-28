module Privacy
  # The rules behind P0-2 AC 2: every optional field carries an independent
  # visibility level, and the answer to "may this viewer see this field?" is
  # computed in exactly one place.
  module Visibility
    ALL_MEMBERS = "all_members".freeze
    ALUMNI_ONLY = "alumni_only".freeze
    HIDDEN = "hidden".freeze

    LEVELS = [ ALL_MEMBERS, ALUMNI_ONLY, HIDDEN ].freeze

    # Fields a member can control. `contact_email` is deliberately absent —
    # it is never renderable at any level (P0-6 AC 2), so offering a toggle
    # for it would be offering a promise we refuse to keep.
    CONTROLLABLE_FIELDS = %w[
      photo pronouns headline bio city country current_role skills can_help_with
      looking_for links graduation_semester programme cohort
      links.github links.linkedin links.website links.portfolio
    ].freeze

    DEFAULT_LEVEL = ALL_MEMBERS

    module_function

    def level_for(person, field)
      level = person.field_visibility[field.to_s]
      LEVELS.include?(level) ? level : DEFAULT_LEVEL
    end

    # `viewer` is a Person or nil. Ownership is checked by the caller, which
    # short-circuits before reaching here.
    def visible?(person, field, viewer)
      return false if viewer.nil?
      return true if viewer.id == person.id

      case level_for(person, field)
      when HIDDEN then false
      when ALUMNI_ONLY then viewer.alumnus?
      else true
      end
    end

    def valid_level?(level)
      LEVELS.include?(level.to_s)
    end

    def controllable?(field)
      CONTROLLABLE_FIELDS.include?(field.to_s)
    end
  end
end
