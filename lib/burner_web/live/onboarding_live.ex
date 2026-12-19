defmodule BurnerWeb.OnboardingLive do
  use BurnerWeb, :live_view

  alias Burner.{Characters, Powers, World}
  alias BurnerWeb.CharacterAuth

  @impl true
  def mount(_params, _session, socket) do
    {:ok,
     socket
     |> assign(
       powers: Powers.list_powers(),
       selected_power: nil,
       form: to_form(Characters.change_character())
     )}
  end

  @impl true
  def handle_event("select_power", %{"slug" => slug}, socket) do
    {:noreply, assign(socket, :selected_power, Powers.get_power_by_slug!(slug))}
  end

  def handle_event("validate", %{"character" => params}, socket) do
    form =
      Characters.change_character(%Burner.Characters.Character{}, params)
      |> Map.put(:action, :validate)
      |> to_form()

    {:noreply, assign(socket, :form, form)}
  end

  def handle_event("create", %{"character" => params}, socket) do
    case socket.assigns.selected_power do
      nil ->
        {:noreply, put_flash(socket, :error, "Choose your power first.")}

      power ->
        params =
          params
          |> Map.put("power_id", power.id)
          |> Map.put("room_id", World.get_room_by_slug!("safehouse").id)

        case Characters.create_character(params) do
          {:ok, character, recovery_code} ->
            send_agency_welcome(character, recovery_code)
            token = CharacterAuth.sign_token(character.id)
            {:noreply, redirect(socket, to: ~p"/enter/#{token}")}

          {:error, changeset} ->
            {:noreply, assign(socket, :form, to_form(changeset))}
        end
    end
  end

  def handle_event("recover", %{"handle" => handle, "code" => code}, socket) do
    case Characters.recover(handle, code) do
      {:ok, character} ->
        token = CharacterAuth.sign_token(character.id)
        {:noreply, redirect(socket, to: ~p"/enter/#{token}")}

      :error ->
        {:noreply, put_flash(socket, :error, "No match. Check the handle and recovery phrase.")}
    end
  end

  # The agency's first text doubles as credential delivery: the recovery
  # phrase lives in the player's message history, findable forever.
  defp send_agency_welcome(character, recovery_code) do
    thread = Burner.Messaging.create_thread("THE AGENCY", [character.id])

    Burner.Messaging.post_message(
      thread,
      nil,
      "HANDLER",
      "Welcome to the wire, #{character.codename}. " <>
        "If you lose this phone, get to any browser and tell us: " <>
        "#{character.handle} / #{recovery_code}. Memorize it. We don't repeat ourselves."
    )
  end

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash}>
      <div class="mx-auto max-w-md space-y-6 py-8">
        <div class="text-center space-y-2">
          <h1 class="text-3xl font-bold tracking-widest text-primary">BURNER</h1>
          <p class="opacity-70">
            You found a phone taped under a bench in Bryant Park.
            No brand, no lock screen, one app. It buzzes the moment you pick it up.
          </p>
          <p class="font-mono text-sm text-success text-left">
            &gt; We've been watching you since the incident.<br />
            &gt; We have work for people like you. This phone is how we reach you.<br />
            &gt; Pick a codename. Your real name stays out of it — that's the deal.
          </p>
        </div>

        <.form for={@form} phx-change="validate" phx-submit="create" class="space-y-4">
          <.input field={@form[:handle]} label="Handle (login)" placeholder="lowercase_underscores" />
          <.input
            field={@form[:codename]}
            label="Codename (what the city calls you)"
            placeholder="The Midtown Ghost"
          />

          <div class="space-y-2">
            <div class="text-sm font-semibold">Your power</div>
            <div class="grid grid-cols-1 gap-2">
              <button
                :for={power <- @powers}
                type="button"
                phx-click="select_power"
                phx-value-slug={power.slug}
                class={[
                  "card card-border text-left p-3 cursor-pointer",
                  @selected_power && @selected_power.id == power.id && "border-primary bg-base-200"
                ]}
              >
                <div class="font-bold">{power.name}</div>
                <div class="text-sm opacity-70 italic">{power.tagline}</div>
                <div
                  :if={@selected_power && @selected_power.id == power.id}
                  class="mt-2 text-xs space-y-1"
                >
                  <div>{power.description}</div>
                  <div class="flex flex-wrap gap-1">
                    <span :for={ability <- power.abilities} class="badge badge-outline badge-sm">
                      {ability.name}
                    </span>
                  </div>
                </div>
              </button>
            </div>
          </div>

          <button class="btn btn-primary w-full" type="submit">Burn in</button>
        </.form>

        <div class="divider text-xs opacity-50">already burned in?</div>

        <form phx-submit="recover" class="space-y-2">
          <input
            name="handle"
            class="input input-sm w-full"
            placeholder="Your handle"
            autocomplete="username"
          />
          <input
            name="code"
            class="input input-sm w-full"
            placeholder="Recovery phrase (word-word-word)"
          />
          <button class="btn btn-outline btn-sm w-full" type="submit">Reconnect</button>
        </form>
      </div>
    </Layouts.app>
    """
  end
end
