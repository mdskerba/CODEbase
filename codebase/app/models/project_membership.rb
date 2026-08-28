# Who worked on what, and whether they have said so themselves.
#
# Story 17: "As a person named on someone else's project, I want to confirm or
# decline that credit, so I am not attributed to work I did not do." Attribution
# is a claim about a real person, so it needs their agreement.
class ProjectMembership < ApplicationRecord
  STATES = %w[pending confirmed declined].freeze

  # What a member's name becomes after they erase their account. The project
  # keeps the shape of its team without keeping the person (P0-9).
  ANONYMISED_LABEL = "Former member".freeze

  enum :state, STATES.index_by(&:itself), validate: true

  belongs_to :project
  belongs_to :person, optional: true
  belongs_to :invited_by, class_name: "Person", optional: true

  validates :person_id, uniqueness: { scope: :project_id }, if: -> { person_id.present? }
  validate :has_a_subject

  scope :confirmed, -> { where(state: "confirmed") }
  scope :pending, -> { where(state: "pending") }
  scope :credited, -> { where(state: "confirmed") }

  def confirm!
    update!(state: "confirmed", responded_at: Time.current)
  end

  def decline!
    update!(state: "declined", responded_at: Time.current)
  end

  def anonymised? = person_id.nil?

  def display_name
    anonymised? ? (anonymised_label || ANONYMISED_LABEL) : person.full_name
  end

  private

  def has_a_subject
    return if person_id.present? || anonymised_label.present?

    errors.add(:base, "a membership needs either a person or an anonymised label")
  end
end
