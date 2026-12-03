defmodule AnotherTrackingTool.Catalog.Recommendations do
  import Ecto.Query

  alias AnotherTrackingTool.Catalog
  alias AnotherTrackingTool.Catalog.{MediaItem, TitleRecommendation}
  alias AnotherTrackingTool.Repo

  def sync(%MediaItem{} = media_item) do
    with {:ok, attrs_list} <- Catalog.provider_for(media_item.kind).recommendations(media_item) do
      recommended = upsert_shells(attrs_list)
      Enum.each(recommended, &Catalog.ensure_details/1)
      replace(media_item, recommended)
    end
  end

  def recommended_by(source_ids) do
    Repo.all(
      from r in TitleRecommendation,
        where: r.source_id in ^source_ids,
        preload: [recommended: :tmdb_genres]
    )
  end

  def needing_sync(media_item_ids, synced_before) do
    Repo.all(
      from m in MediaItem,
        where:
          m.id in ^media_item_ids and
            (is_nil(m.recommendations_synced_at) or m.recommendations_synced_at < ^synced_before)
    )
  end

  defp upsert_shells(attrs_list) do
    Enum.flat_map(attrs_list, fn attrs ->
      case Catalog.upsert_media_item(attrs) do
        {:ok, media_item} -> [media_item]
        _error -> []
      end
    end)
  end

  defp replace(source, recommended) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    rows =
      recommended
      |> Enum.with_index(1)
      |> Enum.map(fn {media_item, rank} ->
        %{
          id: Ecto.UUID.generate(),
          source_id: source.id,
          recommended_id: media_item.id,
          rank: rank,
          inserted_at: now
        }
      end)

    Repo.transact(fn ->
      Repo.delete_all(from r in TitleRecommendation, where: r.source_id == ^source.id)
      Repo.insert_all(TitleRecommendation, rows, on_conflict: :nothing)
      Catalog.update_media_item(source, %{recommendations_synced_at: now})
    end)
  end
end
