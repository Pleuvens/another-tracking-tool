defmodule AnotherTrackingToolWeb.ListsLive.Status do
  use AnotherTrackingToolWeb, :live_view

  alias AnotherTrackingTool.{ListSorts, Tracking, WatchStatuses}
  alias AnotherTrackingToolWeb.ListComponents

  @impl true
  def mount(_params, _session, socket) do
    if connected?(socket), do: Tracking.subscribe_activity()
    {:ok, assign(socket, :sort, ListSorts.default())}
  end

  @impl true
  def handle_params(%{"status" => status}, _uri, socket) do
    {:noreply, socket |> assign(:status, filter_from(status)) |> load()}
  end

  @impl true
  def handle_event("set_sort", %{"sort" => sort}, socket) do
    {:noreply, socket |> assign(:sort, ListSorts.from_string(sort)) |> load()}
  end

  def handle_event("set_status_filter", %{"status" => status}, socket) do
    {:noreply, push_patch(socket, to: ~p"/lists/status/#{status}")}
  end

  @impl true
  def handle_info({:activity, %{user_id: user_id}}, socket) do
    if user_id == me(socket).id, do: {:noreply, load(socket)}, else: {:noreply, socket}
  end

  defp load(socket) do
    user = me(socket)
    entries = Tracking.my_list(user, socket.assigns.status, socket.assigns.sort)
    show_ids = Enum.map(entries, & &1.media_item_id)

    socket
    |> assign(:entries, entries)
    |> assign(:counts, Tracking.status_counts(user))
    |> assign(:progress, Tracking.progress_for(user.id, show_ids))
    |> assign(:seasons, Tracking.current_seasons(user.id, show_ids))
  end

  defp me(socket), do: socket.assigns.current_scope.user

  defp filter_from(status) do
    Enum.find([:all | WatchStatuses.all()], :all, &(Atom.to_string(&1) == status))
  end

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash} current_scope={@current_scope} active={:lists}>
      <ListComponents.back_link navigate={~p"/lists"}>
        {dgettext("lists", "Lists")}
      </ListComponents.back_link>
      <Layouts.page_header>{ListComponents.status_title(@status)}</Layouts.page_header>

      <ListComponents.status_filters status={@status} counts={@counts} />
      <ListComponents.sort_chips :if={@entries != []} sort={@sort} />

      <div :if={@entries == []} class="mt-6">
        <.empty_state :if={@status == :all} title={dgettext("watchlist", "Your list is empty")}>
          {dgettext(
            "watchlist",
            "Add a film or a series from Discover, or bring over what you already track elsewhere."
          )}
          <:action>
            <.button variant="primary" navigate={~p"/search"}>
              {dgettext("watchlist", "Search")}
            </.button>
            <.button variant="outline" navigate={~p"/import"}>
              {dgettext("watchlist", "Import a CSV")}
            </.button>
          </:action>
        </.empty_state>

        <.empty_state
          :if={@status != :all}
          title={dgettext("watchlist", "Nothing with that status")}
        >
          {dgettext("watchlist", "Pick another filter, or add something new from Discover.")}
          <:action>
            <.button variant="primary" phx-click="set_status_filter" phx-value-status="all">
              {dgettext("watchlist", "Show everything")}
            </.button>
          </:action>
        </.empty_state>
      </div>

      <ListComponents.tile_grid entries={@entries} progress={@progress} seasons={@seasons} />
    </Layouts.app>
    """
  end
end
