defmodule BurnerWeb.CityLive do
  use BurnerWeb, :live_view

  alias Burner.{Characters, Crimes, World}
  alias Burner.Engine.Encounter
  alias BurnerWeb.Presence

  @impl true
  def mount(_params, _session, socket) do
    character = socket.assigns.character

    socket =
      if connected?(socket) do
        Phoenix.PubSub.subscribe(Burner.PubSub, Characters.character_topic(character.id))
        enter_room(socket, character)
      else
        assign(socket, room: World.get_room!(character.room_id), occupants: [], crimes: [])
      end

    {:ok,
     assign(socket,
       encounter: nil,
       travel_options: nil,
       unread: false,
       aftermath: nil,
       voice_on: false
     )}
  end

  # -- Events --------------------------------------------------------------

  @impl true
  def handle_event("move", %{"direction" => direction}, socket) do
    if socket.assigns.encounter do
      {:noreply, put_flash(socket, :error, "You're in a fight. Finish it or flee.")}
    else
      case Characters.move(socket.assigns.character, direction) do
        {:ok, character} ->
          {:noreply,
           socket
           |> leave_room()
           |> assign(character: character, aftermath: nil)
           |> enter_room(character)}

        {:error, :no_exit} ->
          {:noreply, put_flash(socket, :error, "No way through there.")}
      end
    end
  end

  def handle_event("open_travel", %{"mode" => mode}, socket) do
    options =
      case mode do
        "subway" ->
          World.subway_stations() |> Enum.reject(&(&1.id == socket.assigns.room.id))

        "power" ->
          case travel_ability(socket.assigns.character) do
            %{effects: %{"travel" => "anywhere"}} ->
              World.list_rooms() |> Enum.filter(&(&1.kind in ["street", "poi"]))

            %{effects: %{"travel" => "street"}} ->
              World.list_rooms() |> Enum.filter(&(&1.kind == "street"))

            _ ->
              []
          end
          |> Enum.reject(&(&1.id == socket.assigns.room.id))
      end

    {:noreply,
     assign(socket, :travel_options, %{mode: mode, rooms: Enum.sort_by(options, & &1.name)})}
  end

  def handle_event("close_travel", _params, socket) do
    {:noreply, assign(socket, :travel_options, nil)}
  end

  def handle_event("travel", %{"room-id" => room_id}, socket) do
    verb =
      case socket.assigns.travel_options do
        %{mode: "power"} -> travel_ability(socket.assigns.character).verb
        _ -> "takes the train to"
      end

    {:ok, character} =
      Characters.relocate(socket.assigns.character, String.to_integer(room_id), verb)

    {:noreply,
     socket
     |> leave_room()
     |> assign(character: character, travel_options: nil, aftermath: nil)
     |> enter_room(character)}
  end

  def handle_event("join_fight", %{"crime-id" => crime_id}, socket) do
    crime_id = String.to_integer(crime_id)
    # Fresh read so accrued regen counts toward fight HP
    character = Characters.get_character!(socket.assigns.character.id)

    case Encounter.join(crime_id, character) do
      {:ok, summary} ->
        Phoenix.PubSub.subscribe(Burner.PubSub, Encounter.topic(crime_id))
        {:noreply, assign(socket, character: character, encounter: summary, aftermath: nil)}

      {:error, _} ->
        {:noreply, put_flash(socket, :error, "Too late — scene's gone cold.")}
    end
  end

  def handle_event("use_ability", %{"slug" => slug}, socket) do
    crime_id = socket.assigns.encounter.crime.id

    case Encounter.use_ability(crime_id, socket.assigns.character.id, slug) do
      {:ok, :victory} ->
        {:noreply, socket}

      {:ok, summary} ->
        {:noreply, assign(socket, :encounter, summary)}

      {:error, :already_acted} ->
        {:noreply, put_flash(socket, :error, "Wait for the next opening.")}

      {:error, _} ->
        {:noreply, assign(socket, :encounter, nil)}
    end
  end

  def handle_event("dismiss_aftermath", _params, socket) do
    {:noreply, assign(socket, :aftermath, nil)}
  end

  # -- Voice (WebRTC signaling; media is peer-to-peer) ----------------------

  def handle_event("voice_join", _params, socket) do
    socket = assign(socket, :voice_on, true)
    update_voice_presence(socket)
    {:noreply, push_voice_peers(socket)}
  end

  def handle_event("voice_leave", _params, socket) do
    socket = assign(socket, :voice_on, false)
    update_voice_presence(socket)
    {:noreply, push_event(socket, "voice:off", %{})}
  end

  def handle_event("voice_signal", %{"to" => to_id, "data" => data}, socket) do
    to_id = if is_binary(to_id), do: String.to_integer(to_id), else: to_id

    # Only relay to heroes actually in this room with voice on.
    if to_id in Enum.map(voice_peers(socket), & &1.id) do
      Characters.notify(
        to_id,
        {:voice_signal, socket.assigns.character.id, data}
      )
    end

    {:noreply, socket}
  end

  def handle_event("flee", _params, socket) do
    crime_id = socket.assigns.encounter.crime.id
    Encounter.leave(crime_id, socket.assigns.character.id)
    Phoenix.PubSub.unsubscribe(Burner.PubSub, Encounter.topic(crime_id))

    character = Characters.get_character!(socket.assigns.character.id)
    {:noreply, assign(socket, encounter: nil, character: character)}
  end

  # -- PubSub --------------------------------------------------------------

  @impl true
  def handle_info(%Phoenix.Socket.Broadcast{event: "presence_diff"}, socket) do
    {:noreply, socket |> assign_occupants() |> push_voice_peers()}
  end

  def handle_info({:voice_signal, from_id, data}, socket) do
    {:noreply, push_event(socket, "voice:signal", %{from: from_id, data: data})}
  end

  def handle_info({:character_entered, character}, socket) do
    {:noreply, maybe_note(socket, character, "#{character.codename} arrives.")}
  end

  def handle_info({:character_left, character, verb}, socket) do
    {:noreply, maybe_note(socket, character, "#{character.codename} #{verb}.")}
  end

  def handle_info({:crime_spawned, _crime}, socket) do
    {:noreply, assign_crimes(socket)}
  end

  def handle_info({:crime_ended, crime}, socket) do
    socket =
      if socket.assigns.encounter && socket.assigns.encounter.crime.id == crime.id do
        Phoenix.PubSub.unsubscribe(Burner.PubSub, Encounter.topic(crime.id))
        socket
      else
        socket
      end

    {:noreply, assign_crimes(socket)}
  end

  def handle_info({:encounter_update, summary}, socket) do
    {:noreply, assign(socket, :encounter, summary)}
  end

  def handle_info({:crime_victory, crime, character, leveled?}, socket) do
    aftermath = %{
      kind: :victory,
      title: "#{crime.villain_name} is down.",
      detail:
        if(leveled?,
          do:
            "#{crime.name} resolved. +#{crime.xp_reward} XP — LEVEL UP! You're level #{character.level}.",
          else: "#{crime.name} resolved. +#{crime.xp_reward} XP."
        )
    }

    {:noreply, assign(socket, character: character, encounter: nil, aftermath: aftermath)}
  end

  def handle_info({:knocked_out, crime}, socket) do
    character = Characters.get_character!(socket.assigns.character.id)

    aftermath = %{
      kind: :defeat,
      title: "You went down.",
      detail: "The #{crime.name} got the better of you. You wake up at the Safehouse, patched up."
    }

    {:noreply,
     socket
     |> leave_room()
     |> assign(character: character, encounter: nil, aftermath: aftermath)
     |> enter_room(character)}
  end

  def handle_info({:message_notification, thread, message}, socket) do
    {:noreply,
     socket
     |> assign(:unread, true)
     |> put_flash(
       :info,
       "📱 #{message.sender_name} (#{thread.subject}): #{String.slice(message.body, 0, 60)}"
     )}
  end

  def handle_info({:new_thread, _thread}, socket), do: {:noreply, assign(socket, :unread, true)}

  def handle_info(_other, socket), do: {:noreply, socket}

  # -- Helpers ---------------------------------------------------------------

  defp enter_room(socket, character) do
    topic = Characters.room_topic(character.room_id)
    Phoenix.PubSub.subscribe(Burner.PubSub, topic)

    {:ok, _} =
      Presence.track(self(), topic, character.id, %{
        id: character.id,
        codename: character.codename,
        power: character.power.name,
        voice: Map.get(socket.assigns, :voice_on, false)
      })

    socket
    |> assign(:room, World.get_room!(character.room_id))
    |> assign_occupants()
    |> assign_crimes()
    |> push_voice_peers()
  end

  defp leave_room(socket) do
    topic = Characters.room_topic(socket.assigns.character.room_id)
    Presence.untrack(self(), topic, socket.assigns.character.id)
    Phoenix.PubSub.unsubscribe(Burner.PubSub, topic)
    socket
  end

  defp assign_occupants(socket) do
    me = socket.assigns.character.id

    occupants =
      Characters.room_topic(socket.assigns.room.id)
      |> Presence.list()
      |> Enum.reject(fn {id, _} -> id == to_string(me) end)
      |> Enum.map(fn {_id, %{metas: [meta | _]}} -> meta end)

    assign(socket, :occupants, occupants)
  end

  defp assign_crimes(socket) do
    assign(socket, :crimes, Crimes.active_crimes_in_room(socket.assigns.room.id))
  end

  defp maybe_note(socket, character, note) do
    if character.id == socket.assigns.character.id do
      socket
    else
      socket |> assign_occupants() |> put_flash(:info, note)
    end
  end

  defp update_voice_presence(socket) do
    character = socket.assigns.character
    topic = Characters.room_topic(character.room_id)

    {:ok, _} =
      Presence.update(self(), topic, character.id, %{
        id: character.id,
        codename: character.codename,
        power: character.power.name,
        voice: socket.assigns.voice_on
      })
  end

  defp voice_peers(socket) do
    socket.assigns.occupants |> Enum.filter(& &1[:voice])
  end

  # Tells the client hook who to hold peer connections with. The hook
  # diffs against its current set: new peers get connections (initiated by
  # the lower character id), vanished peers get torn down.
  defp push_voice_peers(socket) do
    if socket.assigns[:voice_on] do
      peers = voice_peers(socket) |> Enum.map(&%{id: &1.id, codename: &1.codename})
      push_event(socket, "voice:peers", %{peers: peers})
    else
      socket
    end
  end

  defp travel_ability(character) do
    Enum.find(character.power.abilities, fn a ->
      a.category == "traversal" and a.effects["travel"] in ["anywhere", "street"]
    end)
  end

  defp direction_label("north"), do: "⬆ North"
  defp direction_label("south"), do: "⬇ South"
  defp direction_label("east"), do: "➡ East"
  defp direction_label("west"), do: "⬅ West"
  defp direction_label("in"), do: "Enter"
  defp direction_label("out"), do: "Exit"
  defp direction_label("down"), do: "Subway ↓"
  defp direction_label("up"), do: "Street ↑"

  # -- Render ----------------------------------------------------------------

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash} character={@character} active_tab={:city} unread={@unread}>
      <div class="space-y-1">
        <h1 class="text-xl font-bold">{@room.name}</h1>
        <p class="opacity-70 text-sm">{@room.description}</p>
      </div>

      <%!-- Combat aftermath, in the main flow where the fight was --%>
      <div
        :if={@aftermath}
        class={[
          "card card-border p-3 space-y-1",
          @aftermath.kind == :victory && "border-success bg-success/10",
          @aftermath.kind == :defeat && "border-error bg-error/10"
        ]}
      >
        <div class="flex justify-between items-center">
          <span class={[
            "font-bold",
            @aftermath.kind == :victory && "text-success",
            @aftermath.kind == :defeat && "text-error"
          ]}>
            {if @aftermath.kind == :victory, do: "✅", else: "💥"} {@aftermath.title}
          </span>
          <button class="btn btn-ghost btn-xs" phx-click="dismiss_aftermath">✕</button>
        </div>
        <div class="text-sm opacity-80">{@aftermath.detail}</div>
      </div>

      <div :if={@occupants != []} class="text-sm">
        <span class="opacity-60">Also here:</span>
        <span :for={occupant <- @occupants} class="badge badge-ghost badge-sm mr-1">
          <span :if={occupant[:voice]}>🎙</span> {occupant.codename}
        </span>
      </div>

      <%!-- Proximity voice: hear everyone in this room --%>
      <div
        id="voice-chat"
        phx-hook="VoiceChat"
        data-my-id={@character.id}
        class="flex items-center gap-2 flex-wrap"
      >
        <button :if={!@voice_on} class="btn btn-outline btn-xs" phx-click="voice_join">
          🎙 Join voice
        </button>
        <button :if={@voice_on} class="btn btn-error btn-xs" phx-click="voice_leave">
          Leave voice
        </button>
        <div id="voice-client" phx-update="ignore" class="flex items-center gap-2">
          <button id="voice-mute" class="btn btn-warning btn-xs hidden">Unmute</button>
          <span id="voice-status" class="text-xs opacity-60"></span>
          <div id="voice-audio" class="hidden"></div>
        </div>
      </div>

      <%!-- Active crimes --%>
      <div :for={crime <- @crimes} class="card card-border border-error/50 bg-error/5 p-3 space-y-1">
        <div class="font-bold text-error">🚨 {crime.name}</div>
        <div class="text-sm opacity-70">{crime.description}</div>
        <button
          :if={!@encounter}
          class="btn btn-error btn-sm w-fit"
          phx-click="join_fight"
          phx-value-crime-id={crime.id}
        >
          Intervene
        </button>
      </div>

      <%!-- Live encounter panel --%>
      <div :if={@encounter} class="card card-border border-warning bg-base-200 p-3 space-y-2">
        <div class="flex justify-between items-center">
          <span class="font-bold">{@encounter.crime.villain_name}</span>
          <span :if={@encounter.villain_stunned} class="badge badge-warning badge-sm">stunned</span>
        </div>
        <progress
          class="progress progress-warning"
          value={@encounter.villain_hp}
          max={@encounter.villain_max_hp}
        />

        <div class="text-xs space-y-0.5 max-h-28 overflow-y-auto font-mono">
          <div :for={line <- Enum.reverse(@encounter.log)}>{line}</div>
        </div>

        <div class="flex flex-wrap gap-2">
          <button
            :for={ability <- Enum.filter(@character.power.abilities, &(&1.category == "combat"))}
            class="btn btn-warning btn-sm"
            disabled={MapSet.member?(@encounter.acted, @character.id)}
            phx-click="use_ability"
            phx-value-slug={ability.slug}
          >
            {ability.name}
          </button>
          <button class="btn btn-ghost btn-sm" phx-click="flee">Flee</button>
        </div>

        <div class="text-xs opacity-60">
          <span :for={{_id, fighter} <- @encounter.fighters} class="mr-3">
            {fighter.codename} {fighter.hp}/{fighter.max_hp}
          </span>
        </div>
      </div>

      <%!-- Movement --%>
      <div :if={!@encounter} class="space-y-2">
        <div class="flex flex-wrap gap-2">
          <button
            :for={room_exit <- Enum.sort_by(@room.exits, & &1.direction)}
            class="btn btn-outline btn-sm"
            phx-click="move"
            phx-value-direction={room_exit.direction}
          >
            {direction_label(room_exit.direction)}
            <span class="opacity-60 text-xs">{room_exit.to_room.name}</span>
          </button>
        </div>

        <div class="flex gap-2">
          <button
            :if={@room.kind == "subway"}
            class="btn btn-accent btn-sm"
            phx-click="open_travel"
            phx-value-mode="subway"
          >
            🚇 Ride the train
          </button>
          <button
            :if={travel_ability(@character)}
            class="btn btn-accent btn-sm"
            phx-click="open_travel"
            phx-value-mode="power"
          >
            ⚡ {travel_ability(@character).name}
          </button>
        </div>
      </div>

      <%!-- Travel destination picker --%>
      <div :if={@travel_options} class="card card-border p-3 space-y-2">
        <div class="flex justify-between items-center">
          <span class="font-bold text-sm">Where to?</span>
          <button class="btn btn-ghost btn-xs" phx-click="close_travel">✕</button>
        </div>
        <div class="max-h-48 overflow-y-auto space-y-1">
          <button
            :for={room <- @travel_options.rooms}
            class="btn btn-ghost btn-sm w-full justify-start"
            phx-click="travel"
            phx-value-room-id={room.id}
          >
            {room.name}
          </button>
        </div>
      </div>
    </Layouts.app>
    """
  end
end
