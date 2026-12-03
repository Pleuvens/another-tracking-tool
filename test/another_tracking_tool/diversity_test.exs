defmodule AnotherTrackingTool.DiversityTest do
  use ExUnit.Case, async: true

  alias AnotherTrackingTool.Diversity

  defp pick(items, limit),
    do: items |> Diversity.pick(limit, & &1.score, & &1.key, 0.7) |> Enum.map(& &1.name)

  test "a repeat of a picked key loses ground to a close runner-up" do
    items = [
      %{name: "drama 1", key: :drama, score: 10},
      %{name: "drama 2", key: :drama, score: 9},
      %{name: "comedy", key: :comedy, score: 8}
    ]

    assert pick(items, 2) == ["drama 1", "comedy"]
  end

  test "a much stronger repeat still wins" do
    items = [
      %{name: "drama 1", key: :drama, score: 10},
      %{name: "drama 2", key: :drama, score: 9},
      %{name: "comedy", key: :comedy, score: 2}
    ]

    assert pick(items, 2) == ["drama 1", "drama 2"]
  end

  test "items without a key are never penalised, and ties keep the input order" do
    items = [%{name: "a", key: nil, score: 1}, %{name: "b", key: nil, score: 1}]

    assert pick(items, 5) == ["a", "b"]
  end

  test "a negative score is pushed further down by a repeat" do
    items = [
      %{name: "drama", key: :drama, score: 1},
      %{name: "sad drama", key: :drama, score: -1},
      %{name: "other", key: :other, score: -1.2}
    ]

    assert pick(items, 3) == ["drama", "other", "sad drama"]
  end
end
