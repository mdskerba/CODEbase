require "rails_helper"

# Curated lists shipped with a schema, a filter and a read path but no way to
# create one — so the section never rendered and the tables stayed empty. These
# cover the write path, and the boundary that keeps it admin-only.
RSpec.describe "Investor lists", type: :request do
  let(:member) { create(:person) }
  let(:moderator) { create(:person).tap { |p| p.grant_role!("moderator") } }
  let(:investor) { create(:investor, name: "Cherry Ventures") }

  describe "as an ordinary member" do
    before { sign_in_as(member) }

    it "cannot create a list" do
      expect {
        post admin_investor_lists_path, params: { investor_list: { title: "Mine" } }
      }.not_to change(InvestorList, :count)

      expect(response).to have_http_status(:not_found)
    end

    it "cannot add to or delete an existing one" do
      list = create(:investor_list)

      post add_investor_admin_investor_list_path(list), params: { investor_id: investor.id }
      expect(list.reload.entries).to be_empty

      delete admin_investor_list_path(list)
      expect(InvestorList.exists?(list.id)).to be(true)
    end

    it "sees only published lists on the index" do
      create(:investor_list, title: "Ready", state: "published").add!(investor)
      create(:investor_list, title: "Still A Draft", state: "draft").add!(investor)

      get investors_path

      expect(response.body).to include("Ready")
      expect(response.body).not_to include("Still A Draft")
    end

    it "can filter the index down to a published list" do
      other = create(:investor, name: "Not On The List")
      create(:investor_list, title: "Shortlist", state: "published").add!(investor)

      get investors_path, params: { list: "shortlist" }

      expect(response.body).to include("Cherry Ventures")
      expect(response.body).not_to include("Not On The List")
    end
  end

  describe "as a moderator" do
    before { sign_in_as(moderator) }

    it "creates a list as a draft, so it is assembled before anyone sees it" do
      post admin_investor_lists_path, params: {
        investor_list: { title: "Berlin, pre-seed", description: "Writes early." }
      }

      expect(InvestorList.last).to have_attributes(
        title: "Berlin, pre-seed", slug: "berlin-pre-seed",
        state: "draft", curated_by_id: moderator.id
      )
    end

    it "adds an investor by slug, with a note" do
      list = create(:investor_list)

      post add_investor_admin_investor_list_path(list),
        params: { investor_id: investor.slug, note: "Writes the first cheque" }

      expect(list.reload.entries.first).to have_attributes(
        investor_id: investor.id, note: "Writes the first cheque"
      )
    end

    it "refuses to add an investor that is not published" do
      list = create(:investor_list)
      proposed = create(:investor, :proposed)

      post add_investor_admin_investor_list_path(list), params: { investor_id: proposed.id }

      expect(list.reload.entries).to be_empty
      expect(flash[:alert]).to match(/No published investor/)
    end

    it "adding the same investor twice is a no-op rather than an error" do
      list = create(:investor_list)

      2.times { post add_investor_admin_investor_list_path(list), params: { investor_id: investor.id } }

      expect(list.reload.entries.size).to eq(1)
    end

    it "removes an investor without touching the investor itself" do
      list = create(:investor_list)
      list.add!(investor)

      delete remove_investor_admin_investor_list_path(list), params: { investor_id: investor.id }

      expect(list.reload.entries).to be_empty
      expect(Investor.exists?(investor.id)).to be(true)
    end

    it "publishes and unpublishes" do
      list = create(:investor_list, state: "draft")

      patch admin_investor_list_path(list), params: { investor_list: { state: "published" } }
      expect(list.reload.state).to eq("published")

      patch admin_investor_list_path(list), params: { investor_list: { state: "draft" } }
      expect(list.reload.state).to eq("draft")
    end

    # The same trap the rating state fell into: an absent key must not be read
    # as a request to reset the field.
    it "renaming a published list does not quietly unpublish it" do
      list = create(:investor_list, state: "published")

      patch admin_investor_list_path(list), params: { investor_list: { title: "Renamed" } }

      expect(list.reload).to have_attributes(title: "Renamed", state: "published")
    end

    it "deleting a list leaves every investor and rating alone" do
      list = create(:investor_list)
      list.add!(investor)
      rating = create(:investor_rating, investor: investor)

      delete admin_investor_list_path(list)

      expect(InvestorList.exists?(list.id)).to be(false)
      expect(Investor.exists?(investor.id)).to be(true)
      expect(InvestorRating.exists?(rating.id)).to be(true)
    end
  end
end
