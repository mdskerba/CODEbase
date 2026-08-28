require "rails_helper"

# P1-3's GitHub half. No network in the suite: Net::HTTP is stubbed, so these
# describe how the importer treats a response, not whether GitHub is reachable.
RSpec.describe Imports::GithubImporter do
  let(:admin) { create(:person, :admin) }

  def stub_github(payload, code: "200")
    response = (code == "200" ? Net::HTTPOK : Net::HTTPNotFound).new("1.1", code, "OK")
    allow(response).to receive(:body).and_return(payload.to_json)
    allow(Net::HTTP).to receive(:start).and_return(response)
  end

  def repo_payload(overrides = {})
    {
      "name" => "thesis-finder", "description" => "Find prior theses by topic",
      "html_url" => "https://github.com/code/thesis-finder", "language" => "Ruby"
    }.merge(overrides)
  end

  it "creates a project from a repository" do
    stub_github(repo_payload)

    batch = described_class.new("code/thesis-finder", created_by: admin).call

    expect(batch.created_count).to eq(1)
    expect(Project.find_by(import_key: "github:code/thesis-finder")).to have_attributes(
      title: "Thesis Finder",
      one_liner: "Find prior theses by topic",
      created_by: admin
    )
  end

  # The bug this file was written for. `status` has a database default of
  # "active", so the previous `project.status.presence || "dormant"` never fell
  # through and every imported repository landed as active — filling the
  # directory with projects nobody is really running, which is the outcome the
  # importer's own comment says it exists to prevent.
  it "lands a newly imported repository as dormant, not active" do
    stub_github(repo_payload)

    described_class.new("code/thesis-finder", created_by: admin).call

    expect(Project.find_by(import_key: "github:code/thesis-finder").status).to eq("dormant")
  end

  it "does not overwrite a status somebody has since corrected" do
    stub_github(repo_payload)
    described_class.new("code/thesis-finder", created_by: admin).call
    Project.find_by(import_key: "github:code/thesis-finder").update!(status: "active")

    described_class.new("code/thesis-finder", created_by: admin).call

    expect(Project.find_by(import_key: "github:code/thesis-finder").status).to eq("active")
  end

  it "accepts a full URL as readily as owner/repo, and does not import it twice" do
    stub_github(repo_payload)

    batch = described_class.new(
      "https://github.com/code/thesis-finder\ncode/thesis-finder\n",
      created_by: admin
    ).call

    expect(batch.row_count).to eq(1)
    expect(Project.where(import_key: "github:code/thesis-finder").count).to eq(1)
  end

  it "reports a repository it cannot fetch and imports the rest" do
    stub_github(repo_payload, code: "404")

    batch = described_class.new("code/missing", created_by: admin).call

    expect(batch.failed_count).to eq(1)
    expect(batch.errors_report.first["error"]).to match(/Could not fetch/)
  end

  it "tags the project with the repository language" do
    stub_github(repo_payload("language" => "Rust"))

    described_class.new("code/thesis-finder", created_by: admin).call

    expect(Project.find_by(import_key: "github:code/thesis-finder").tags.pluck(:label)).to include("Rust")
  end
end
