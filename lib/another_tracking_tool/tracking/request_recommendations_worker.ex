defmodule AnotherTrackingTool.Tracking.RequestRecommendationsWorker do
  use Oban.Worker, queue: :metadata

  alias AnotherTrackingTool.{Accounts, Tracking}

  @impl Oban.Worker
  def perform(%Oban.Job{}) do
    Enum.each(Accounts.list_users(), &Tracking.request_recommendations/1)
  end
end
