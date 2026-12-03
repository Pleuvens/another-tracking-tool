defmodule AnotherTrackingToolWeb.ListsLive.Show do
  use AnotherTrackingToolWeb, :live_view

  alias AnotherTrackingTool.{Catalog, Lists, ListSorts, Tracking}
  alias AnotherTrackingTool.Catalog.MediaItem
  alias AnotherTrackingToolWeb.{ListComponents, ListHubComponents}

  @impl true
  def mount(%{"id" => id}, _session, socket) do
    case Lists.fetch_list(me(socket), id) do
      {:ok, list} ->
        {:ok,
         socket
         |> assign(list: list, sort: ListSorts.default(), confirming_delete: false)
         |> assign(query: "", results: [])
         |> load_titles()}

      {:error, :not_found} ->
        {:ok,
         socket
         |> put_flash(:error, dgettext("lists", "List not found."))
         |> push_navigate(to: ~p"/lists")}
    end
  end

  @impl true
  def handle_params(params, _uri, socket) do
    {:noreply,
     socket
     |> assign(:adding, Map.get(params, "adding") == "true")
     |> assign_form(socket.assigns.live_action)}
  end

  defp assign_form(socket, :edit),
    do: assign(socket, :form, to_form(Lists.change_list(socket.assigns.list)))

  defp assign_form(socket, :show), do: assign(socket, :form, nil)

  @impl true
  def handle_event("set_sort", %{"sort" => sort}, socket) do
    {:noreply, socket |> assign(:sort, ListSorts.from_string(sort)) |> load_titles()}
  end

  def handle_event("toggle_adding", _params, socket) do
    path = adding_path(socket.assigns.list, !socket.assigns.adding)
    {:noreply, socket |> assign(query: "", results: []) |> push_patch(to: path)}
  end

  def handle_event("search", %{"q" => query}, socket) do
    {:noreply, assign(socket, query: query, results: search(query))}
  end

  def handle_event("add", %{"id" => media_item_id}, socket) do
    with {:ok, media_item} <- Catalog.fetch_media_item(media_item_id),
         {:ok, _item} <- Lists.add_title(socket.assigns.list, media_item) do
      {:noreply, load_titles(socket)}
    else
      _error -> {:noreply, socket}
    end
  end

  def handle_event("remove", %{"id" => media_item_id}, socket) do
    with {:ok, media_item} <- Catalog.fetch_media_item(media_item_id),
         :ok <- Lists.remove_title(socket.assigns.list, media_item) do
      {:noreply, load_titles(socket)}
    else
      _error -> {:noreply, socket}
    end
  end

  def handle_event("toggle_visibility", _params, socket) do
    list = socket.assigns.list
    next = if list.visibility == :private, do: :circle, else: :private
    {:ok, list} = Lists.update_list(list, %{visibility: next})
    {:noreply, assign(socket, :list, list)}
  end

  def handle_event("ask_delete", _params, socket),
    do: {:noreply, assign(socket, :confirming_delete, true)}

  def handle_event("cancel_delete", _params, socket),
    do: {:noreply, assign(socket, :confirming_delete, false)}

  def handle_event("delete", _params, socket) do
    {:ok, list} = Lists.delete_list(socket.assigns.list)

    {:noreply,
     socket
     |> put_flash(:info, dgettext("lists", "Deleted %{name}.", name: list.name))
     |> push_navigate(to: ~p"/lists")}
  end

  def handle_event("validate", %{"media_list" => params}, socket) do
    changeset =
      socket.assigns.list |> Lists.change_list(params) |> Map.put(:action, :validate)

    {:noreply, assign(socket, :form, to_form(changeset))}
  end

  def handle_event("save", %{"media_list" => params}, socket) do
    case Lists.update_list(socket.assigns.list, params) do
      {:ok, list} ->
        {:noreply, socket |> assign(:list, list) |> push_patch(to: ~p"/lists/#{list}")}

      {:error, changeset} ->
        {:noreply, assign(socket, :form, to_form(changeset))}
    end
  end

  defp adding_path(list, true), do: ~p"/lists/#{list}?adding=true"
  defp adding_path(list, false), do: ~p"/lists/#{list}"

  defp load_titles(socket) do
    user = me(socket)
    titles = Lists.list_titles(socket.assigns.list, socket.assigns.sort)
    media_item_ids = Enum.map(titles, & &1.media_item.id)

    socket
    |> assign(:tiles, Enum.map(titles, &as_tile_entry/1))
    |> assign(:member_ids, MapSet.new(media_item_ids))
    |> assign(:progress, Tracking.progress_for(user.id, media_item_ids))
    |> assign(:seasons, Tracking.current_seasons(user.id, media_item_ids))
  end

  defp as_tile_entry(%{media_item: media_item, entry: entry}) do
    %{
      media_item_id: media_item.id,
      media_item: media_item,
      status: entry && entry.status,
      rating: entry && entry.rating
    }
  end

  defp search(query) do
    with true <- String.trim(query) != "",
         {:ok, items} <- Catalog.search(query) do
      items
    else
      _nothing -> []
    end
  end

  defp me(socket), do: socket.assigns.current_scope.user

  @impl true
  def render(assigns) do
    assigns = assign(assigns, :sorts, ListSorts.all())

    ~H"""
    <Layouts.app flash={@flash} current_scope={@current_scope} active={:lists}>
      <ListComponents.back_link navigate={~p"/lists"}>
        {dgettext("lists", "Lists")}
      </ListComponents.back_link>

      <header class="flex flex-wrap items-end justify-between gap-4">
        <div class="flex min-w-0 flex-col gap-2">
          <h1 class="font-display text-3xl font-bold text-ink">{@list.name}</h1>
          <p :if={@list.description} class="text-sm text-ink-soft">{@list.description}</p>
          <div class="flex flex-wrap items-center gap-2.5 text-[13px] text-ink-soft">
            <span class="font-bold">{ListHubComponents.titles_count(length(@tiles))}</span>
            <button
              id="toggle-visibility"
              type="button"
              phx-click="toggle_visibility"
              class="rounded-full border border-line bg-paper-0 px-3 py-1 text-xs font-extrabold text-ink transition-colors hover:bg-paper-2"
            >
              <ListHubComponents.visibility_badge visibility={@list.visibility} />
            </button>
            <.link
              id="edit-list"
              patch={~p"/lists/#{@list}/edit"}
              class="font-bold underline-offset-2 hover:text-ink hover:underline"
            >
              {dgettext("lists", "Edit")}
            </.link>
          </div>
        </div>
        <div class="flex gap-2">
          <.button id="ask-delete" variant="outline" phx-click="ask_delete">
            {dgettext("lists", "Delete")}
          </.button>
          <.button id="toggle-adding" variant="primary" phx-click="toggle_adding">
            <.icon :if={!@adding} name="hero-plus" class="size-4" />
            {if @adding, do: dgettext("lists", "Done"), else: dgettext("lists", "Add titles")}
          </.button>
        </div>
      </header>

      <div
        :if={@confirming_delete}
        id="delete-confirm"
        role="alert"
        class="mt-5 flex flex-wrap items-center justify-between gap-3 rounded-2xl border border-ink bg-paper-0 px-4 py-3.5 text-sm"
      >
        <span>
          <b>{dgettext("lists", "Delete “%{name}”?", name: @list.name)}</b>
          {dgettext("lists", "The titles stay in your tracking.")}
        </span>
        <span class="flex gap-2">
          <.button variant="outline" phx-click="cancel_delete">
            {dgettext("lists", "Keep it")}
          </.button>
          <.button id="confirm-delete" variant="primary" phx-click="delete">
            {dgettext("lists", "Delete list")}
          </.button>
        </span>
      </div>

      <section
        :if={@adding}
        id="add-titles"
        class="mt-6 flex flex-col gap-3 rounded-[18px] border border-ink bg-paper-0 p-4"
      >
        <form id="list-search-form" phx-change="search" phx-submit="search">
          <.search_input
            id="list-search-field"
            name="q"
            value={@query}
            placeholder={dgettext("lists", "Search a film or a series")}
            phx-debounce="300"
            phx-mounted={JS.focus()}
          />
        </form>
        <ul :if={@results != []} id="search-results" class="flex flex-col">
          <.search_result
            :for={media_item <- @results}
            media_item={media_item}
            added={MapSet.member?(@member_ids, media_item.id)}
          />
        </ul>
        <p :if={@results == [] and String.trim(@query) != ""} class="px-2 text-sm text-ink-soft">
          {dgettext("lists", "Nothing matches “%{query}”.", query: @query)}
        </p>
      </section>

      <div :if={@tiles != []} id="sort-chips" class="mt-6 flex flex-wrap items-center gap-1.5">
        <span class="mr-1 text-[13px] text-ink-soft">{dgettext("lists", "Sort")}</span>
        <.filter_chip
          :for={sort <- @sorts}
          active={@sort == sort}
          phx-click="set_sort"
          phx-value-sort={sort}
        >
          {sort_label(sort)}
        </.filter_chip>
      </div>

      <div :if={@tiles == [] and !@adding} id="empty-list" class="mt-6">
        <.empty_state title={dgettext("lists", "This list is empty")}>
          {dgettext(
            "lists",
            "Search for titles to add, or use “Add to list” on any title page. You don’t need to track a title to save it here."
          )}
        </.empty_state>
      </div>

      <ListComponents.tile_grid entries={@tiles} progress={@progress} seasons={@seasons}>
        <:tile_action :let={entry}>
          <button
            type="button"
            phx-click="remove"
            phx-value-id={entry.media_item_id}
            aria-label={
              dgettext("lists", "Remove %{title} from this list",
                title: MediaItem.display_title(entry.media_item)
              )
            }
            class="absolute top-2 right-2 flex size-8 items-center justify-center rounded-full bg-paper-0 text-ink opacity-0 shadow-md transition-opacity group-hover:opacity-100 focus-visible:opacity-100"
          >
            <.icon name="hero-x-mark" class="size-4" />
          </button>
        </:tile_action>
      </ListComponents.tile_grid>

      <ListHubComponents.list_form_dialog
        :if={@form}
        id="edit-list-form"
        form={@form}
        title={dgettext("lists", "Edit list")}
        submit_label={dgettext("lists", "Save")}
        cancel={~p"/lists/#{@list}"}
      />
    </Layouts.app>
    """
  end

  attr :media_item, MediaItem, required: true
  attr :added, :boolean, required: true

  defp search_result(assigns) do
    ~H"""
    <li class="flex items-center gap-3 rounded-xl p-2 hover:bg-paper">
      <.poster
        src={tmdb_image(@media_item.poster_path, "w92")}
        framed={false}
        class="w-8 shrink-0"
      />
      <span class="flex min-w-0 flex-1 flex-col">
        <span class="truncate text-sm font-extrabold text-ink">
          {MediaItem.display_title(@media_item)}
        </span>
        <span class="text-xs text-ink-soft">{MediaItem.year(@media_item)}</span>
      </span>
      <.filter_chip
        active={@added}
        phx-click={if @added, do: "remove", else: "add"}
        phx-value-id={@media_item.id}
      >
        {if @added, do: dgettext("lists", "Added"), else: dgettext("lists", "Add")}
      </.filter_chip>
    </li>
    """
  end

  defp sort_label(:added), do: dgettext("lists", "Recently added")
  defp sort_label(:title), do: dgettext("lists", "Title")
  defp sort_label(:rating), do: dgettext("lists", "Your rating")
end
