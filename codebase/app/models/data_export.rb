# A record that an Art. 15 request was answered, and when.
#
# The export itself is generated on demand and streamed straight to the member
# rather than stored — a file sitting on disk containing everything we know
# about someone is a liability with no upside, and regenerating it costs a
# handful of queries.
class DataExport < ApplicationRecord
  STATES = %w[pending completed failed].freeze

  belongs_to :person

  validates :state, inclusion: { in: STATES }
  validates :requested_at, presence: true

  before_validation { self.requested_at ||= Time.current }

  scope :newest_first, -> { order(requested_at: :desc) }
end
