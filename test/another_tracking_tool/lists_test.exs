defmodule AnotherTrackingTool.ListsTest do
  use AnotherTrackingTool.DataCase, async: true

  import AnotherTrackingTool.AccountsFixtures
  import AnotherTrackingTool.CatalogFixtures
  import AnotherTrackingTool.ListsFixtures
  import AnotherTrackingTool.TrackingFixtures

  alias AnotherTrackingTool.Lists

  setup do
    %{user: user_fixture()}
  end

  defp titles_of(list, sort),
    do: list |> Lists.list_titles(sort) |> Enum.map(& &1.media_item.title_fr)

  describe "create_list/2" do
    test "starts private, with a trimmed name", %{user: user} do
      {:ok, list} = Lists.create_list(user, %{name: "  Rainy Sunday  "})

      assert list.name == "Rainy Sunday"
      assert list.visibility == :private
      assert list.user_id == user.id
    end

    test "needs a name", %{user: user} do
      assert {:error, changeset} = Lists.create_list(user, %{name: "   "})
      assert "can't be blank" in errors_on(changeset).name
    end
  end

  describe "fetch_list/2" do
    test "only finds your own lists", %{user: user} do
      mine = media_list_fixture(user)
      theirs = media_list_fixture(user_fixture())

      assert {:ok, %{id: id}} = Lists.fetch_list(user, mine.id)
      assert id == mine.id
      assert {:error, :not_found} = Lists.fetch_list(user, theirs.id)
      assert {:error, :not_found} = Lists.fetch_list(user, "not-a-uuid")
    end
  end

  describe "list_lists/1" do
    test "gives each list its count and up to four newest posters", %{user: user} do
      list = media_list_fixture(user)
      _empty = media_list_fixture(user, %{name: "Empty"})

      for n <- 1..5 do
        {:ok, _} = Lists.add_title(list, media_item_fixture(%{poster_path: "/p#{n}.jpg"}))
      end

      by_name = Map.new(Lists.list_lists(user), &{&1.list.name, &1})
      full = by_name["Best of 2026"]
      empty = by_name["Empty"]

      assert full.item_count == 5
      assert full.cover_posters == ["/p5.jpg", "/p4.jpg", "/p3.jpg", "/p2.jpg"]
      assert empty.item_count == 0
      assert empty.cover_posters == []
    end

    test "leaves other people's lists out", %{user: user} do
      media_list_fixture(user_fixture())

      assert Lists.list_lists(user) == []
    end
  end

  describe "titles" do
    test "adding twice keeps one copy, removing takes it out", %{user: user} do
      list = media_list_fixture(user)
      movie = media_item_fixture()

      {:ok, _} = Lists.add_title(list, movie)
      {:ok, _} = Lists.add_title(list, movie)
      assert length(Lists.list_titles(list, :added)) == 1

      :ok = Lists.remove_title(list, movie)
      assert Lists.list_titles(list, :added) == []
    end

    test "carries your watch entry, or nil for an untracked title", %{user: user} do
      list = media_list_fixture(user)
      tracked = media_item_fixture(%{title_fr: "Tracked"})
      untracked = media_item_fixture(%{title_fr: "Untracked"})
      watch_entry_fixture(user, tracked, %{rating: 4})
      {:ok, _} = Lists.add_title(list, tracked)
      {:ok, _} = Lists.add_title(list, untracked)

      by_title = Map.new(Lists.list_titles(list, :added), &{&1.media_item.title_fr, &1.entry})

      assert by_title["Tracked"].rating == 4
      assert by_title["Untracked"] == nil
    end

    test "sorts by recently added, title, or your rating", %{user: user} do
      list = media_list_fixture(user)
      beta = media_item_fixture(%{title_fr: "beta"})
      alpha = media_item_fixture(%{title_fr: "Alpha"})
      gamma = media_item_fixture(%{title_fr: "Gamma"})
      watch_entry_fixture(user, beta, %{rating: 5})
      watch_entry_fixture(user, gamma, %{rating: 2})

      for title <- [beta, alpha, gamma], do: {:ok, _} = Lists.add_title(list, title)

      assert titles_of(list, :added) == ["Gamma", "Alpha", "beta"]
      assert titles_of(list, :title) == ["Alpha", "beta", "Gamma"]
      assert titles_of(list, :rating) == ["beta", "Gamma", "Alpha"]
    end

    test "says which of my lists hold a title", %{user: user} do
      holding = media_list_fixture(user, %{name: "Holding"})
      _other = media_list_fixture(user, %{name: "Other"})
      media_list_fixture(user_fixture())
      movie = media_item_fixture()
      {:ok, _} = Lists.add_title(holding, movie)

      memberships = Map.new(Lists.list_memberships(user, movie), &{&1.list.name, &1.holds_title?})

      assert memberships == %{"Holding" => true, "Other" => false}
    end

    test "deleting a list keeps your tracking", %{user: user} do
      list = media_list_fixture(user)
      movie = media_item_fixture()
      watch_entry_fixture(user, movie)
      {:ok, _} = Lists.add_title(list, movie)

      {:ok, _} = Lists.delete_list(list)

      assert AnotherTrackingTool.Tracking.get_entry(user, movie)
      assert Lists.list_lists(user) == []
    end
  end
end
