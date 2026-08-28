require "rails_helper"

# P1-3. Phase 0: "A directory that launches empty does not recover."
RSpec.describe Imports::CsvImporter do
  let(:admin) { create(:person, :admin) }

  def csv(rows)
    header = "import_key,title,one_liner,type,status,start_semester,tech_tags,domain_tags,repo,members"
    ([ header ] + rows).join("\n")
  end

  it "creates projects from a file" do
    batch = described_class.new(csv([
      "thesis-2022,Thesis Finder,Find prior theses by topic,study_project,shipped,WS22,React;PostgreSQL,Education and EdTech,https://github.com/x/y,"
    ]), created_by: admin).call

    expect(batch.created_count).to eq(1)
    project = Project.find_by(import_key: "thesis-2022")
    expect(project).to have_attributes(title: "Thesis Finder", type_of: "study_project", status: "shipped")
  end

  # The property that makes the tool usable: whoever seeds the archive will run
  # it more than once, with corrections.
  describe "idempotency" do
    let(:file) { csv([ "p1,Original Title,A one liner,study_project,dormant,,,,," ]) }

    it "updates rather than duplicating on a second run" do
      described_class.new(file, created_by: admin).call

      expect { described_class.new(file, created_by: admin).call }.not_to change(Project, :count)
    end

    it "reports the second run as an update" do
      described_class.new(file, created_by: admin).call
      batch = described_class.new(file, created_by: admin).call

      expect(batch).to have_attributes(created_count: 0, updated_count: 1)
    end

    it "applies corrections from the newer file" do
      described_class.new(file, created_by: admin).call
      described_class.new(csv([ "p1,Corrected Title,A one liner,study_project,dormant,,,,," ]),
        created_by: admin).call

      expect(Project.find_by(import_key: "p1").title).to eq("Corrected Title")
    end
  end

  # One bad row must not sink the file. Fixing a hand-assembled CSV one typo
  # per run is how a seeding tool goes unused.
  describe "per-row errors" do
    it "imports the good rows and reports the bad one" do
      batch = described_class.new(csv([
        "ok-1,Good Project,Fine,study_project,dormant,,,,,",
        ",Missing Key,Also fine,study_project,dormant,,,,,",
        "ok-2,Another Good One,Fine,study_project,dormant,,,,,"
      ]), created_by: admin).call

      expect(batch.created_count).to eq(2)
      expect(batch.failed_count).to eq(1)
    end

    it "names the row number a human would look for" do
      batch = described_class.new(csv([
        "ok-1,Good,Fine,study_project,dormant,,,,,",
        ",Bad,Fine,study_project,dormant,,,,,"
      ]), created_by: admin).call

      # Header is line 1, first data row is line 2, so the bad row is line 3.
      expect(batch.errors_report.first["row"]).to eq(3)
    end

    it "reports a missing required column rather than importing nothing silently" do
      batch = described_class.new("title,one_liner\nA,B", created_by: admin).call

      expect(batch.state).to eq("failed")
      expect(batch.errors_report.first["error"]).to match(/import_key/)
    end

    it "survives a malformed file" do
      batch = described_class.new("import_key,title\n\"unclosed", created_by: admin).call

      expect(batch.state).to eq("failed")
    end
  end

  describe "tags" do
    it "routes them through the shared vocabulary" do
      create(:tag, kind: "tech", label: "React", curated: true)

      described_class.new(csv([
        "p1,Tagged,Fine,study_project,dormant,,react;rust,Climate and Sustainability,,"
      ]), created_by: admin).call

      project = Project.find_by(import_key: "p1")
      expect(project.tech_tags.map(&:label)).to contain_exactly("React", "rust")
      expect(project.domain_tags.map(&:label)).to eq([ "Climate and Sustainability" ])
      expect(Tag.where(kind: "tech", slug: "react").count).to eq(1)
    end
  end

  # Story 17 does not stop applying because the attribution arrived in a
  # spreadsheet rather than through the UI.
  describe "members" do
    it "adds them as pending, never confirmed" do
      person = create(:person, full_name: "Ada Lovelace")

      described_class.new(csv([
        "p1,Credited,Fine,study_project,dormant,,,,,Ada Lovelace"
      ]), created_by: admin).call

      project = Project.find_by(import_key: "p1")
      expect(project.pending_members).to include(person)
      expect(project.confirmed_members).not_to include(person)
    end

    it "skips a name nobody matches, rather than failing the row" do
      batch = described_class.new(csv([
        "p1,Uncredited,Fine,study_project,dormant,,,,,Nobody In Particular"
      ]), created_by: admin).call

      expect(batch.created_count).to eq(1)
      expect(batch.failed_count).to eq(0)
    end
  end

  describe "defaults" do
    it "treats an imported project as dormant unless told otherwise" do
      described_class.new(csv([ "p1,Old Thing,Fine,,,,,,," ]), created_by: admin).call

      expect(Project.find_by(import_key: "p1").status).to eq("dormant")
    end

    it "truncates an over-long one-liner rather than rejecting the row" do
      described_class.new(csv([ "p1,Verbose,#{'x' * 200},,,,,,," ]), created_by: admin).call

      expect(Project.find_by(import_key: "p1").one_liner.length).to be <= Project::MAX_ONE_LINER
    end
  end
end
