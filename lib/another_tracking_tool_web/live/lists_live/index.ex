defmodule AnotherTrackingToolWeb.ListsLive.Index do
  use AnotherTrackingToolWeb, :live_view

  alias AnotherTrackingTool.{Lists, Tracking, WatchStatuses}
  alias AnotherTrackingTool.Lists.MediaList
  alias AnotherTrackingToolWeb.ListHubComponents

  @posters_per_status 3

  @impl true
  def mount(_params, _session, socket) do
    user = me(socket)

    {:ok,
     socket
     |> assign(:lists, Lists.list_lists(user))
     |> assign(:status_counts, Tracking.status_counts(user))
     |> assign(:status_posters, posters_by_card(user))}
  end

  defp posters_by_card(user) do
    user
    |> Tracking.status_posters(@posters_per_status)
    |> Map.put(:all, Tracking.recent_posters(user, @posters_per_status))
  end

  @impl true
  def handle_params(_params, _uri, socket) do
    {:noreply, assign_form(socket, socket.assigns.live_action)}
  end

  defp assign_form(socket, :new),
    do: assign(socket, :form, to_form(Lists.change_list(%MediaList{})))

  defp assign_form(socket, :index), do: assign(socket, :form, nil)

  @impl true
  def handle_event("validate", %{"media_list" => params}, socket) do
    changeset = %MediaList{} |> Lists.change_list(params) |> Map.put(:action, :validate)
    {:noreply, assign(socket, :form, to_form(changeset))}
  end

  def handle_event("save", %{"media_list" => params}, socket) do
    case Lists.create_list(me(socket), params) do
      {:ok, list} -> {:noreply, push_navigate(socket, to: ~p"/lists/#{list}?adding=true")}
      {:error, changeset} -> {:noreply, assign(socket, :form, to_form(changeset))}
    end
  end

  defp me(socket), do: socket.assigns.current_scope.user

  @impl true
  def render(assigns) do
    assigns = assign(assigns, :statuses, [:all | WatchStatuses.all()])

    ~H"""
    <Layouts.app flash={@flash} current_scope={@current_scope} active={:lists}>
      <Layouts.page_header>{dgettext("lists", "Lists")}</Layouts.page_header>
      <p class="mt-1 text-sm text-ink-soft">
        {dgettext("lists", "Your tracking fills the status shelves. You build the rest.")}
      </p>

      <section id="status-shelves" class="mt-8 flex flex-col gap-3.5">
        <.section_label>{dgettext("lists", "By status")}</.section_label>
        <div class="grid grid-cols-[repeat(auto-fill,minmax(190px,1fr))] gap-3">
          <ListHubComponents.status_card
            :for={status <- @statuses}
            status={status}
            count={Map.fetch!(@status_counts, status)}
            posters={Map.get(@status_posters, status, [])}
          />
        </div>
      </section>

      <section id="my-lists" class="mt-10 flex flex-col gap-3.5">
        <.section_label>
          {dgettext("lists", "Your lists · %{count}", count: length(@lists))}
        </.section_label>
        <div class="grid grid-cols-[repeat(auto-fill,minmax(220px,1fr))] gap-5">
          <ListHubComponents.list_card :for={summary <- @lists} summary={summary} />
          <ListHubComponents.new_list_card />
        </div>
      </section>

      <ListHubComponents.list_form_dialog
        :if={@form}
        id="new-list-form"
        form={@form}
        title={dgettext("lists", "New list")}
        submit_label={dgettext("lists", "Create list")}
        cancel={~p"/lists"}
      />
    </Layouts.app>
    """
  end
end
