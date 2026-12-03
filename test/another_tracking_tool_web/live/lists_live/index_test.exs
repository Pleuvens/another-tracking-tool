defmodule AnotherTrackingToolWeb.ListsLive.IndexTest do
  use AnotherTrackingToolWeb.ConnCase, async: true

  import Phoenix.LiveViewTest
  import AnotherTrackingTool.CatalogFixtures
  import AnotherTrackingTool.ListsFixtures

  alias AnotherTrackingTool.{AccountsFixtures, Lists, Tracking}

  setup %{conn: conn} do
    user = AccountsFixtures.user_fixture()
    %{conn: log_in_user(conn, user), user: user}
  end

  test "shows a card per status with its count", %{conn: conn, user: user} do
    {:ok, _} = Tracking.set_status(user, media_item_fixture(), :planned)

    {:ok, lv, _html} = live(conn, ~p"/lists")

    assert lv |> element("#status-card-planned") |> render() =~ "1 title"
    assert lv |> element("#status-card-watching") |> render() =~ "0 titles"
    assert has_element?(lv, ~s(#status-card-planned[href="/lists/status/planned"]))
    assert lv |> element("#status-card-all") |> render() =~ "Everything"
    assert has_element?(lv, ~s(#status-card-all[href="/lists/status/all"]))
  end

  test "shows only my lists, with count and visibility", %{conn: conn, user: user} do
    mine = media_list_fixture(user, %{name: "Rainy Sunday", visibility: :circle})
    {:ok, _} = Lists.add_title(mine, media_item_fixture())
    media_list_fixture(AccountsFixtures.user_fixture(), %{name: "Theirs"})

    {:ok, lv, html} = live(conn, ~p"/lists")

    card = lv |> element("#list-card-#{mine.id}") |> render()
    assert card =~ "Rainy Sunday"
    assert card =~ "1 title"
    assert card =~ "Circle"
    refute html =~ "Theirs"
  end

  test "creating a list opens it with search ready", %{conn: conn, user: user} do
    {:ok, lv, _html} = live(conn, ~p"/lists")

    lv |> element("#new-list-card") |> render_click()
    assert_patch(lv, ~p"/lists/new")

    {:error, {:live_redirect, %{to: to}}} =
      lv
      |> form("#new-list-form", media_list: %{name: "Best of 2026", visibility: "private"})
      |> render_submit()

    [%{list: list}] = Lists.list_lists(user)
    assert to == ~p"/lists/#{list}?adding=true"
  end

  test "a list needs a name", %{conn: conn} do
    {:ok, lv, _html} = live(conn, ~p"/lists/new")

    html = lv |> form("#new-list-form", media_list: %{name: ""}) |> render_submit()

    assert html =~ "can&#39;t be blank"
  end

  test "the old watchlist address leads here", %{conn: conn} do
    assert redirected_to(get(conn, ~p"/watchlist")) == ~p"/lists"
  end
end
