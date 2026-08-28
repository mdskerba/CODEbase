# The curated half of OQ-5's answer: "a small curated seed plus free text, with
# periodic merging". Everything seeded here is marked curated, which is what
# lets free-text entry dedupe against it (P0-2 AC 4) and what the tag picker
# offers first.
#
# Free tags created by members are never touched by this seed.
module Seeds
  module Tags
    DATA_FILE = Rails.root.join("db/seeds/data/tags.yml")

    def self.call(io: $stdout)
      data = YAML.load_file(DATA_FILE)
      created = 0
      promoted = 0

      data.each do |kind, labels|
        labels.each do |label|
          slug = Tag.slugify(label)
          tag = Tag.find_or_initialize_by(kind: kind, slug: slug)

          if tag.new_record?
            created += 1
          elsif !tag.curated
            # A member invented this tag before we curated it. Adopt it rather
            # than creating a duplicate, and keep the curated label.
            promoted += 1
          end

          tag.update!(label: label, curated: true)
        end
      end

      io.puts "  tags: #{Tag.count} total (#{created} new, #{promoted} promoted from free text)"
    end
  end
end
