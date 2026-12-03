defmodule AnotherTrackingTool.Catalog.TitleOrder do
  import Ecto.Query

  def by_display_title(query) do
    order_by(query, [media_item: m],
      asc: fragment("lower(coalesce(?, ?, ?))", m.title_fr, m.title_en, m.original_title),
      asc: m.id
    )
  end
end
