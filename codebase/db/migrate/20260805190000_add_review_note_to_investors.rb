# Why a suggestion was not added, in the member's own view.
#
# Suggestions used to be invisible to the person who made them: the entry landed
# in `proposed`, InvestorPresenter returned nil for anyone but a moderator, and
# the member got a flash message and then nothing — no way to tell whether it
# had been published, refused, or simply forgotten.
#
# Making the queue visible is only half an answer, though. There was no way to
# DECLINE a suggestion at all — a moderator could publish it or merge it, and
# anything else sat in `proposed` indefinitely. Showing somebody a queue with no
# exit is worse than not showing it, so declining is now a real outcome, and
# this is where its reason lives.
#
# Mirrors investor_ratings.moderation_note, and for the same stated reason: a
# refusal the author cannot see the ground for is indistinguishable from a bug,
# and they are the only person positioned to correct it.
class AddReviewNoteToInvestors < ActiveRecord::Migration[8.1]
  def change
    add_column :investors, :review_note, :text
  end
end
