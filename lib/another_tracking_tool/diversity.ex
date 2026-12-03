defmodule AnotherTrackingTool.Diversity do
  def pick(items, limit, score_of, key_of, penalty) do
    pick(items, limit, score_of, key_of, penalty, [])
  end

  defp pick(_items, 0, _score_of, _key_of, _penalty, picked), do: Enum.reverse(picked)
  defp pick([], _limit, _score_of, _key_of, _penalty, picked), do: Enum.reverse(picked)

  defp pick(items, limit, score_of, key_of, penalty, picked) do
    picked_keys = picked |> Enum.map(key_of) |> Enum.frequencies()
    best = Enum.max_by(items, &adjusted(&1, score_of, key_of, penalty, picked_keys))

    pick(List.delete(items, best), limit - 1, score_of, key_of, penalty, [best | picked])
  end

  defp adjusted(item, score_of, key_of, penalty, picked_keys) do
    repeats = repeats(key_of.(item), picked_keys)
    score = score_of.(item)
    score - abs(score) * (1 - :math.pow(penalty, repeats))
  end

  defp repeats(nil, _picked_keys), do: 0
  defp repeats(key, picked_keys), do: Map.get(picked_keys, key, 0)
end
