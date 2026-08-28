# Story 17: confirming or declining a credit on someone else's project.
#
# Attribution is a claim about a real person, so only that person may accept it.
class ProjectMembershipsController < ApplicationController
  before_action :load_project, only: %i[create]
  before_action :load_own_membership, only: %i[confirm decline]

  # Invite someone by directory search (P0-3 AC 1).
  def create
    unless @project.member?(current_person)
      return redirect_to project_path(@project), alert: "Only a member can invite others."
    end

    person = Person.active.find_by(id: params[:person_id])
    return redirect_to project_path(@project), alert: "That member could not be found." if person.nil?

    if @project.invite!(person, invited_by: current_person, role: params[:role])
      redirect_to project_path(@project), notice: "Invitation sent. They will appear once they confirm."
    else
      # Covers both "already invited" and AC 3's "the same inviter cannot
      # re-trigger a declined invitation".
      redirect_to project_path(@project),
        alert: "That person has already been invited, or has declined this invitation."
    end
  end

  def confirm
    @membership.confirm!
    redirect_to project_path(@membership.project), notice: "You are now credited on this project."
  end

  def decline
    @membership.decline!
    redirect_to root_path, notice: "Declined. You will not be credited, and this cannot be re-sent by the same person."
  end

  private

  def load_project
    @project = Project.kept.find_by(id: params[:project_id])
    redirect_to projects_path, alert: "Project not found." if @project.nil?
  end

  # Only ever the current member's own membership. Nobody confirms on
  # another person's behalf.
  def load_own_membership
    @membership = ProjectMembership.find_by(id: params[:id], person: current_person)

    return if @membership.present?

    render inertia: "Errors/NotFound", props: {}, status: :not_found
  end
end
