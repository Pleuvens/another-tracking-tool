defmodule AnotherTrackingTool.Tracking.Seeds do
  import Ecto.Query

  alias AnotherTrackingTool.Accounts.User
  alias AnotherTrackingTool.Repo
  alias AnotherTrackingTool.Tracking.{RatingWeight, TasteFade, WatchEntry}

  @max_seeds 30
  @loved_rating 4
  @recent_unrated_days 183

  def loved(%User{id: user_id}) do
    recent_cutoff = Date.add(Date.utc_today(), -@recent_unrated_days)

    from(e in WatchEntry,
      where: e.user_id == ^user_id,
      where:
        e.rating >= @loved_rating or
          (e.status == :completed and is_nil(e.rating) and
             fragment("coalesce(?, (?)::date)", e.watched_on, e.updated_at) >= ^recent_cutoff),
      preload: [:media_item]
    )
    |> Repo.all()
    |> Enum.map(&%{media_item: &1.media_item, weight: loved_weight(&1)})
    |> Enum.sort_by(& &1.weight, :desc)
    |> Enum.take(@max_seeds)
  end

  defp loved_weight(entry),
    do: RatingWeight.for_rating(entry.rating) * TasteFade.factor(watched_date(entry))

  defp watched_date(%WatchEntry{watched_on: %Date{} = watched_on}), do: watched_on
  defp watched_date(%WatchEntry{updated_at: updated_at}), do: DateTime.to_date(updated_at)
end
