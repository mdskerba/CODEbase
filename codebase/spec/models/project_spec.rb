require "rails_helper"

RSpec.describe Project do
  describe "validations" do
    it { is_expected.to validate_presence_of(:title) }
    it { is_expected.to validate_presence_of(:one_liner) }

    it "caps the one-liner at 140 characters, as specified" do
      expect(build(:project, one_liner: "x" * 141)).not_to be_valid
      expect(build(:project, one_liner: "x" * 140)).to be_valid
    end

    it "rejects a type outside the vocabulary" do
      expect(build(:project, type_of: "performance-art")).not_to be_valid
    end

    it "rejects a status outside the vocabulary" do
      expect(build(:project, status: "vibing")).not_to be_valid
    end

    it "defaults to being visible to all members" do
      expect(described_class.new.visibility).to eq("all_members")
    end

    it "requires the semester range to run forwards" do
      earlier = create(:semester, season: "summer", year: 2022)
      later = create(:semester, season: "winter", year: 2023)

      expect(build(:project, start_semester: later, end_semester: earlier)).not_to be_valid
      expect(build(:project, start_semester: earlier, end_semester: later)).to be_valid
    end

    it "allows a single-semester project" do
      semester = create(:semester)

      expect(build(:project, start_semester: semester, end_semester: semester)).to be_valid
    end
  end

  describe "membership" do
    let(:project) { create(:project) }
    let(:creator) { project.created_by }
    let(:invitee) { create(:person) }

    it "credits the creator as a confirmed member without asking" do
      expect(project.confirmed_members).to include(creator)
    end

    # AC 2 / story 17: nobody is attributed to work they have not confirmed.
    describe "an invited member who has not responded" do
      before { project.invite!(invitee, invited_by: creator) }

      it "is pending, not confirmed" do
        expect(project.reload.confirmed_members).not_to include(invitee)
        expect(project.pending_members).to include(invitee)
      end

      it "does not make the project appear on their profile" do
        expect(invitee.reload.projects).not_to include(project)
      end
    end

    describe "confirming" do
      before do
        project.invite!(invitee, invited_by: creator)
        project.membership_for(invitee).confirm!
      end

      it "credits them" do
        expect(project.reload.confirmed_members).to include(invitee)
      end

      it "puts the project on their profile" do
        expect(invitee.reload.projects).to include(project)
      end
    end

    # AC 3.
    describe "declining" do
      before do
        project.invite!(invitee, invited_by: creator)
        project.membership_for(invitee).decline!
      end

      it "removes the association from the project" do
        expect(project.reload.confirmed_members).not_to include(invitee)
        expect(project.pending_members).not_to include(invitee)
      end

      it "keeps the project off their profile" do
        expect(invitee.reload.projects).not_to include(project)
      end

      it "cannot be re-triggered by the same inviter" do
        expect(project.invite!(invitee, invited_by: creator)).to be(false)
        expect(project.reload.pending_members).not_to include(invitee)
      end

      it "can still be offered by a different member, once" do
        someone_else = create(:person)
        project.memberships.create!(person: someone_else, state: "confirmed")

        expect(project.invite!(invitee, invited_by: someone_else)).to be(true)
        expect(project.reload.pending_members).to include(invitee)
      end
    end

    it "does not invite the same person twice" do
      project.invite!(invitee, invited_by: creator)

      expect(project.invite!(invitee, invited_by: creator)).to be(false)
      expect(project.memberships.where(person: invitee).count).to eq(1)
    end
  end

  # AC 4. This is the archive value: four cohorts of work that nobody can find
  # is exactly the problem the directory exists to fix.
  describe "when every member has departed" do
    it "stays visible and stays attributed" do
      project = create(:project, title: "Abandoned but useful")
      departed = project.created_by

      Privacy::Eraser.new(departed).call

      project.reload
      expect(project).to be_persisted
      expect(project.deleted_at).to be_nil
      expect(described_class.listed).to include(project)
      expect(project.credit_list).to eq([ "Former member" ])
    end

    it "never cascades a person's deletion into the project" do
      project = create(:project)

      expect { Privacy::Eraser.new(project.created_by).call }.not_to change(described_class, :count)
    end
  end

  # AC 5. The criterion permits a majority vote OR soft delete; soft delete is
  # materially less machinery and is what we build.
  describe "deletion" do
    let!(:project) { create(:project) }

    it "is a soft delete, so the record survives" do
      expect { project.soft_delete!(by: project.created_by) }.not_to change(described_class, :count)

      expect(project.reload.deleted_at).to be_present
    end

    it "removes it from the listed set" do
      project.soft_delete!(by: project.created_by)

      expect(described_class.listed).not_to include(project.reload)
    end

    it "is reversible, because a shared record should not be destroyable by one person" do
      project.soft_delete!(by: project.created_by)
      project.restore!

      expect(project.reload.deleted_at).to be_nil
      expect(described_class.listed).to include(project)
    end

    it "can only be done by a confirmed member" do
      stranger = create(:person)

      expect { project.soft_delete!(by: stranger) }.to raise_error(Project::NotAMemberError)
    end
  end

  describe ".listed" do
    it "excludes private projects and soft-deleted ones" do
      visible = create(:project)
      private_project = create(:project, visibility: "private")
      deleted = create(:project).tap { |p| p.soft_delete!(by: p.created_by) }

      expect(described_class.listed).to include(visible)
      expect(described_class.listed).not_to include(private_project, deleted)
    end
  end

  describe "#visible_to?" do
    let(:student) { create(:person, status: "student") }
    let(:alumnus) { create(:person, status: "alumnus") }

    it "shows an all-members project to anyone signed in" do
      expect(create(:project).visible_to?(student)).to be(true)
    end

    it "hides an alumni-only project from a current student" do
      project = create(:project, visibility: "alumni_only")

      expect(project.visible_to?(student)).to be(false)
      expect(project.visible_to?(alumnus)).to be(true)
    end

    it "shows a private project only to its own members" do
      project = create(:project, visibility: "private")

      expect(project.visible_to?(student)).to be(false)
      expect(project.visible_to?(project.created_by)).to be(true)
    end

    it "shows nothing to nobody" do
      expect(create(:project).visible_to?(nil)).to be(false)
    end
  end
end
