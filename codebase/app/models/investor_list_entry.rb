# One investor's place on one curated list.
#
# `note` is where the editorial value of a list actually sits: "writes the first
# cheque rather than following" is worth more to a founder than the firm's own
# one-liner.
class InvestorListEntry < ApplicationRecord
  MAX_NOTE = 200

  belongs_to :investor_list
  belongs_to :investor

  validates :position, presence: true
  validates :note, length: { maximum: MAX_NOTE }
end
