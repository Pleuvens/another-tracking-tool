defmodule AnotherTrackingTool.Tracking.RatingWeight do
  @by_rating %{5 => 2.0, 4 => 1.5, 3 => 1.0, 2 => 0.5, 1 => 0.0, 0 => 0.0}
  @unrated 1.0

  def for_rating(nil), do: @unrated
  def for_rating(rating), do: Map.fetch!(@by_rating, rating)
end
