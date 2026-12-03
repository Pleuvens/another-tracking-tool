defmodule AnotherTrackingToolWeb.ListsLive.ShowTest do
  use AnotherTrackingToolWeb.ConnCase, async: true

  import Phoenix.LiveViewTest
  import AnotherTrackingTool.CatalogFixtures
  import AnotherTrackingTool.ListsFixtures

  alias AnotherTrackingTool.{AccountsFixtures, Lists, TmdbStub}

  setup %{conn: conn} do
    user = AccountsFixtures.user_fixture()
    %{conn: log_in_user(conn, user), user: user, list: media_list_fixture(user)}
  end

  defp tracked_titles(list), do: Enum.map(Lists.list_titles(list, :added), & &1.media_item.id)

  test "someone else's list is not found", %{conn: conn} do
    theirs = media_list_fixture(AccountsFixtures.user_fixture())

    assert {:error, {:live_redirect, %{to: "/lists"}}} = live(conn, ~p"/lists/#{theirs}")
  end

  test "an empty list says how to fill it", %{conn: conn, list: list} do
    {:ok, lv, _html} = live(conn, ~p"/lists/#{list}")

    assert has_element?(lv, "#empty-list")
    refute has_element?(lv, "#sort-chips")
  end

  test "search adds a title, and the tile removes it", %{conn: conn, list: list} do
    TmdbStub.stub([
      {"/3/search/multi",
       %{"results" => [%{"media_type" => "movie", "id" => 603, "title" => "Matrix"}]}}
    ])

    {:ok, lv, _html} = live(conn, ~p"/lists/#{list}?adding=true")
    lv |> form("#list-search-form", %{"q" => "matrix"}) |> render_change()
    lv |> element("#search-results button", "Add") |> render_click()

    assert [media_item_id] = tracked_titles(list)
    assert lv |> element("#search-results") |> render() =~ "Added"

    lv |> element(~s(button[phx-value-id="#{media_item_id}"][aria-label])) |> render_click()

    assert tracked_titles(list) == []
  end

  test "opening and closing search follows the URL", %{conn: conn, list: list} do
    {:ok, lv, _html} = live(conn, ~p"/lists/#{list}")

    lv |> element("#toggle-adding") |> render_click()
    assert_patch(lv, ~p"/lists/#{list}?adding=true")
    assert has_element?(lv, "#add-titles")

    lv |> element("#toggle-adding") |> render_click()
    assert_patch(lv, ~p"/lists/#{list}")
    refute has_element?(lv, "#add-titles")
  end

  test "sorts by title", %{conn: conn, list: list} do
    for title <- ["Alpha", "Beta"],
        do: {:ok, _} = Lists.add_title(list, media_item_fixture(%{title_fr: title}))

    {:ok, lv, html} = live(conn, ~p"/lists/#{list}")
    assert html =~ ~r/Beta.*Alpha/s

    html = lv |> element("#sort-chips button", "Title") |> render_click()
    assert html =~ ~r/Alpha.*Beta/s
    refute html =~ ~r/Beta.*Alpha/s
  end

  test "switches between private and circle", %{conn: conn, user: user, list: list} do
    {:ok, lv, _html} = live(conn, ~p"/lists/#{list}")

    assert lv |> element("#toggle-visibility") |> render_click() =~ "Circle"
    assert {:ok, %{visibility: :circle}} = Lists.fetch_list(user, list.id)
  end

  test "edits the name and description", %{conn: conn, list: list} do
    {:ok, lv, _html} = live(conn, ~p"/lists/#{list}/edit")

    lv
    |> form("#edit-list-form", media_list: %{name: "Renamed", description: "Quiet ones"})
    |> render_submit()

    assert_patch(lv, ~p"/lists/#{list}")
    html = render(lv)
    assert html =~ "Renamed"
    assert html =~ "Quiet ones"
  end

  test "deletes after a confirm", %{conn: conn, user: user, list: list} do
    {:ok, lv, _html} = live(conn, ~p"/lists/#{list}")

    lv |> element("#ask-delete") |> render_click()
    assert has_element?(lv, "#delete-confirm")

    {:error, {:live_redirect, %{to: "/lists"}}} =
      lv |> element("#confirm-delete") |> render_click()

    assert Lists.list_lists(user) == []
  end
end
