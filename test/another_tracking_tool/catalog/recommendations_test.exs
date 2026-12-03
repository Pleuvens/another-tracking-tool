defmodule AnotherTrackingTool.Catalog.RecommendationsTest do
  use AnotherTrackingTool.DataCase, async: true
  use Oban.Testing, repo: AnotherTrackingTool.Repo

  import AnotherTrackingTool.CatalogFixtures

  alias AnotherTrackingTool.Catalog
  alias AnotherTrackingTool.Catalog.{EnrichMediaItemWorker, Recommendations}
  alias AnotherTrackingTool.TmdbStub

  defp stub_recs(results),
    do: TmdbStub.stub([{"/3/movie/603/recommendations", %{"results" => results}}])

  test "stores ranked recommendations and stamps the source" do
    source = media_item_fixture(%{kind: :movie, source_id: 603})

    stub_recs([
      %{"id" => 604, "title" => "Matrix Reloaded"},
      %{"id" => 605, "title" => "Matrix Revolutions"}
    ])

    assert {:ok, synced} = Recommendations.sync(source)
    assert synced.recommendations_synced_at

    ranked =
      [source.id]
      |> Recommendations.recommended_by()
      |> Enum.sort_by(& &1.rank)
      |> Enum.map(&{&1.rank, &1.recommended.title_fr})

    assert ranked == [{1, "Matrix Reloaded"}, {2, "Matrix Revolutions"}]
    assert length(all_enqueued(worker: EnrichMediaItemWorker)) == 2
  end

  test "a second sync replaces the old list" do
    source = media_item_fixture(%{kind: :movie, source_id: 603})

    stub_recs([%{"id" => 604, "title" => "Old pick"}])
    {:ok, source} = Recommendations.sync(source)
    stub_recs([%{"id" => 605, "title" => "New pick"}])
    {:ok, _} = Recommendations.sync(source)

    assert [%{recommended: %{title_fr: "New pick"}}] = Recommendations.recommended_by([source.id])
  end

  test "needs a sync when never synced or older than the cutoff" do
    cutoff = ~U[2026-11-01 00:00:00Z]
    never = media_item_fixture()

    {:ok, old} =
      media_item_fixture()
      |> Catalog.update_media_item(%{
        recommendations_synced_at: ~U[2026-10-01 00:00:00Z]
      })

    {:ok, fresh} =
      media_item_fixture()
      |> Catalog.update_media_item(%{
        recommendations_synced_at: ~U[2026-11-20 00:00:00Z]
      })

    ids =
      [never.id, old.id, fresh.id] |> Recommendations.needing_sync(cutoff) |> Enum.map(& &1.id)

    assert Enum.sort(ids) == Enum.sort([never.id, old.id])
  end
end
