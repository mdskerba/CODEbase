# P0-10 AC 1, story 16. Anyone can report a profile or a project — and, since
# the investor feature, a rating or an investor entry.
#
# The rating case is the one that carries weight. A firm has no account here and
# cannot see what is written about it, so the only route to a correction runs
# through a member who noticed. That makes this endpoint, rather than any
# automated check, the actual safeguard on the free-text field.
class ReportsController < ApplicationController
  def create
    reportable = find_reportable
    return render_not_found if reportable.nil?

    report = Report.new(
      reporter: current_person,
      reportable: reportable,
      reason: params[:reason],
      details: params[:details]
    )

    if report.save
      redirect_back fallback_location: root_path,
        notice: "Thank you — this has been sent to the directory administrator."
    else
      redirect_back fallback_location: root_path,
        alert: report.errors.full_messages.to_sentence
    end
  end

  private

  def find_reportable
    case params[:type]
    when "Person" then Person.find_by(id: params[:id])
    when "Project" then Project.kept.find_by(id: params[:id])
    when "Investor" then Investor.find_by(id: params[:id])
    # Visible only. A rating nobody can read is not reportable, and letting it
    # be would confirm to the reporter that something was taken down — or that
    # its author has withdrawn consent, which is equally none of their business.
    when "InvestorRating" then InvestorRating.visible.find_by(id: params[:id])
    end
  end

  def render_not_found
    render inertia: "Errors/NotFound", props: {}, status: :not_found
  end
end
