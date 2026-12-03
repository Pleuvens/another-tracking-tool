defmodule AnotherTrackingTool.Tracking.RecommendationHits do
  alias AnotherTrackingTool.Catalog

  @points_per_seed 10
  @list_size 20

  def from_seeds([]), do: %{}

  def from_seeds(seeds) do
    weight_by_seed = Map.new(seeds, &{&1.media_item.id, &1})

    seeds
    |> Enum.map(& &1.media_item.id)
    |> Catalog.recommended_by()
    |> Enum.map(&hit(&1, Map.fetch!(weight_by_seed, &1.source_id)))
    |> Enum.group_by(& &1.media_item.id)
  end

  def points(hits), do: Enum.reduce(hits, 0, &(&2 + &1.points))

  def strongest_seed(hits), do: Enum.max_by(hits, & &1.points).seed

  defp hit(recommendation, seed) do
    %{
      media_item: recommendation.recommended,
      seed: seed.media_item,
      points: seed.weight * rank_factor(recommendation.rank) * @points_per_seed
    }
  end

  defp rank_factor(rank), do: (@list_size + 1 - rank) / @list_size
end
