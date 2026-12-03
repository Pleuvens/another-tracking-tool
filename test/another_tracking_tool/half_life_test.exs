defmodule AnotherTrackingTool.HalfLifeTest do
  use ExUnit.Case, async: true

  alias AnotherTrackingTool.HalfLife

  test "halves once per half-life" do
    assert HalfLife.factor(365, 365) == 0.5
    assert HalfLife.factor(730, 365) == 0.25
  end

  test "today and the future count in full" do
    assert HalfLife.factor(0, 365) == 1.0
    assert HalfLife.factor(-3, 365) == 1.0
  end
end
