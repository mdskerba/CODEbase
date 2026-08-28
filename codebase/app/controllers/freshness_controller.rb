# P0-7 AC 2: confirming takes one tap and never opens an edit form.
class FreshnessController < ApplicationController
  def confirm
    Retention::Freshness.new(current_person).confirm!
    redirect_back fallback_location: root_path, notice: "Thanks — your profile is marked as current."
  end

  def dismiss
    Retention::Freshness.new(current_person).dismiss!
    redirect_back fallback_location: root_path
  end

  def dismiss_graduation
    Retention::Freshness.new(current_person).dismiss_graduation_prompt!
    redirect_back fallback_location: root_path
  end
end
