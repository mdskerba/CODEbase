require "rails_helper"

RSpec.describe "Application smoke test", type: :request do
  it "renders a page through Inertia" do
    # The root is behind the auth wall now, so the sign-in page is the
    # Inertia-rendered page reachable without a session.
    get sign_in_path

    expect(response).to have_http_status(:ok)
    expect(response.body).to include("data-page")
  end

  it "has the Postgres extensions the search design depends on" do
    extensions = ActiveRecord::Base.connection.select_values(
      "SELECT extname FROM pg_extension"
    )

    expect(extensions).to include("pg_trgm", "unaccent")
  end

  it "can compute trigram similarity, which is what makes search typo-tolerant" do
    similarity = ActiveRecord::Base.connection.select_value(
      "SELECT similarity('markuss', 'markus')"
    )

    expect(similarity.to_f).to be > 0.5
  end
end
