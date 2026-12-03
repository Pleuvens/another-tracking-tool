defmodule AnotherTrackingTool.Catalog.RefreshStaleWorker do
  use Oban.Worker, queue: :metadata

  alias AnotherTrackingTool.{Catalog, Tracking}

  @runtime_retry_days 7
  @runtime_batch 100

  @impl Oban.Worker
  def perform(%Oban.Job{}) do
    Enum.each(stale_media_items(), &Catalog.refresh_details/1)
  end

  defp stale_media_items do
    Tracking.media_items_with_status(:watching, :tv) ++
      Catalog.films_missing_runtime(runtime_retry_cutoff(), @runtime_batch)
  end

  defp runtime_retry_cutoff, do: DateTime.add(DateTime.utc_now(), -@runtime_retry_days, :day)
end
