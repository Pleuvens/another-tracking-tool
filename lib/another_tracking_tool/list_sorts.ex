defmodule AnotherTrackingTool.ListSorts do
  @all [:added, :title, :rating]
  @by_string Map.new(@all, &{Atom.to_string(&1), &1})

  def all, do: @all

  def default, do: :added

  def from_string(string), do: Map.get(@by_string, string, default())
end
