require "rails_helper"

# The other half of the visibility promise. PersonPresenter stops a hidden field
# being DISPLAYED; this stops it being FOUND. Both are required — a search that
# matches on a hidden bio and returns the person has disclosed the bio's
# contents whether or not it renders them.
RSpec.describe Search::DocumentBuilder do
  def rebuild(person)
    described_class.new(person).call
    person.reload
  end

  describe "a field visible to all members" do
    it "goes into both documents" do
      person = create(:person, headline: "Distributed systems and coffee")
      rebuild(person)

      expect(person.search_doc_public.to_s).to include("distribut")
      expect(person.search_doc_alumni.to_s).to include("distribut")
    end

    it "goes into both plain-text twins, for trigram matching" do
      person = create(:person, headline: "Distributed systems")
      rebuild(person)

      expect(person.search_text_public).to include("Distributed")
      expect(person.search_text_alumni).to include("Distributed")
    end
  end

  describe "an alumni-only field" do
    let(:person) do
      create(:person, bio: "Secretsauce methodology", field_visibility: { "bio" => "alumni_only" })
    end

    it "stays out of the public document" do
      rebuild(person)

      expect(person.search_doc_public.to_s).not_to include("secretsauce")
      expect(person.search_text_public.to_s.downcase).not_to include("secretsauce")
    end

    it "goes into the alumni document" do
      rebuild(person)

      expect(person.search_doc_alumni.to_s).to include("secretsauce")
    end
  end

  describe "a hidden field" do
    let(:person) do
      create(:person, bio: "Unfindablephrase here", field_visibility: { "bio" => "hidden" })
    end

    # The core guarantee of AC 6.
    it "goes into neither document" do
      rebuild(person)

      expect(person.search_doc_public.to_s).not_to include("unfindablephrase")
      expect(person.search_doc_alumni.to_s).not_to include("unfindablephrase")
    end

    it "goes into neither plain-text twin either" do
      rebuild(person)

      expect(person.search_text_public.to_s.downcase).not_to include("unfindablephrase")
      expect(person.search_text_alumni.to_s.downcase).not_to include("unfindablephrase")
    end
  end

  describe "the name" do
    # Always searchable: a directory where you cannot look someone up by name
    # is not a directory. There is no visibility toggle for full_name.
    it "is always in both documents" do
      person = create(:person, full_name: "Ada Lovelace", field_visibility: { "bio" => "hidden" })
      rebuild(person)

      expect(person.search_doc_public.to_s).to include("ada")
      expect(person.search_doc_alumni.to_s).to include("ada")
    end
  end

  describe "contact_email" do
    it "is in neither document, because it is never searchable by anyone" do
      person = create(:person, contact_email: "private@code.berlin")
      rebuild(person)

      expect(person.search_text_public.to_s).not_to include("private@code.berlin")
      expect(person.search_text_alumni.to_s).not_to include("private@code.berlin")
    end
  end

  describe "can_help_with and skills" do
    it "indexes can_help_with, which is the field that makes results actionable" do
      person = create(:person, can_help_with: [ "German freelancing law" ])
      rebuild(person)

      expect(person.search_doc_public.to_s).to include("freelanc")
    end

    it "indexes skill tags" do
      person = create(:person)
      tag = Tag.normalize_and_find_or_create("React Native", kind: "tech")
      person.taggings.create!(tag: tag)

      rebuild(person)

      expect(person.search_doc_public.to_s).to include("nativ")
    end

    it "respects a hidden skills setting" do
      person = create(:person, field_visibility: { "skills" => "hidden" })
      tag = Tag.normalize_and_find_or_create("Kubernetes", kind: "tech")
      person.taggings.create!(tag: tag)

      rebuild(person)

      expect(person.search_doc_public.to_s).not_to include("kubernet")
      expect(person.search_doc_alumni.to_s).not_to include("kubernet")
    end
  end

  describe "rebuilding on save" do
    it "happens automatically, so the index cannot drift from the record" do
      person = create(:person, headline: "First headline")
      expect(person.reload.search_text_public).to include("First headline")

      person.update!(headline: "Second headline")

      expect(person.reload.search_text_public).to include("Second headline")
      expect(person.reload.search_text_public).not_to include("First headline")
    end

    it "reacts to a visibility change without the field itself changing" do
      person = create(:person, bio: "Nowyouseeme")
      expect(person.reload.search_doc_public.to_s).to include("nowyouseeme")

      person.update!(field_visibility: { "bio" => "hidden" })

      expect(person.reload.search_doc_public.to_s).not_to include("nowyouseeme")
    end
  end

  describe "projects" do
    it "indexes the text a person would actually search for" do
      project = create(:project, title: "Thesis Finder", one_liner: "Find prior theses by topic",
        description: "Built with Postgres full text search")
      described_class.new(project).call

      doc = project.reload.search_doc.to_s
      expect(doc).to include("thesi")
      expect(doc).to include("postgr")
    end

    it "indexes tech and domain tags" do
      project = create(:project)
      project.taggings.create!(tag: Tag.normalize_and_find_or_create("Elixir", kind: "tech"))
      described_class.new(project).call

      expect(project.reload.search_doc.to_s).to include("elixir")
    end
  end
end
