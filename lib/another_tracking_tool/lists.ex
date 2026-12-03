defmodule AnotherTrackingTool.Lists do
  import Ecto.Query

  alias AnotherTrackingTool.Accounts.User
  alias AnotherTrackingTool.Catalog.{MediaItem, TitleOrder}
  alias AnotherTrackingTool.Lists.{MediaList, MediaListItem}
  alias AnotherTrackingTool.Repo
  alias AnotherTrackingTool.Tracking.WatchEntry

  @cover_size 4

  def list_lists(%User{id: user_id}) do
    lists =
      Repo.all(
        from l in MediaList,
          where: l.user_id == ^user_id,
          order_by: [asc: l.inserted_at, asc: l.id]
      )

    list_ids = Enum.map(lists, & &1.id)
    counts = item_counts(list_ids)
    covers = cover_posters(list_ids)

    Enum.map(lists, fn list ->
      %{
        list: list,
        item_count: Map.get(counts, list.id, 0),
        cover_posters: Map.get(covers, list.id, [])
      }
    end)
  end

  def count_lists(%User{id: user_id}),
    do: Repo.aggregate(from(l in MediaList, where: l.user_id == ^user_id), :count)

  defp item_counts(list_ids) do
    from(i in MediaListItem,
      where: i.media_list_id in ^list_ids,
      group_by: i.media_list_id,
      select: {i.media_list_id, count(i.id)}
    )
    |> Repo.all()
    |> Map.new()
  end

  defp cover_posters(list_ids) do
    ranked =
      from i in MediaListItem,
        join: m in assoc(i, :media_item),
        where: i.media_list_id in ^list_ids,
        windows: [per_list: [partition_by: i.media_list_id, order_by: [desc: i.inserted_at]]],
        select: %{
          list_id: i.media_list_id,
          poster_path: m.poster_path,
          rank: over(row_number(), :per_list)
        }

    from(r in subquery(ranked),
      where: r.rank <= @cover_size,
      order_by: [asc: r.list_id, asc: r.rank]
    )
    |> Repo.all()
    |> Enum.group_by(& &1.list_id, & &1.poster_path)
  end

  def fetch_list(%User{id: user_id}, id) do
    with {:ok, uuid} <- Ecto.UUID.cast(id),
         %MediaList{} = list <- Repo.get_by(MediaList, id: uuid, user_id: user_id) do
      {:ok, list}
    else
      _missing -> {:error, :not_found}
    end
  end

  def change_list(%MediaList{} = list, attrs \\ %{}), do: MediaList.changeset(list, attrs)

  def create_list(%User{id: user_id}, attrs) do
    %MediaList{user_id: user_id}
    |> MediaList.changeset(attrs)
    |> Repo.insert()
  end

  def update_list(%MediaList{} = list, attrs) do
    list
    |> MediaList.changeset(attrs)
    |> Repo.update()
  end

  def delete_list(%MediaList{} = list), do: Repo.delete(list)

  def list_titles(%MediaList{id: list_id, user_id: user_id}, sort) do
    from(i in MediaListItem,
      join: m in assoc(i, :media_item),
      as: :media_item,
      left_join: e in WatchEntry,
      on: e.media_item_id == m.id and e.user_id == ^user_id,
      where: i.media_list_id == ^list_id,
      select: %{media_item: m, entry: e, added_at: i.inserted_at}
    )
    |> order_titles_by(sort)
    |> Repo.all()
  end

  defp order_titles_by(query, :added),
    do: order_by(query, [i], desc: i.inserted_at, asc: i.id)

  defp order_titles_by(query, :title), do: TitleOrder.by_display_title(query)

  defp order_titles_by(query, :rating),
    do: order_by(query, [i, _m, e], desc_nulls_last: e.rating, desc: i.inserted_at)

  def list_memberships(%User{id: user_id}, %MediaItem{id: media_item_id}) do
    Repo.all(
      from l in MediaList,
        left_join: i in MediaListItem,
        on: i.media_list_id == l.id and i.media_item_id == ^media_item_id,
        where: l.user_id == ^user_id,
        order_by: [asc: l.inserted_at, asc: l.id],
        select: %{list: l, holds_title?: not is_nil(i.id)}
    )
  end

  def add_title(%MediaList{id: list_id}, %MediaItem{id: media_item_id}) do
    Repo.insert(%MediaListItem{media_list_id: list_id, media_item_id: media_item_id},
      on_conflict: :nothing,
      conflict_target: [:media_list_id, :media_item_id]
    )
  end

  def remove_title(%MediaList{id: list_id}, %MediaItem{id: media_item_id}) do
    from(i in MediaListItem,
      where: i.media_list_id == ^list_id and i.media_item_id == ^media_item_id
    )
    |> Repo.delete_all()

    :ok
  end
end
