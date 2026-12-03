defmodule AnotherTrackingTool.HalfLife do
  def factor(age_days, half_life_days) when age_days <= 0 and half_life_days > 0, do: 1.0

  def factor(age_days, half_life_days) when half_life_days > 0,
    do: :math.pow(0.5, age_days / half_life_days)
end
