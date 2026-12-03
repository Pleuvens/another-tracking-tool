defmodule AnotherTrackingTool.ListVisibilities do
  @all [:private, :circle]

  def all, do: @all

  def default, do: :private
end
