defmodule AnotherTrackingTool.Repo.Migrations.CreateMediaLists do
  use Ecto.Migration

  def change do
    create table(:media_lists, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :user_id, references(:users, type: :binary_id, on_delete: :delete_all), null: false
      add :name, :string, null: false
      add :description, :text
      add :visibility, :string, null: false, default: "private"

      timestamps(type: :utc_datetime)
    end

    create index(:media_lists, [:user_id])

    create table(:media_list_items, primary_key: false) do
      add :id, :binary_id, primary_key: true

      add :media_list_id, references(:media_lists, type: :binary_id, on_delete: :delete_all),
        null: false

      add :media_item_id, references(:media_items, type: :binary_id, on_delete: :delete_all),
        null: false

      timestamps(type: :utc_datetime_usec, updated_at: false)
    end

    create unique_index(:media_list_items, [:media_list_id, :media_item_id])
    create index(:media_list_items, [:media_item_id])
  end
end
