defmodule AnotherTrackingTool.Tracking.RatingWeightTest do
  use ExUnit.Case, async: true

  alias AnotherTrackingTool.Tracking.RatingWeight

  test "loved titles count double, disliked ones not at all" do
    assert RatingWeight.for_rating(5) == 2.0
    assert RatingWeight.for_rating(4) == 1.5
    assert RatingWeight.for_rating(3) == 1.0
    assert RatingWeight.for_rating(2) == 0.5
    assert RatingWeight.for_rating(1) == 0.0
    assert RatingWeight.for_rating(0) == 0.0
  end

  test "an unrated title counts once" do
    assert RatingWeight.for_rating(nil) == 1.0
  end
end
