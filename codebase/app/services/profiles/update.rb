module Profiles
  # The one path that writes a profile, shared by the edit form and by each
  # onboarding step. Keeping it single means tag normalisation, visibility
  # validation and freshness bookkeeping cannot drift apart between the two.
  class Update
    Result = Struct.new(:person, :errors, keyword_init: true) do
      def success? = errors.blank?
    end

    ATTRIBUTES = %i[
      full_name pronouns programme cohort_id graduation_semester_id headline bio
      city_id country current_role_title current_role_org current_role_org_url
      current_role_since contact_email status status_hidden
    ].freeze

    def self.call(...) = new(...).call

    def initialize(person, params)
      @person = person
      @params = params
    end

    def call
      person.assign_attributes(scalar_attributes)
      person.can_help_with = can_help_with if params.key?(:can_help_with)
      person.looking_for = looking_for if params.key?(:looking_for)
      person.links = links if params.key?(:links)
      person.field_visibility = field_visibility if params.key?(:field_visibility)

      # Any deliberate edit is evidence the profile is current, which is what
      # P0-7 measures. Confirming freshness is not a separate chore.
      person.freshness_confirmed_at = Time.current if person.changed?

      Person.transaction do
        person.save!
        apply_skills if params.key?(:skills)
      end

      Result.new(person: person)
    rescue ActiveRecord::RecordInvalid
      Result.new(person: person, errors: person.errors)
    end

    private

    attr_reader :person, :params

    def scalar_attributes
      params.slice(*ATTRIBUTES).to_h.symbolize_keys
    end

    def can_help_with
      Array(params[:can_help_with]).map { |entry| entry.to_s.strip }.reject(&:blank?).first(Person::MAX_CAN_HELP_WITH)
    end

    def looking_for
      Array(params[:looking_for]).map(&:to_s) & Person::LOOKING_FOR_OPTIONS
    end

    # Only the four link kinds P0-2 names, and only if they look like URLs.
    def links
      allowed = %w[github linkedin website portfolio]
      Hash(params[:links]).slice(*allowed).transform_values { |url| normalize_url(url) }.compact
    end

    def normalize_url(url)
      value = url.to_s.strip
      return nil if value.blank?

      value = "https://#{value}" unless value.match?(%r{\Ahttps?://}i)
      uri = URI.parse(value)
      uri.is_a?(URI::HTTP) && uri.host.present? ? uri.to_s : nil
    rescue URI::InvalidURIError
      nil
    end

    def field_visibility
      Hash(params[:field_visibility]).filter_map do |field, level|
        next unless Privacy::Visibility.controllable?(field)
        next unless Privacy::Visibility.valid_level?(level)

        [ field.to_s, level.to_s ]
      end.to_h
    end

    # Skills route through the shared tag vocabulary so they dedupe against the
    # curated list and stay usable as search facets (P0-2 AC 4).
    def apply_skills
      tags = Array(params[:skills]).filter_map do |label|
        Tag.normalize_and_find_or_create(label, kind: tag_kind_for(label))
      end.uniq

      person.taggings.where.not(tag_id: tags.map(&:id)).destroy_all

      tags.each do |tag|
        person.taggings.find_or_create_by!(tag: tag)
      end
    end

    # A member's "skills" naturally span both what they know how to do and what
    # they build with, so match an existing tech tag before minting a skill one.
    def tag_kind_for(label)
      slug = Tag.slugify(label)
      return "tech" if slug && Tag.exists?(kind: "tech", slug: slug)

      "skill"
    end
  end
end
