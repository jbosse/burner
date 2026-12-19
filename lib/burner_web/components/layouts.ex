defmodule BurnerWeb.Layouts do
  @moduledoc """
  This module holds layouts and related functionality
  used by your application.
  """
  use BurnerWeb, :html

  # Embed all files in layouts/* within this module.
  # The default root.html.heex file contains the HTML
  # skeleton of your application, namely HTML headers
  # and other static content.
  embed_templates "layouts/*"

  @doc """
  Renders your app layout.

  This function is typically invoked from every template,
  and it often contains your application menu, sidebar,
  or similar.

  ## Examples

      <Layouts.app flash={@flash}>
        <h1>Content</h1>
      </Layouts.app>

  """
  attr :flash, :map, required: true, doc: "the map of flash messages"

  attr :current_scope, :map,
    default: nil,
    doc: "the current [scope](https://hexdocs.pm/phoenix/scopes.html)"

  attr :character, :map, default: nil
  attr :active_tab, :atom, default: nil
  attr :unread, :boolean, default: false

  slot :inner_block, required: true

  def app(assigns) do
    ~H"""
    <div class="mx-auto max-w-md min-h-screen flex flex-col bg-base-100">
      <header
        :if={@character}
        class="px-4 py-3 flex items-center justify-between border-b border-base-300"
      >
        <div>
          <div class="font-bold tracking-widest text-primary">BURNER</div>
          <div class="text-xs opacity-60">{@character.codename} · {@character.power.name}</div>
        </div>
        <div class="text-right text-xs">
          <div>LVL {@character.level} · {@character.xp} XP</div>
          <div class="flex items-center gap-1 justify-end">
            <progress
              class="progress progress-error w-16"
              value={@character.hp}
              max={@character.max_hp}
            />
            <span class="opacity-60">{@character.hp}/{@character.max_hp}</span>
          </div>
        </div>
      </header>

      <main class="flex-1 px-4 py-4 pb-24 space-y-4">
        {render_slot(@inner_block)}
      </main>

      <nav
        :if={@character}
        class="fixed bottom-0 left-1/2 -translate-x-1/2 w-full max-w-md border-t border-base-300 bg-base-200 flex"
      >
        <.link
          navigate={~p"/city"}
          class={["flex-1 py-3 text-center text-sm", @active_tab == :city && "text-primary font-bold"]}
        >
          <.icon name="hero-map" class="size-5" />
          <div>City</div>
        </.link>
        <.link
          navigate={~p"/phone"}
          class={[
            "flex-1 py-3 text-center text-sm relative",
            @active_tab == :phone && "text-primary font-bold"
          ]}
        >
          <span class="relative inline-block">
            <.icon name="hero-chat-bubble-left-right" class="size-5" />
            <span :if={@unread} class="absolute -top-1 -right-2 badge badge-error badge-xs" />
          </span>
          <div>Phone</div>
        </.link>
      </nav>
    </div>

    <.flash_group flash={@flash} />
    """
  end

  @doc """
  Shows the flash group with standard titles and content.

  ## Examples

      <.flash_group flash={@flash} />
  """
  attr :flash, :map, required: true, doc: "the map of flash messages"
  attr :id, :string, default: "flash-group", doc: "the optional id of flash container"

  def flash_group(assigns) do
    ~H"""
    <div id={@id} aria-live="polite">
      <.flash kind={:info} flash={@flash} />
      <.flash kind={:error} flash={@flash} />

      <.flash
        id="client-error"
        kind={:error}
        title={gettext("We can't find the internet")}
        phx-disconnected={show(".phx-client-error #client-error") |> JS.remove_attribute("hidden")}
        phx-connected={hide("#client-error") |> JS.set_attribute({"hidden", ""})}
        hidden
      >
        {gettext("Attempting to reconnect")}
        <.icon name="hero-arrow-path" class="ml-1 size-3 motion-safe:animate-spin" />
      </.flash>

      <.flash
        id="server-error"
        kind={:error}
        title={gettext("Something went wrong!")}
        phx-disconnected={show(".phx-server-error #server-error") |> JS.remove_attribute("hidden")}
        phx-connected={hide("#server-error") |> JS.set_attribute({"hidden", ""})}
        hidden
      >
        {gettext("Attempting to reconnect")}
        <.icon name="hero-arrow-path" class="ml-1 size-3 motion-safe:animate-spin" />
      </.flash>
    </div>
    """
  end

  @doc """
  Provides dark vs light theme toggle based on themes defined in app.css.

  See <head> in root.html.heex which applies the theme before page load.
  """
  def theme_toggle(assigns) do
    ~H"""
    <div class="card relative flex flex-row items-center border-2 border-base-300 bg-base-300 rounded-full">
      <div class="absolute w-1/3 h-full rounded-full border-1 border-base-200 bg-base-100 brightness-200 left-0 [[data-theme=light]_&]:left-1/3 [[data-theme=dark]_&]:left-2/3 transition-[left]" />

      <button
        class="flex p-2 cursor-pointer w-1/3"
        phx-click={JS.dispatch("phx:set-theme")}
        data-phx-theme="system"
      >
        <.icon name="hero-computer-desktop-micro" class="size-4 opacity-75 hover:opacity-100" />
      </button>

      <button
        class="flex p-2 cursor-pointer w-1/3"
        phx-click={JS.dispatch("phx:set-theme")}
        data-phx-theme="light"
      >
        <.icon name="hero-sun-micro" class="size-4 opacity-75 hover:opacity-100" />
      </button>

      <button
        class="flex p-2 cursor-pointer w-1/3"
        phx-click={JS.dispatch("phx:set-theme")}
        data-phx-theme="dark"
      >
        <.icon name="hero-moon-micro" class="size-4 opacity-75 hover:opacity-100" />
      </button>
    </div>
    """
  end
end
