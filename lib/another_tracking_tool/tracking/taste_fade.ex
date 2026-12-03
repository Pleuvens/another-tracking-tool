defmodule AnotherTrackingTool.Tracking.TasteFade do
  alias AnotherTrackingTool.HalfLife

  @half_life_days 365

  def factor(%Date{} = watched_on),
    do: HalfLife.factor(Date.diff(Date.utc_today(), watched_on), @half_life_days)
end
