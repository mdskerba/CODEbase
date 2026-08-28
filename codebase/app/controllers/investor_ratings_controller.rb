# Writing, editing and withdrawing one's own account of one dealing with a firm.
#
# Every action here is scoped to the current member's own rating. There is no
# path in this controller that touches somebody else's — moderation lives in
# Admin::InvestorsController, where it is logged.
class InvestorRatingsController < ApplicationController
  before_action :load_investor
  before_action :load_own_rating, only: %i[update destroy]

  def create
    # Consent for this purpose is asked for here rather than at onboarding:
    # agreeing to appear in a directory is not agreeing to publish attributed
    # opinions about firms under your own name, and a member who never raises
    # money should never be asked the question.
    record_consent_if_offered

    unless Consent.granted?(current_person, "investor_ratings")
      return redirect_to investor_path(@investor),
        alert: "Ratings are published under your name, so we need your agreement first."
    end

    rating = @investor.ratings.build(rating_params)
    rating.author = current_person

    if rating.save
      Event.record(Event::INVESTOR_RATING_SUBMITTED, person: current_person,
        interaction_kind: rating.interaction_kind, investor_kind: @investor.kind)

      redirect_to investor_path(@investor), notice: "Your account of this has been added."
    else
      redirect_to investor_path(@investor), inertia: { errors: rating.errors.to_hash(true) }
    end
  end

  def update
    if @rating.update(rating_params)
      redirect_to investor_path(@investor), notice: "Your rating has been updated."
    else
      redirect_to investor_path(@investor), inertia: { errors: @rating.errors.to_hash(true) }
    end
  end

  # Withdraw, not delete. The row survives so the member can restore it, and so
  # the aggregate arithmetic has a stable history — Art. 17 deletion is a
  # different act with a different route, in Settings.
  def destroy
    @rating.update!(state: "withdrawn")

    redirect_to investor_path(@investor),
      notice: "Your rating has been withdrawn. Nobody else can see it; you can restore it here."
  end

  private

  def load_investor
    @investor = Investor.find_by(slug: params[:investor_id]) ||
      Investor.find_by(id: params[:investor_id])
    @investor = @investor&.canonical

    render_not_found if @investor.nil? || !@investor.state_published?
  end

  # The scope IS the authorisation. Finding by (id, author) rather than finding
  # by id and then comparing means there is no branch to forget.
  def load_own_rating
    @rating = @investor.ratings.find_by(id: params[:id], author_id: current_person.id)

    return render_not_found if @rating.nil?

    # A moderator's takedown is not something the author can edit away.
    return unless @rating.state_hidden_by_moderator?

    redirect_to investor_path(@investor),
      alert: "This rating has been hidden by a moderator and cannot be changed."
  end

  def record_consent_if_offered
    return if params[:consent].blank?

    Privacy::ConsentRecorder.call(
      person: current_person,
      purposes: { "investor_ratings" => params[:consent] },
      ip: request.remote_ip,
      user_agent: request.user_agent
    )
  end

  def render_not_found
    render inertia: "Errors/NotFound", props: {}, status: :not_found
  end

  def rating_params
    permitted = params.expect(investor_rating: [
      :interaction_kind, :interaction_at, :project_id, :body,
      :overall, :responsiveness, :process_clarity, :terms_fairness,
      :helpfulness_after, :would_work_with_again, :state
    ])

    # A member may restore or withdraw their own rating, and nothing else. In
    # particular they must not be able to set `hidden_by_moderator`, nor clear
    # it — load_own_rating already refuses to load a hidden rating at all, and
    # this is the second lock on the same door.
    #
    # An absent key is left absent rather than defaulted, so a create takes the
    # column default and an update that says nothing about state changes none.
    if permitted.key?(:state)
      permitted[:state] = "published" unless permitted[:state].in?(%w[published withdrawn])
    end

    # A radio group needs some value to mean "nothing selected", and the client
    # uses 0. The database does not have that concept — an unanswered axis is
    # NULL, and 0 fails the 1-5 check constraint. Translated here as well as in
    # the form so the rule holds for any client, and so a stray zero reads as
    # "left blank" rather than as a validation error nobody can act on.
    InvestorRating::OPTIONAL_AXES.each do |axis|
      permitted[axis] = nil if permitted[axis].to_s == "0"
    end

    # Only a project the member is actually on. Otherwise the field is a way to
    # attach somebody else's startup to your account of a meeting.
    if permitted[:project_id].present? && !current_person.projects.exists?(id: permitted[:project_id])
      permitted[:project_id] = nil
    end

    permitted
  end
end
