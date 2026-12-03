defmodule AnotherTrackingToolWeb.ListPickerComponents do
  use AnotherTrackingToolWeb, :html

  @menu_id "list-picker-menu"

  attr :memberships, :list, required: true
  attr :new_list_path, :string, required: true

  def list_picker(assigns) do
    assigns =
      assign(assigns,
        menu_id: @menu_id,
        holding: for(%{holds_title?: true, list: list} <- assigns.memberships, do: list)
      )

    ~H"""
    <div id="list-picker" class="flex flex-wrap items-center gap-2">
      <div class="relative">
        <.button
          id="list-picker-toggle"
          variant="primary"
          phx-click={JS.toggle(to: "##{@menu_id}", display: "flex")}
          aria-controls={@menu_id}
        >
          <.icon name="hero-bookmark" class="size-4" />
          <span class="whitespace-nowrap">{dgettext("lists", "Add to list")}</span>
        </.button>

        <div
          id={@menu_id}
          role="menu"
          phx-click-away={JS.hide(to: "##{@menu_id}")}
          phx-window-keydown={JS.hide(to: "##{@menu_id}")}
          phx-key="escape"
          class="absolute top-13 left-0 z-20 hidden w-80 flex-col rounded-2xl border border-ink bg-paper-0 p-2 shadow-[0_18px_40px_-16px_rgba(18,18,18,0.35)]"
        >
          <.section_label class="px-2.5 py-2">{dgettext("lists", "Save to list")}</.section_label>
          <button
            :for={%{list: list, holds_title?: holds_title?} <- @memberships}
            id={"list-picker-#{list.id}"}
            type="button"
            role="menuitemcheckbox"
            aria-checked={to_string(holds_title?)}
            phx-click="toggle_list"
            phx-value-id={list.id}
            class="flex min-h-11 items-center gap-3 rounded-xl px-2.5 text-left text-sm font-bold text-ink hover:bg-paper"
          >
            <span class={[
              "flex size-4.5 shrink-0 items-center justify-center rounded border-[1.5px]",
              if(holds_title?, do: "border-ink bg-ink text-paper-0", else: "border-line")
            ]}>
              <.icon :if={holds_title?} name="hero-check" class="size-3" />
            </span>
            <span class="flex-1 truncate">{list.name}</span>
          </button>
          <p :if={@memberships == []} class="px-2.5 py-2 text-sm text-ink-soft">
            {dgettext("lists", "You have no lists yet.")}
          </p>
          <div class="mx-1 my-1.5 h-px bg-line-soft"></div>
          <.link
            id="list-picker-new"
            patch={@new_list_path}
            class="flex min-h-11 items-center gap-2.5 rounded-xl px-2.5 text-sm font-extrabold text-ink hover:bg-paper"
          >
            <.icon name="hero-plus" class="size-4" />
            {dgettext("lists", "New list with this title")}
          </.link>
        </div>
      </div>

      <.link
        :for={list <- @holding}
        navigate={~p"/lists/#{list}"}
        class="rounded-full border border-line bg-paper-0 px-3 py-1.5 text-[13px] font-bold text-ink transition-colors hover:bg-paper-2"
      >
        {list.name}
      </.link>
    </div>
    """
  end
end
