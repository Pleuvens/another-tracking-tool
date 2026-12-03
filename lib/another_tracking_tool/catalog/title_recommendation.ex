defmodule AnotherTrackingTool.Catalog.TitleRecommendation do
  use AnotherTrackingTool.Schema

  alias AnotherTrackingTool.Catalog.MediaItem

  schema "title_recommendations" do
    field :rank, :integer

    belongs_to :source, MediaItem
    belongs_to :recommended, MediaItem

    timestamps(updated_at: false)
  end
end
