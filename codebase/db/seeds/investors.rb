# The curated half of the investor database, following the same shape as
# Seeds::Tags: a small vetted seed that free-text suggestions dedupe against.
#
# Idempotent by slug, and it never touches a member-proposed entry it did not
# create — except to adopt one: if a member suggested "Cherry Ventures" before
# this file listed it, the seed takes over that row rather than creating a
# second one, exactly as the tag seed promotes a free tag it later curates.
#
# NOTHING HERE SEEDS A RATING. Not one, not ever. A synthetic opinion about a
# real firm, sitting in the repository under that firm's real name, is a
# defamation vector the moment somebody screenshots it — and it would also be a
# lie about what members think. Demo ratings exist, and they attach only to the
# synthetic firms created by Seeds::Demo.
module Seeds
  module Investors
    DATA_FILE = Rails.root.join("db/seeds/data/investors.yml")

    def self.call(io: $stdout)
      data = YAML.load_file(DATA_FILE)
      created = 0
      adopted = 0

      data.each do |row|
        slug = Investor.slugify(row.fetch("name"))
        investor = Investor.find_or_initialize_by(slug: slug)

        if investor.new_record?
          created += 1
        elsif !investor.curated
          adopted += 1
        end

        investor.assign_attributes(
          name: row.fetch("name"),
          kind: row.fetch("kind"),
          one_liner: row["one_liner"],
          website: row["website"],
          country: row["country"],
          hq_city: city_for(row["city"], row["country"]),
          stages: Array(row["stages"]),
          state: "published",
          curated: true
        )
        investor.save!

        apply_sectors(investor, Array(row["sectors"]))
      end

      io.puts "  investors: #{Investor.count} total (#{created} new, #{adopted} adopted from suggestions)"

      seed_lists(io: io)
    end

    # Starting points, so the index is not a wall of thirty names to a founder
    # who does not yet know what to filter for.
    #
    # Every list here is a FACTUAL grouping — where a firm is, what stage it
    # works at, what kind of money it is. Nothing that implies a judgement about
    # any of them: an editorial list called "the ones worth talking to" would be
    # the platform rating investors in its own voice, which is precisely what
    # the ratings exist to avoid.
    LISTS = {
      "Berlin, early stage" => {
        description: "Firms based in Berlin that invest at pre-seed or seed.",
        select: ->(i) { i.hq_city&.name == "Berlin" && (i.stages & %w[pre_seed seed]).any? }
      },
      "Accelerators and programmes" => {
        description: "Fixed-term programmes with a standard offer, rather than a negotiated round.",
        select: ->(i) { i.kind == "accelerator" }
      },
      "Grants and public funding" => {
        description: "Non-dilutive or partly non-dilutive money, mostly with an application deadline.",
        select: ->(i) { i.kind == "grant" || i.name.include?("Gründerfonds") }
      }
    }.freeze

    def self.seed_lists(io: $stdout)
      # Curated content, so curated sources only. Without the demo_record
      # exclusion a developer who has run db:demo:seed gets synthetic firms
      # silently folded into a list that ships as real reference data — and the
      # composition of the list then depends on whether demo data happened to be
      # loaded when the seed last ran.
      investors = Investor.listed.where(demo_record: false).includes(:hq_city).to_a

      LISTS.each do |title, spec|
        list = InvestorList.find_or_initialize_by(slug: InvestorList.slugify(title))
        list.assign_attributes(title: title, description: spec[:description], state: "published")
        list.save!

        investors.select(&spec[:select]).each { |investor| list.add!(investor) }
      end

      io.puts "  investor lists: #{InvestorList.count} (#{InvestorListEntry.count} entries)"
    end

    # Matched against the committed city list rather than geocoded, for the same
    # reason City exists at all: a geocoder would send data to a third party on
    # every save for something a 260-row CSV already answers. An unmatched city
    # is simply left blank — `country` still carries the useful half.
    def self.city_for(name, country)
      return nil if name.blank?

      City.find_by(name: name, country: country) || City.find_by(name: name)
    end

    # Sectors reuse the shared `domain` vocabulary, through the same entry point
    # members' free text goes through, so a seeded sector and a typed one can
    # never end up as two rows.
    def self.apply_sectors(investor, labels)
      labels.each do |label|
        tag = Tag.normalize_and_find_or_create(label, kind: "domain")
        next if tag.nil?

        investor.taggings.find_or_create_by!(tag: tag)
      end
    end
  end
end
