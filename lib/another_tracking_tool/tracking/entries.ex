defmodule AnotherTrackingTool.Tracking.Entries do
  import Ecto.Query

  alias AnotherTrackingTool.Accounts.User
  alias AnotherTrackingTool.Catalog.{MediaItem, TitleOrder}
  alias AnotherTrackingTool.Repo
  alias AnotherTrackingTool.Tracking.{Broadcast, WatchEntry}
  alias AnotherTrackingTool.WatchStatuses

  def my_list(%User{id: user_id}, status \\ :all, sort \\ :added) do
    from(e in WatchEntry,
      join: m in assoc(e, :media_item),
      as: :media_item,
      where: e.user_id == ^user_id,
      preload: [media_item: m]
    )
    |> with_status(status)
    |> order_entries_by(sort)
    |> Repo.all()
  end

  defp order_entries_by(query, :added), do: order_by(query, [e], desc: e.updated_at, asc: e.id)
  defp order_entries_by(query, :title), do: TitleOrder.by_display_title(query)

  defp order_entries_by(query, :rating),
    do: order_by(query, [e], desc_nulls_last: e.rating, desc: e.updated_at, asc: e.id)

  defp with_status(query, :all), do: where(query, [e], e.status != :not_interested)
  defp with_status(query, status), do: where(query, [e], e.status == ^status)

  def status_counts(%User{id: user_id}) do
    counts =
      from(e in WatchEntry,
        where: e.user_id == ^user_id,
        group_by: e.status,
        select: {e.status, count(e.id)}
      )
      |> Repo.all()
      |> Map.new()

    WatchStatuses.all()
    |> Map.new(&{&1, Map.get(counts, &1, 0)})
    |> Map.put(:all, counts |> Map.delete(:not_interested) |> Map.values() |> Enum.sum())
  end

  def status_posters(%User{id: user_id}, per_status) do
    ranked =
      from e in WatchEntry,
        join: m in assoc(e, :media_item),
        where: e.user_id == ^user_id,
        windows: [per_status: [partition_by: e.status, order_by: [desc: e.updated_at]]],
        select: %{
          status: e.status,
          poster_path: m.poster_path,
          rank: over(row_number(), :per_status)
        }

    from(r in subquery(ranked), where: r.rank <= ^per_status, order_by: [asc: r.rank])
    |> Repo.all()
    |> Enum.group_by(& &1.status, & &1.poster_path)
  end

  def recent_posters(%User{id: user_id}, limit) do
    from(e in WatchEntry,
      join: m in assoc(e, :media_item),
      where: e.user_id == ^user_id,
      order_by: [desc: e.updated_at, asc: e.id],
      limit: ^limit,
      select: m.poster_path
    )
    |> with_status(:all)
    |> Repo.all()
  end

  def media_items_with_status(status, kind) do
    Repo.all(
      from m in MediaItem,
        join: e in WatchEntry,
        on: e.media_item_id == m.id,
        where: e.status == ^status and m.kind == ^kind,
        distinct: true
    )
  end

  def get_entry(%User{id: user_id}, %MediaItem{id: media_item_id}),
    do: Repo.get_by(WatchEntry, user_id: user_id, media_item_id: media_item_id)

  def upsert_entry(%User{} = user, %MediaItem{} = media_item, attrs) do
    entry =
      get_entry(user, media_item) ||
        %WatchEntry{user_id: user.id, media_item_id: media_item.id}

    with {:ok, entry} <- entry |> WatchEntry.changeset(attrs) |> Repo.insert_or_update() do
      Broadcast.media(media_item.id, {:entry_upserted, entry})
      Broadcast.activity(user.id, entry)
      {:ok, entry}
    end
  end

  def set_status(user, media_item, status),
    do: upsert_entry(user, media_item, %{status: status})

  def mark_watched(user, media_item, attrs \\ %{}),
    do: upsert_entry(user, media_item, Map.merge(%{status: :completed}, attrs))

  def rate(user, media_item, rating) do
    base = if get_entry(user, media_item), do: %{}, else: %{status: :completed}
    upsert_entry(user, media_item, Map.put(base, :rating, rating))
  end

  def delete_entry(%User{} = user, %MediaItem{} = media_item) do
    case get_entry(user, media_item) do
      nil ->
        {:ok, nil}

      entry ->
        {:ok, entry} = Repo.delete(entry)
        Broadcast.media(media_item.id, {:entry_deleted, entry})
        {:ok, entry}
    end
  end

  def for_media_item(%MediaItem{id: id}) do
    Repo.all(
      from e in WatchEntry,
        where: e.media_item_id == ^id,
        order_by: [desc: e.updated_at],
        preload: [:user]
    )
  end

  def circle_rating(%MediaItem{id: id}) do
    avg =
      Repo.one(
        from e in WatchEntry,
          where: e.media_item_id == ^id and not is_nil(e.rating),
          select: avg(e.rating)
      )

    if avg, do: avg |> Decimal.to_float() |> Float.round(1)
  end
end
