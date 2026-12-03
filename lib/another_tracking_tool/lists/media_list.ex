defmodule AnotherTrackingTool.Lists.MediaList do
  use AnotherTrackingTool.Schema

  import Ecto.Changeset

  alias AnotherTrackingTool.Accounts.User
  alias AnotherTrackingTool.ListVisibilities
  alias AnotherTrackingTool.Lists.MediaListItem

  schema "media_lists" do
    field :name, :string
    field :description, :string

    field :visibility, Ecto.Enum,
      values: ListVisibilities.all(),
      default: ListVisibilities.default()

    belongs_to :user, User
    has_many :items, MediaListItem

    timestamps()
  end

  def changeset(list, attrs) do
    list
    |> cast(attrs, [:name, :description, :visibility])
    |> update_change(:name, &String.trim/1)
    |> validate_required([:name])
    |> validate_length(:name, max: 80)
    |> validate_length(:description, max: 500)
  end
end
