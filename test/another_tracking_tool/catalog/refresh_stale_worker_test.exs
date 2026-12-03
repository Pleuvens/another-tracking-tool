defmodule AnotherTrackingTool.Catalog.RefreshStaleWorkerTest do
  use AnotherTrackingTool.DataCase, async: true
  use Oban.Testing, repo: AnotherTrackingTool.Repo

  import AnotherTrackingTool.AccountsFixtures
  import AnotherTrackingTool.CatalogFixtures

  alias AnotherTrackingTool.Catalog.{EnrichMediaItemWorker, RefreshStaleWorker}
  alias AnotherTrackingTool.Tracking

  defp synced(days_ago),
    do: DateTime.utc_now() |> DateTime.add(-days_ago, :day) |> DateTime.truncate(:second)

  test "refreshes series someone is watching" do
    user = user_fixture()
    watching = media_item_fixture(%{kind: :tv, details_synced_at: synced(1)})
    finished = media_item_fixture(%{kind: :tv, details_synced_at: synced(1)})
    {:ok, _} = Tracking.set_status(user, watching, :watching)
    {:ok, _} = Tracking.set_status(user_fixture(), watching, :watching)
    {:ok, _} = Tracking.set_status(user, finished, :completed)

    assert :ok = perform_job(RefreshStaleWorker, %{})

    assert [%{args: %{"media_item_id" => id}}] = all_enqueued(worker: EnrichMediaItemWorker)
    assert id == watching.id
  end

  test "refetches films with no runtime, once a week at most" do
    old = media_item_fixture(%{kind: :movie, details_synced_at: synced(10)})
    _recent = media_item_fixture(%{kind: :movie, details_synced_at: synced(2)})
    _has_runtime = media_item_fixture(%{kind: :movie, runtime: 90, details_synced_at: synced(10)})
    _shell = media_item_fixture(%{kind: :movie})

    assert :ok = perform_job(RefreshStaleWorker, %{})

    assert [%{args: %{"media_item_id" => id}}] = all_enqueued(worker: EnrichMediaItemWorker)
    assert id == old.id
  end
end
