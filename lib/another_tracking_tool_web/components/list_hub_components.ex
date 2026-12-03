defmodule AnotherTrackingToolWeb.ListHubComponents do
  use AnotherTrackingToolWeb, :html

  alias AnotherTrackingTool.ListVisibilities

  @card_class "flex rounded-2xl border border-line-soft bg-paper-0 text-ink transition hover:-translate-y-0.5 hover:border-ink hover:shadow-[0_10px_24px_-12px_rgba(18,18,18,0.28)]"
  @stack_size 3
  @cover_size 4

  attr :status, :atom, required: true
  attr :count, :integer, required: true
  attr :posters, :list, required: true

  def status_card(assigns) do
    assigns =
      assign(assigns, card_class: @card_class, slots: fill_slots(assigns.posters, @stack_size))

    ~H"""
    <.link
      navigate={~p"/lists/status/#{@status}"}
      id={"status-card-#{@status}"}
      class={[@card_class, "items-center gap-3.5 p-3.5"]}
    >
      <span class="relative h-13 w-13 shrink-0" aria-hidden="true">
        <span
          :for={{path, index} <- Enum.with_index(@slots)}
          class="absolute h-11 w-7.5 overflow-hidden rounded-md border-[1.5px] border-paper-0 bg-line-soft"
          style={"top: #{index * 4}px; left: #{index * 10}px"}
        >
          <img :if={path} src={tmdb_image(path, "w92")} alt="" class="size-full object-cover" />
        </span>
      </span>
      <span class="flex min-w-0 flex-col">
        <span class="text-sm font-extrabold">{status_card_label(@status)}</span>
        <span class="text-[13px] text-ink-soft">{titles_count(@count)}</span>
      </span>
    </.link>
    """
  end

  attr :summary, :map, required: true

  def list_card(assigns) do
    assigns =
      assign(assigns,
        card_class: @card_class,
        list: assigns.summary.list,
        slots: fill_slots(assigns.summary.cover_posters, @cover_size)
      )

    ~H"""
    <.link
      navigate={~p"/lists/#{@list}"}
      id={"list-card-#{@list.id}"}
      class={[@card_class, "flex-col gap-3 rounded-[18px] p-3"]}
    >
      <span class="grid aspect-4/3 grid-cols-2 gap-1 overflow-hidden rounded-xl" aria-hidden="true">
        <span :for={path <- @slots} class="overflow-hidden bg-paper-2">
          <img :if={path} src={tmdb_image(path, "w185")} alt="" class="size-full object-cover" />
        </span>
      </span>
      <span class="flex flex-col gap-1 px-1 pb-1">
        <span class="font-display text-[17px] font-bold">{@list.name}</span>
        <span class="flex items-center gap-1.5 text-[13px] text-ink-soft">
          {titles_count(@summary.item_count)} · <.visibility_badge visibility={@list.visibility} />
        </span>
      </span>
    </.link>
    """
  end

  def new_list_card(assigns) do
    ~H"""
    <.link
      patch={~p"/lists/new"}
      id="new-list-card"
      class="flex min-h-60 flex-col items-center justify-center gap-2.5 rounded-[18px] border-[1.5px] border-dashed border-line p-3 text-sm font-extrabold text-ink-soft transition hover:-translate-y-0.5 hover:border-ink hover:text-ink"
    >
      <span class="flex size-11 items-center justify-center rounded-full bg-paper-2 text-ink">
        <.icon name="hero-plus" class="size-5" />
      </span>
      {dgettext("lists", "New list")}
    </.link>
    """
  end

  attr :visibility, :atom, required: true

  def visibility_badge(assigns) do
    ~H"""
    <span class="inline-flex items-center gap-1">
      <.icon name={visibility_icon(@visibility)} class="size-3.5" />
      {visibility_label(@visibility)}
    </span>
    """
  end

  attr :id, :string, required: true
  attr :form, Phoenix.HTML.Form, required: true
  attr :title, :string, required: true
  attr :submit_label, :string, required: true
  attr :cancel, :string, required: true

  def list_form_dialog(assigns) do
    assigns = assign(assigns, :visibilities, ListVisibilities.all())

    ~H"""
    <div class="fixed inset-0 z-40 flex items-start justify-center overflow-y-auto bg-ink/40 px-4 py-24">
      <.focus_wrap
        id={"#{@id}-dialog"}
        role="dialog"
        aria-modal="true"
        aria-labelledby={"#{@id}-title"}
        phx-window-keydown={JS.patch(@cancel)}
        phx-key="escape"
        phx-click-away={JS.patch(@cancel)}
        class="flex w-full max-w-md flex-col gap-4 rounded-[20px] bg-paper-0 p-6"
      >
        <h2 id={"#{@id}-title"} class="font-display text-2xl font-bold text-ink">{@title}</h2>
        <.form for={@form} id={@id} phx-change="validate" phx-submit="save">
          <.input field={@form[:name]} label={dgettext("lists", "Name")} phx-mounted={JS.focus()} />
          <.input
            field={@form[:description]}
            type="textarea"
            rows="2"
            label={dgettext("lists", "Description (optional)")}
          />
          <fieldset class="mt-2 flex flex-col gap-1.5">
            <legend class="mb-1.5 text-sm font-extrabold text-ink">
              {dgettext("lists", "Who can see it")}
            </legend>
            <div class="grid grid-cols-2 gap-2">
              <label
                :for={visibility <- @visibilities}
                class="flex cursor-pointer flex-col gap-0.5 rounded-xl border-[1.5px] border-line px-3.5 py-2.5 text-ink transition has-checked:border-ink has-checked:bg-ink has-checked:text-paper-0"
              >
                <input
                  type="radio"
                  name={@form[:visibility].name}
                  value={visibility}
                  checked={to_string(@form[:visibility].value) == to_string(visibility)}
                  class="sr-only"
                />
                <span class="text-sm font-extrabold">{visibility_label(visibility)}</span>
                <span class="text-xs opacity-80">{visibility_hint(visibility)}</span>
              </label>
            </div>
          </fieldset>
          <div class="mt-6 flex justify-end gap-2">
            <.button variant="outline" patch={@cancel}>{dgettext("lists", "Cancel")}</.button>
            <.button variant="primary" phx-disable-with>{@submit_label}</.button>
          </div>
        </.form>
      </.focus_wrap>
    </div>
    """
  end

  defp status_card_label(:all), do: dgettext("lists", "Everything")
  defp status_card_label(status), do: watch_status_label(status)

  def titles_count(count), do: dngettext("lists", "%{count} title", "%{count} titles", count)

  defp fill_slots(posters, size), do: Enum.take(posters ++ List.duplicate(nil, size), size)

  defp visibility_icon(:private), do: "hero-lock-closed"
  defp visibility_icon(:circle), do: "hero-user-group"

  defp visibility_label(:private), do: dgettext("lists", "Private")
  defp visibility_label(:circle), do: dgettext("lists", "Circle")

  defp visibility_hint(:private), do: dgettext("lists", "Only you")
  defp visibility_hint(:circle), do: dgettext("lists", "Ready to share with your circle")
end
