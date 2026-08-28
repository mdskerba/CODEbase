require "rails_helper"

# Taggings are polymorphic from day one (plan: P2-1). The forum will hang off
# the same tag vocabulary, so nothing here may assume people and projects are
# the only taggable things — hence a stand-in rather than a real model.
class TaggableDouble < ApplicationRecord
  self.table_name = "taggable_doubles"
  has_many :taggings, as: :taggable, dependent: :destroy
  has_many :tags, through: :taggings
end

RSpec.describe Tagging do
  before(:all) do
    ActiveRecord::Base.connection.create_table(:taggable_doubles, id: :uuid, force: true) do |t|
      t.string :name
    end
  end

  after(:all) do
    ActiveRecord::Base.connection.drop_table(:taggable_doubles, if_exists: true)
  end

  let(:taggable) { TaggableDouble.create!(name: "thing") }
  let(:tag) { create(:tag, kind: "tech", label: "React") }

  it "attaches a tag to any record" do
    Tagging.create!(tag: tag, taggable: taggable)

    expect(taggable.reload.tags).to eq([ tag ])
  end

  it "refuses to attach the same tag twice" do
    Tagging.create!(tag: tag, taggable: taggable)

    expect { Tagging.create!(tag: tag, taggable: taggable) }
      .to raise_error(ActiveRecord::RecordInvalid)
  end

  it "lets two different records share a tag" do
    other = TaggableDouble.create!(name: "other")
    Tagging.create!(tag: tag, taggable: taggable)

    expect { Tagging.create!(tag: tag, taggable: other) }.not_to raise_error
  end

  it "stores against the canonical tag, so merged tags do not fragment search" do
    canonical = create(:tag, kind: "tech", label: "JavaScript")
    merged = create(:tag, kind: "tech", label: "JS", merged_into: canonical)

    tagging = Tagging.create!(tag: merged, taggable: taggable)

    expect(tagging.tag).to eq(canonical)
  end

  it "goes away with the record it describes" do
    Tagging.create!(tag: tag, taggable: taggable)

    expect { taggable.destroy }.to change(Tagging, :count).by(-1)
    expect(Tag.exists?(tag.id)).to be(true), "the tag vocabulary must outlive any one record"
  end
end
