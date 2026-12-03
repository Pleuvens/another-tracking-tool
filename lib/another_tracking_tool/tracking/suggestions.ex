defmodule AnotherTrackingTool.Tracking.Suggestions do
  import Ecto.Query

  alias AnotherTrackingTool.Accounts.User
  alias AnotherTrackingTool.Diversity
  alias AnotherTrackingTool.Catalog.MediaItem
  alias AnotherTrackingTool.Repo

  alias AnotherTrackingTool.Tracking.{
    RatingWeight,
    RecommendationHits,
    Seeds,
    TasteFade,
    WatchEntry,
    Watched
  }

  @pool 200
  @top_genre_points 8
  @frequent_genre_rank 4
  @circle_rating 4
  @repeat_genre_penalty 0.7

  def suggestions(%User{} = user, limit \\ 10) do
    ranks = genre_ranks(user)
    hits = RecommendationHits.from_seeds(Seeds.loved(user) ++ Seeds.disliked(user))
    candidates = candidate_pool(user, hits)
    fans = circle_fans(user, Enum.map(candidates, & &1.id))

    candidates
    |> Enum.map(&weigh(&1, ranks, Map.get(fans, &1.id, []), Map.get(hits, &1.id, [])))
    |> Enum.sort_by(&{-&1.score, MediaItem.display_title(&1.media_item)})
    |> Diversity.pick(limit, & &1.score, & &1.main_genre_id, @repeat_genre_penalty)
    |> Enum.map(&Map.take(&1, [:media_item, :reason]))
  end

  defp weigh(media_item, ranks, fans, hits) do
    matched = matched_genres(media_item, ranks)
    taste_points = genre_points(matched, ranks) + fan_points(fans)
    hit_points = RecommendationHits.points(hits)

    %{
      media_item: media_item,
      main_genre_id: main_genre_id(matched),
      score: hit_points + taste_points,
      reason: reason(matched, ranks, fans, hits, hit_points > 0 and hit_points >= taste_points)
    }
  end

  defp main_genre_id([genre | _]), do: genre.id
  defp main_genre_id([]), do: nil

  defp matched_genres(media_item, ranks) do
    media_item.tmdb_genres
    |> Enum.filter(&Map.has_key?(ranks, &1.id))
    |> Enum.sort_by(&Map.fetch!(ranks, &1.id))
  end

  defp genre_points(matched, ranks) do
    Enum.reduce(matched, 0, fn genre, points ->
      points + max(0, @top_genre_points - Map.fetch!(ranks, genre.id))
    end)
  end

  defp fan_points(fans), do: Enum.reduce(fans, 0, &(&2 + &1.rating))

  defp reason(_matched, _ranks, _fans, [_ | _] = hits, true),
    do: {:because_you_loved, RecommendationHits.strongest_seed(hits)}

  defp reason(matched, ranks, fans, _hits, _hits_lead), do: reason(matched, ranks, fans)

  defp reason([genre | _], ranks, fans) do
    case Map.fetch!(ranks, genre.id) do
      0 -> {:top_genre, genre}
      rank when rank < @frequent_genre_rank -> {:frequent_genre, genre}
      _rank -> fan_reason(fans)
    end
  end

  defp reason([], _ranks, fans), do: fan_reason(fans)

  defp fan_reason([fan | _]), do: {:circle, fan.user, fan.rating}
  defp fan_reason([]), do: :new

  defp genre_ranks(%User{} = user) do
    user
    |> genre_minutes()
    |> Enum.filter(fn {_genre_id, minutes} -> minutes > 0 end)
    |> Enum.sort_by(fn {_genre_id, minutes} -> -minutes end)
    |> Enum.with_index()
    |> Map.new(fn {{genre_id, _minutes}, rank} -> {genre_id, rank} end)
  end

  defp genre_minutes(%User{id: user_id}) do
    (Repo.all(film_minutes_query(user_id)) ++ Repo.all(episode_minutes_query(user_id)))
    |> Enum.reduce(%{}, fn {genre_id, rating, month, minutes}, totals ->
      points = weighted(minutes, rating, month)
      Map.update(totals, genre_id, points, &(&1 + points))
    end)
  end

  defp film_minutes_query(user_id) do
    user_id
    |> Watched.films()
    |> join(:inner, [media_item: m], g in assoc(m, :tmdb_genres), as: :genre)
    |> group_by([entry: e, genre: g], [
      g.id,
      e.rating,
      fragment("date_trunc('month', coalesce(?, (?)::date))::date", e.watched_on, e.updated_at)
    ])
    |> select([entry: e, media_item: m, genre: g], {
      g.id,
      e.rating,
      fragment("date_trunc('month', coalesce(?, (?)::date))::date", e.watched_on, e.updated_at),
      sum(m.runtime)
    })
  end

  defp episode_minutes_query(user_id) do
    user_id
    |> Watched.episodes()
    |> join(:inner, [watch: w], m in assoc(w, :media_item), as: :media_item)
    |> join(:left, [media_item: m], e in WatchEntry,
      as: :entry,
      on: e.media_item_id == m.id and e.user_id == ^user_id
    )
    |> join(:inner, [media_item: m], g in assoc(m, :tmdb_genres), as: :genre)
    |> group_by([watch: w, entry: e, genre: g], [
      g.id,
      e.rating,
      fragment("date_trunc('month', coalesce(?, (?)::date))::date", w.watched_on, w.inserted_at)
    ])
    |> select([watch: w, entry: e, episode: ep, genre: g], {
      g.id,
      e.rating,
      fragment("date_trunc('month', coalesce(?, (?)::date))::date", w.watched_on, w.inserted_at),
      sum(ep.runtime)
    })
  end

  defp weighted(nil, _rating, _month), do: 0

  defp weighted(minutes, rating, month),
    do: minutes * RatingWeight.for_rating(rating) * TasteFade.factor(month)

  defp candidate_pool(%User{id: user_id}, hits) do
    tracked = tracked_ids(user_id)

    recommended =
      hits
      |> Map.values()
      |> Enum.filter(&(RecommendationHits.points(&1) > 0))
      |> Enum.map(&hd(&1).media_item)
      |> Enum.reject(&MapSet.member?(tracked, &1.id))

    Enum.uniq_by(recommended ++ popular_untracked(user_id), & &1.id)
  end

  defp tracked_ids(user_id) do
    from(e in WatchEntry, where: e.user_id == ^user_id, select: e.media_item_id)
    |> Repo.all()
    |> MapSet.new()
  end

  defp popular_untracked(user_id) do
    from(m in MediaItem,
      left_join: e in WatchEntry,
      on: e.media_item_id == m.id and e.user_id == ^user_id,
      where: is_nil(e.id),
      order_by: [desc_nulls_last: m.tmdb_popularity, asc: m.id],
      limit: @pool,
      preload: [:tmdb_genres]
    )
    |> Repo.all()
  end

  defp circle_fans(_user, []), do: %{}

  defp circle_fans(%User{id: user_id}, media_item_ids) do
    from(e in WatchEntry,
      where:
        e.media_item_id in ^media_item_ids and e.user_id != ^user_id and
          e.rating >= @circle_rating,
      order_by: [desc: e.rating],
      preload: [:user]
    )
    |> Repo.all()
    |> Enum.group_by(& &1.media_item_id)
  end
end
