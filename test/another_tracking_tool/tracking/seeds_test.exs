defmodule AnotherTrackingTool.Tracking.SeedsTest do
  use AnotherTrackingTool.DataCase, async: true
  use Oban.Testing, repo: AnotherTrackingTool.Repo

  import AnotherTrackingTool.AccountsFixtures
  import AnotherTrackingTool.CatalogFixtures

  alias AnotherTrackingTool.Catalog
  alias AnotherTrackingTool.Catalog.SyncRecommendationsWorker
  alias AnotherTrackingTool.Tracking

  setup do
    %{user: user_fixture()}
  end

  defp seed_titles(user),
    do: user |> Tracking.loved_seeds() |> Enum.map(& &1.media_item.title_fr) |> Enum.sort()

  test "titles rated 4 or 5 and recent unrated finishes are seeds", %{user: user} do
    {:ok, _} =
      Tracking.upsert_entry(user, media_item_fixture(%{title_fr: "Loved"}), %{
        status: :completed,
        rating: 5
      })

    {:ok, _} =
      Tracking.upsert_entry(user, media_item_fixture(%{title_fr: "Liked"}), %{
        status: :watching,
        rating: 4
      })

    {:ok, _} =
      Tracking.upsert_entry(user, media_item_fixture(%{title_fr: "Meh"}), %{
        status: :completed,
        rating: 3
      })

    {:ok, _} =
      Tracking.mark_watched(user, media_item_fixture(%{title_fr: "Recent"}), %{
        watched_on: Date.utc_today()
      })

    {:ok, _} =
      Tracking.mark_watched(user, media_item_fixture(%{title_fr: "Old"}), %{
        watched_on: ~D[2020-01-01]
      })

    {:ok, _} = Tracking.set_status(user, media_item_fixture(%{title_fr: "Planned"}), :planned)

    assert seed_titles(user) == ["Liked", "Loved", "Recent"]
  end

  test "loved seeds weigh more than unrated ones", %{user: user} do
    {:ok, _} =
      Tracking.upsert_entry(user, media_item_fixture(%{title_fr: "Loved"}), %{
        status: :completed,
        rating: 5
      })

    {:ok, _} =
      Tracking.mark_watched(user, media_item_fixture(%{title_fr: "Recent"}), %{
        watched_on: Date.utc_today()
      })

    assert [%{media_item: %{title_fr: "Loved"}, weight: 2.0}, %{weight: 1.0}] =
             Tracking.loved_seeds(user)
  end

  test "not for me, dropped and 1-2 star titles are negative seeds", %{user: user} do
    {:ok, _} =
      Tracking.set_status(user, media_item_fixture(%{title_fr: "Declined"}), :not_interested)

    {:ok, _} = Tracking.set_status(user, media_item_fixture(%{title_fr: "Dropped"}), :dropped)

    {:ok, _} =
      Tracking.upsert_entry(user, media_item_fixture(%{title_fr: "Bad"}), %{
        status: :completed,
        rating: 2
      })

    {:ok, _} =
      Tracking.upsert_entry(user, media_item_fixture(%{title_fr: "Fine"}), %{
        status: :completed,
        rating: 3
      })

    seeds = Tracking.disliked_seeds(user)

    assert seeds |> Enum.map(& &1.media_item.title_fr) |> Enum.sort() == [
             "Bad",
             "Declined",
             "Dropped"
           ]

    assert Enum.all?(seeds, &(&1.weight < 0))
  end

  test "an older favourite weighs less", %{user: user} do
    old = media_item_fixture(%{title_fr: "Old"})

    {:ok, _} =
      Tracking.upsert_entry(user, old, %{
        status: :completed,
        rating: 5,
        watched_on: Date.add(Date.utc_today(), -365)
      })

    assert [%{weight: weight}] = Tracking.loved_seeds(user)
    assert_in_delta weight, 1.0, 0.01
  end

  test "asks for recommendations only for seeds without a fresh list", %{user: user} do
    missing = media_item_fixture()

    {:ok, fresh} =
      Catalog.update_media_item(media_item_fixture(), %{
        recommendations_synced_at: DateTime.utc_now() |> DateTime.truncate(:second)
      })

    {:ok, _} = Tracking.upsert_entry(user, missing, %{status: :completed, rating: 5})
    {:ok, _} = Tracking.upsert_entry(user, fresh, %{status: :completed, rating: 5})

    Tracking.request_recommendations(user)

    assert [%{args: %{"media_item_id" => id}}] = all_enqueued(worker: SyncRecommendationsWorker)
    assert id == missing.id
  end

  test "the nightly job asks for every user", %{user: user} do
    seed = media_item_fixture()
    {:ok, _} = Tracking.upsert_entry(user, seed, %{status: :completed, rating: 4})

    assert :ok = perform_job(AnotherTrackingTool.Tracking.RequestRecommendationsWorker, %{})

    assert_enqueued(worker: SyncRecommendationsWorker, args: %{media_item_id: seed.id})
  end
end
