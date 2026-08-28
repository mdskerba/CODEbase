require "rails_helper"

RSpec.describe "Projects", type: :request do
  let(:member) { create(:person) }
  let(:other) { create(:person) }

  before { sign_in_as(member) }

  describe "creating" do
    it "credits the creator as a confirmed member (P0-3: members >= 1)" do
      post projects_path, params: {
        project: { title: "Thesis tracker", one_liner: "Tracks theses.", type_of: "thesis" }
      }

      project = Project.last
      expect(project.confirmed_members).to eq([ member ])
    end

    it "routes tech and domain tags through the shared vocabulary" do
      create(:tag, kind: "tech", label: "React", curated: true)

      post projects_path, params: {
        project: {
          title: "A thing", one_liner: "Does a thing.", type_of: "side_project",
          tech_tags: [ "react" ], domain_tags: [ "Climate and Sustainability" ]
        }
      }

      project = Project.last
      expect(project.tech_tags.map(&:label)).to eq([ "React" ])
      expect(project.domain_tags.map(&:label)).to eq([ "Climate and Sustainability" ])
    end

    it "rejects a one-liner over 140 characters" do
      expect {
        post projects_path, params: {
          project: { title: "x", one_liner: "y" * 141, type_of: "startup" }
        }
      }.not_to change(Project, :count)
    end
  end

  describe "viewing" do
    it "shows an all-members project to any member" do
      project = create(:project)

      get project_path(project)

      expect(response).to have_http_status(:ok)
    end

    # Same reasoning as profiles: "it exists but is hidden from you" is itself
    # information about the directory's contents.
    it "returns 404 rather than 403 for a private project" do
      project = create(:project, :private_project, created_by: other)

      get project_path(project)

      expect(response).to have_http_status(:not_found)
    end

    it "returns 404 for a soft-deleted project" do
      project = create(:project)
      project.soft_delete!(by: project.created_by)

      get project_path(project)

      expect(response).to have_http_status(:not_found)
    end

    it "hides an alumni-only project from a current student" do
      project = create(:project, :alumni_only, created_by: other)

      get project_path(project)

      expect(response).to have_http_status(:not_found)
    end
  end

  describe "editing" do
    it "is refused for a non-member, as a 404" do
      project = create(:project, created_by: other)

      get edit_project_path(project)

      expect(response).to have_http_status(:not_found)
    end

    it "is allowed for a confirmed member" do
      project = create(:project, created_by: member)

      get edit_project_path(project)

      expect(response).to have_http_status(:ok)
    end
  end

  describe "inviting and confirming (story 17)" do
    let!(:project) { create(:project, created_by: member) }

    it "does not credit the invitee until they confirm" do
      post project_memberships_path(project), params: { person_id: other.id }

      expect(project.reload.confirmed_members).not_to include(other)
      expect(project.pending_members).to include(other)
      expect(other.reload.projects).not_to include(project)
    end

    it "credits them once they confirm for themselves" do
      post project_memberships_path(project), params: { person_id: other.id }
      membership = project.membership_for(other)

      sign_in_as(other)
      post confirm_membership_path(membership)

      expect(project.reload.confirmed_members).to include(other)
    end

    it "will not let one member confirm on another's behalf" do
      post project_memberships_path(project), params: { person_id: other.id }
      membership = project.membership_for(other)

      # Still signed in as the inviter, not the invitee.
      post confirm_membership_path(membership)

      expect(response).to have_http_status(:not_found)
      expect(project.reload.confirmed_members).not_to include(other)
    end

    it "lets the invitee decline, and blocks the same inviter re-sending (AC 3)" do
      post project_memberships_path(project), params: { person_id: other.id }
      membership = project.membership_for(other)

      sign_in_as(other)
      post decline_membership_path(membership)

      sign_in_as(member)
      post project_memberships_path(project), params: { person_id: other.id }

      expect(project.reload.pending_members).not_to include(other)
      expect(flash[:alert]).to match(/already been invited, or has declined/i)
    end
  end

  describe "archiving" do
    it "soft-deletes rather than destroying (AC 5)" do
      project = create(:project, created_by: member)

      expect { delete project_path(project) }.not_to change(Project, :count)

      expect(project.reload.deleted_at).to be_present
    end

    it "is refused for a non-member" do
      project = create(:project, created_by: other)

      delete project_path(project)

      expect(response).to have_http_status(:not_found)
      expect(project.reload.deleted_at).to be_nil
    end
  end
end
