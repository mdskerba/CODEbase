# A join table rather than an enum column on people, from day one (P2-2).
# Staff, faculty, mentors and partner companies are explicitly out of scope for
# v1 (NG7), but the PRD is equally explicit that adding them later must not be a
# painful migration — so the shape is here now and only the roles are unused.
class PersonRole < ApplicationRecord
  ROLES = %w[member admin moderator staff faculty mentor partner].freeze

  enum :role, ROLES.index_by(&:itself), validate: true

  belongs_to :person
  belongs_to :granted_by, class_name: "Person", optional: true

  validates :granted_at, presence: true

  scope :active, -> { where(revoked_at: nil) }

  before_validation { self.granted_at ||= Time.current }
end
