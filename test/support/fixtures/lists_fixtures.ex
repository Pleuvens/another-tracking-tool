defmodule AnotherTrackingTool.ListsFixtures do
  alias AnotherTrackingTool.Lists

  def media_list_fixture(user, attrs \\ %{}) do
    {:ok, list} = Lists.create_list(user, Enum.into(attrs, %{name: "Best of 2026"}))
    list
  end
end
