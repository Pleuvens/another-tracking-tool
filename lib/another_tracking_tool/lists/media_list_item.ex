defmodule AnotherTrackingTool.Lists.MediaListItem do
  use AnotherTrackingTool.Schema

  alias AnotherTrackingTool.Catalog.MediaItem
  alias AnotherTrackingTool.Lists.MediaList

  schema "media_list_items" do
    belongs_to :media_list, MediaList
    belongs_to :media_item, MediaItem

    timestamps(type: :utc_datetime_usec, updated_at: false)
  end
end
