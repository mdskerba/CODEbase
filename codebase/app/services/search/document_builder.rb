module Search
  # Builds the search documents for a record, partitioned by visibility.
  #
  # See the AddSearchDocuments migration for why people get two documents and
  # projects get one. The short version: hiding a field at render time while
  # leaving it in the index still discloses it, because the result set is the
  # disclosure.
  #
  # Weights follow Postgres' A-D convention:
  #   A  name / title           — what people search for most
  #   B  headline, one-liner, can_help_with, tags
  #   C  bio, description, role, city
  #   D  everything else
  class DocumentBuilder
    # Field name => the weight its text carries. Keys match
    # Privacy::Visibility::CONTROLLABLE_FIELDS so a toggle and its index entry
    # cannot drift apart.
    PERSON_FIELDS = {
      "headline" => "B",
      "can_help_with" => "B",
      "skills" => "B",
      "bio" => "C",
      "current_role" => "C",
      "city" => "C",
      "pronouns" => "D",
      "looking_for" => "D",
      "programme" => "D",
      "cohort" => "D"
    }.freeze

    def initialize(record)
      @record = record
    end

    def call
      case record
      when Person then build_person
      when Project then build_project
      when Investor then build_investor
      end
    end

    # Rebuild everything. Used by the backfill job after a vocabulary merge or
    # a change to the weighting above.
    def self.rebuild_all(io: nil)
      Person.find_each { |person| new(person).call }
      io&.puts "rebuilt #{Person.count} people"

      Project.find_each { |project| new(project).call }
      io&.puts "rebuilt #{Project.count} projects"

      Investor.find_each { |investor| new(investor).call }
      io&.puts "rebuilt #{Investor.count} investors"
    end

    private

    attr_reader :record

    def build_person
      public_parts = { "A" => [ record.full_name ] }
      alumni_parts = { "A" => [ record.full_name ] }

      PERSON_FIELDS.each do |field, weight|
        text = person_field_text(field)
        next if text.blank?

        level = Privacy::Visibility.level_for(record, field)

        # HIDDEN lands in neither. That is the whole point.
        next if level == Privacy::Visibility::HIDDEN

        (alumni_parts[weight] ||= []) << text
        (public_parts[weight] ||= []) << text if level == Privacy::Visibility::ALL_MEMBERS
      end

      persist(
        "search_doc_public" => tsvector_sql(public_parts),
        "search_doc_alumni" => tsvector_sql(alumni_parts),
        "search_text_public" => quoted(flatten(public_parts)),
        "search_text_alumni" => quoted(flatten(alumni_parts))
      )
    end

    def build_project
      parts = {
        "A" => [ record.title ],
        "B" => [ record.one_liner, *record.tags.map(&:label), *record.looking_for ],
        "C" => [ record.description ],
        "D" => [ record.type_of&.humanize, record.semester_range_label ]
      }

      persist(
        "search_doc" => tsvector_sql(parts),
        "search_text" => quoted(flatten(parts))
      )
    end

    # One document, like a project and unlike a person: an investor has no
    # per-field visibility to partition an index by. Ratings are deliberately
    # NOT indexed here — a firm should be findable by what it is, not by what
    # somebody wrote about it, and folding rating text into the firm's document
    # would make one angry paragraph the way that firm is found forever.
    #
    # KIND AND STAGE ARE DELIBERATELY ABSENT.
    #
    # They were indexed at first, and they made the search box nearly useless:
    # "seed" returned 33 of 34 investors, "venture" 25 of 34. Both answers were
    # technically correct — 33 investors really do invest at seed — and that is
    # exactly the problem. A term that matches almost the whole corpus cannot
    # rank anything, and the member who typed it has silently performed a filter
    # they could have applied precisely, and got it back in the wrong order.
    #
    # The line is cardinality, not "is it a facet". Kind has seven values and
    # stage five, so each term covers a huge slice. Sector tags number in the
    # hundreds and are the most useful thing a founder can type, so they stay —
    # as do the city and country, where the largest single value is a genuine
    # and correct subset rather than the whole list.
    def build_investor
      parts = {
        "A" => [ record.name ],
        "B" => [ record.one_liner, *record.tags.map(&:label) ],
        "C" => [ record.description ],
        "D" => [ record.hq_city&.name, record.country ]
      }

      persist(
        "search_doc" => tsvector_sql(parts),
        "search_text" => quoted(flatten(parts))
      )
    end

    # tsvector columns cannot go through update_columns: that binds values as
    # parameters, and `setweight(to_tsvector(...))` is an expression, not a
    # value. update_all with raw (pre-sanitised) SQL is the way in.
    def persist(assignments)
      sql = assignments.map { |column, expression| "#{column} = #{expression}" }.join(", ")
      record.class.where(id: record.id).update_all(Arel.sql(sql))
    end

    def quoted(value)
      value.nil? ? "NULL" : ActiveRecord::Base.connection.quote(value)
    end

    def person_field_text(field)
      case field
      when "headline" then record.headline
      when "bio" then record.bio
      when "can_help_with" then record.can_help_with.join(" ")
      when "skills" then record.skill_tags.map(&:label).join(" ")
      when "current_role" then [ record.current_role_title, record.current_role_org ].compact.join(" ")
      when "city" then [ record.city&.name, record.city&.country, record.country ].compact.uniq.join(" ")
      when "pronouns" then record.pronouns
      when "looking_for" then record.looking_for.join(" ")
      when "programme" then record.programme
      when "cohort" then record.cohort&.code
      end
    end

    def flatten(parts)
      parts.values.flatten.compact_blank.join(" ").strip.presence
    end

    # 'simple' rather than 'english': the corpus is multilingual (German
    # project titles, English bios, technology names that are neither), and an
    # English stemmer mangles those. unaccent keeps "Müller" and "Muller"
    # matching, which matters for a Berlin university.
    def tsvector_sql(parts)
      fragments = parts.filter_map do |weight, values|
        text = values.compact_blank.join(" ").strip
        next if text.blank?

        Arel.sql(
          ActiveRecord::Base.sanitize_sql_array(
            [ "setweight(to_tsvector('simple', unaccent(?)), ?)", text, weight ]
          )
        )
      end

      return nil if fragments.empty?

      Arel.sql("(#{fragments.join(' || ')})")
    end
  end
end
