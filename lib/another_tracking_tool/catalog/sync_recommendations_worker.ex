defmodule AnotherTrackingTool.Catalog.SyncRecommendationsWorker do
  use Oban.Worker, queue: :metadata, unique: [period: 3600, keys: [:media_item_id]]

  alias AnotherTrackingTool.Catalog
  alias AnotherTrackingTool.Catalog.Recommendations

  @impl Oban.Worker
  def perform(%Oban.Job{args: %{"media_item_id" => id}}) do
    with {:ok, media_item} <- Catalog.fetch_media_item(id),
         {:ok, _source} <- Recommendations.sync(media_item) do
      :ok
    else
      {:error, :not_found} -> {:cancel, :not_found}
      error -> error
    end
  end
end
