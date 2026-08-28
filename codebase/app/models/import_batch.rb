# A record of one bulk import, with its per-row errors.
#
# Kept rather than discarded because seeding the archive (Phase 0) is an
# iterative job: run, read the errors, fix the file, run again.
class ImportBatch < ApplicationRecord
  SOURCES = %w[csv github].freeze
  STATES = %w[pending completed failed].freeze

  belongs_to :created_by, class_name: "Person", optional: true

  validates :source, inclusion: { in: SOURCES }
  validates :state, inclusion: { in: STATES }

  scope :newest_first, -> { order(created_at: :desc) }

  def succeeded? = state == "completed" && failed_count.zero?

  def summary
    return "Could not be read" if state == "failed"

    parts = []
    parts << "#{created_count} created" if created_count.positive?
    parts << "#{updated_count} updated" if updated_count.positive?
    parts << "#{failed_count} failed" if failed_count.positive?
    parts.presence&.join(", ") || "Nothing to import"
  end
end
