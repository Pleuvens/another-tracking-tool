defmodule AnotherTrackingTool.Tracking.Seeds do
  import Ecto.Query

  alias AnotherTrackingTool.Accounts.User
  alias AnotherTrackingTool.Repo
  alias AnotherTrackingTool.Tracking.{RatingWeight, WatchEntry}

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
    |> Enum.map(&%{media_item: &1.media_item, weight: RatingWeight.for_rating(&1.rating)})
    |> Enum.sort_by(& &1.weight, :desc)
    |> Enum.take(@max_seeds)
  end
end
