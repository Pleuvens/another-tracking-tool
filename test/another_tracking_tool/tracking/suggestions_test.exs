defmodule AnotherTrackingTool.Tracking.SuggestionsTest do
  use AnotherTrackingTool.DataCase, async: true

  import Ecto.Query
  import AnotherTrackingTool.AccountsFixtures
  import AnotherTrackingTool.CatalogFixtures

  alias AnotherTrackingTool.Catalog.TitleRecommendation
  alias AnotherTrackingTool.Tracking

  setup do
    %{user: user_fixture()}
  end

  defp film(title, genres, attrs \\ %{}) do
    %{kind: :movie, title_fr: title}
    |> Map.merge(attrs)
    |> media_item_fixture()
    |> with_genres(genres)
  end

  test "ranks a title in your most-watched genre first", %{user: user} do
    drama = genre_fixture(%{name_fr: "Drame"})
    horror = genre_fixture(%{name_fr: "Horreur"})

    watched = film("Seen", [drama], %{runtime: 300})
    {:ok, _} = Tracking.mark_watched(user, watched, %{watched_on: Date.utc_today()})

    _in_horror = film("Horror pick", [horror])
    _in_drama = film("Drama pick", [drama])

    assert [first | _] = Tracking.suggestions(user)
    assert first.media_item.title_fr == "Drama pick"
    assert {:top_genre, genre} = first.reason
    assert genre.name_fr == "Drame"
  end

  test "a genre you rate low falls behind one you love", %{user: user} do
    drama = genre_fixture(%{name_fr: "Drame"})
    comedy = genre_fixture(%{name_fr: "Comédie"})

    disliked = film("Long drama", [drama], %{runtime: 300})
    loved = film("Short comedy", [comedy], %{runtime: 100})
    {:ok, _} = Tracking.upsert_entry(user, disliked, %{status: :completed, rating: 1})
    {:ok, _} = Tracking.upsert_entry(user, loved, %{status: :completed, rating: 5})

    film("Drama pick", [drama])
    film("Comedy pick", [comedy])

    assert [first | _] = Tracking.suggestions(user)
    assert first.media_item.title_fr == "Comedy pick"
  end

  test "a genre you only disliked earns no genre reason", %{user: user} do
    drama = genre_fixture(%{name_fr: "Drame"})
    disliked = film("Bad drama", [drama], %{runtime: 300})
    {:ok, _} = Tracking.upsert_entry(user, disliked, %{status: :completed, rating: 1})

    film("Drama pick", [drama])

    assert [%{reason: :new}] = Tracking.suggestions(user)
  end

  test "an old binge fades behind what you watch now", %{user: user} do
    drama = genre_fixture(%{name_fr: "Drame"})
    comedy = genre_fixture(%{name_fr: "Comédie"})

    old = film("Old drama", [drama], %{runtime: 600})

    {:ok, _} =
      Tracking.mark_watched(user, old, %{watched_on: Date.add(Date.utc_today(), -365 * 3)})

    recent = film("Recent comedy", [comedy], %{runtime: 200})
    {:ok, _} = Tracking.mark_watched(user, recent, %{watched_on: Date.utc_today()})

    film("Drama pick", [drama])
    film("Comedy pick", [comedy])

    assert [first | _] = Tracking.suggestions(user)
    assert first.media_item.title_fr == "Comedy pick"
  end

  test "spreads the deck across genres when scores are close", %{user: user} do
    drama = genre_fixture(%{name_fr: "Drame"})
    comedy = genre_fixture(%{name_fr: "Comédie"})

    {:ok, _} = Tracking.mark_watched(user, film("Big drama", [drama], %{runtime: 600}))
    {:ok, _} = Tracking.mark_watched(user, film("Comedy", [comedy], %{runtime: 300}))

    film("Drama A", [drama])
    film("Drama B", [drama])
    film("Comedy pick", [comedy])

    titles = user |> Tracking.suggestions(2) |> Enum.map(& &1.media_item.title_fr)

    assert titles == ["Drama A", "Comedy pick"]
  end

  test "a series rating weighs its episodes", %{user: user} do
    drama = genre_fixture(%{name_fr: "Drame"})
    comedy = genre_fixture(%{name_fr: "Comédie"})

    show = media_item_fixture(%{kind: :tv, title_fr: "Disliked show"}) |> with_genres([drama])
    season = season_fixture(show)
    :ok = Tracking.mark_episode(user, episode_fixture(show, season, %{runtime: 600}))
    {:ok, _} = Tracking.rate(user, show, 1)

    comedy_film = film("Small comedy", [comedy], %{runtime: 60})
    {:ok, _} = Tracking.mark_watched(user, comedy_film)

    film("Drama pick", [drama])
    film("Comedy pick", [comedy])

    assert [first | _] = Tracking.suggestions(user)
    assert first.media_item.title_fr == "Comedy pick"
  end

  describe "because you loved" do
    defp recommend(source, recommended, rank) do
      Repo.insert!(%TitleRecommendation{
        source_id: source.id,
        recommended_id: recommended.id,
        rank: rank
      })
    end

    test "a pick from a loved title leads, and says so", %{user: user} do
      drama = genre_fixture(%{name_fr: "Drame"})
      loved = film("Loved", [drama], %{runtime: 300})
      {:ok, _} = Tracking.upsert_entry(user, loved, %{status: :completed, rating: 5})

      _drama_pick = film("Drama pick", [drama])
      recommended = film("Recommended", [genre_fixture()])
      recommend(loved, recommended, 1)

      assert [%{media_item: first, reason: {:because_you_loved, seed}} | _] =
               Tracking.suggestions(user)

      assert first.id == recommended.id
      assert seed.id == loved.id
    end

    test "a pick several loved titles share beats a pick from one", %{user: user} do
      first_seed = film("First", [])
      second_seed = film("Second", [])

      for seed <- [first_seed, second_seed],
          do: {:ok, _} = Tracking.upsert_entry(user, seed, %{status: :completed, rating: 4})

      shared = film("Shared", [])
      single = film("Single", [])
      recommend(first_seed, shared, 5)
      recommend(second_seed, shared, 5)
      recommend(first_seed, single, 1)

      titles = user |> Tracking.suggestions() |> Enum.map(& &1.media_item.title_fr)

      assert Enum.take(titles, 2) == ["Shared", "Single"]
    end

    test "a pick from a title you disliked is pushed down", %{user: user} do
      disliked = film("Disliked", [])
      {:ok, _} = Tracking.set_status(user, disliked, :not_interested)

      pushed = film("Aaa pushed down", [])
      _plain = film("Plain", [])
      recommend(disliked, pushed, 1)

      titles = user |> Tracking.suggestions() |> Enum.map(& &1.media_item.title_fr)

      assert titles == ["Plain", "Aaa pushed down"]
    end

    test "a disliked title's picks never join the pool on their own", %{user: user} do
      disliked = film("Disliked", [])
      {:ok, _} = Tracking.set_status(user, disliked, :dropped)
      recommended = film("Only recommended", [])
      recommend(disliked, recommended, 1)

      AnotherTrackingTool.Repo.update_all(
        from(m in AnotherTrackingTool.Catalog.MediaItem, where: m.id == ^recommended.id),
        set: [tmdb_popularity: nil]
      )

      for n <- 1..200, do: film("Popular #{n}", [], %{tmdb_popularity: 1000.0 + n})

      refute Enum.any?(Tracking.suggestions(user, 300), &(&1.media_item.id == recommended.id))
    end

    test "a pick you already track stays out", %{user: user} do
      loved = film("Loved", [])
      {:ok, _} = Tracking.upsert_entry(user, loved, %{status: :completed, rating: 5})
      seen = film("Seen", [])
      {:ok, _} = Tracking.set_status(user, seen, :planned)
      recommend(loved, seen, 1)

      refute Enum.any?(Tracking.suggestions(user), &(&1.media_item.id == seen.id))
    end
  end

  test "leaves out anything you already track", %{user: user} do
    drama = genre_fixture()
    tracked = film("Tracked", [drama])
    _free = film("Free", [drama])

    {:ok, _} = Tracking.set_status(user, tracked, :not_interested)

    titles = user |> Tracking.suggestions() |> Enum.map(& &1.media_item.title_fr)

    assert titles == ["Free"]
  end

  test "calls a lesser genre frequent rather than top", %{user: user} do
    top = genre_fixture(%{name_fr: "Drame"})
    second = genre_fixture(%{name_fr: "Comédie"})

    big = film("Big", [top], %{runtime: 600})
    small = film("Small", [second], %{runtime: 60})
    {:ok, _} = Tracking.mark_watched(user, big, %{watched_on: Date.utc_today()})
    {:ok, _} = Tracking.mark_watched(user, small, %{watched_on: Date.utc_today()})

    film("Comedy pick", [second])

    assert [%{reason: {:frequent_genre, genre}}] =
             user
             |> Tracking.suggestions()
             |> Enum.filter(&(&1.media_item.title_fr == "Comedy pick"))

    assert genre.name_fr == "Comédie"
  end

  test "falls back to a fan in your circle", %{user: user} do
    unknown = genre_fixture()
    pick = film("Loved by Marie", [unknown])

    marie = user_fixture()
    {:ok, _} = Tracking.upsert_entry(marie, pick, %{status: :completed, rating: 5})

    assert [%{reason: {:circle, fan, 5}}] = Tracking.suggestions(user)
    assert fan.id == marie.id
  end

  test "says new ground when nothing else applies", %{user: user} do
    film("Nobody has seen this", [genre_fixture()])

    assert [%{reason: :new}] = Tracking.suggestions(user)
  end

  test "a circle rating lifts a title above an unloved one", %{user: user} do
    genre = genre_fixture()
    _plain = film("Plain", [genre])
    loved = film("Loved", [genre])

    {:ok, _} = Tracking.upsert_entry(user_fixture(), loved, %{status: :completed, rating: 5})

    assert [first | _] = Tracking.suggestions(user)
    assert first.media_item.title_fr == "Loved"
  end

  test "honours the limit", %{user: user} do
    genre = genre_fixture()
    for n <- 1..3, do: film("Film #{n}", [genre])

    assert length(Tracking.suggestions(user, 2)) == 2
  end

  test "a title with no genres is still suggested", %{user: user} do
    media_item_fixture(%{kind: :movie, title_fr: "Genreless"})

    assert [%{media_item: media_item, reason: :new}] = Tracking.suggestions(user)
    assert media_item.title_fr == "Genreless"
  end
end
