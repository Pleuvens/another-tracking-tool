defmodule AnotherTrackingTool.Repo.Migrations.CreateTitleRecommendations do
  use Ecto.Migration

  def change do
    alter table(:media_items) do
      add :recommendations_synced_at, :utc_datetime
    end

    create table(:title_recommendations, primary_key: false) do
      add :id, :binary_id, primary_key: true

      add :source_id, references(:media_items, type: :binary_id, on_delete: :delete_all),
        null: false

      add :recommended_id, references(:media_items, type: :binary_id, on_delete: :delete_all),
        null: false

      add :rank, :integer, null: false

      timestamps(type: :utc_datetime, updated_at: false)
    end

    create unique_index(:title_recommendations, [:source_id, :recommended_id])
    create index(:title_recommendations, [:recommended_id])
  end
end
