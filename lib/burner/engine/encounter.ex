defmodule Burner.Engine.Encounter do
  @moduledoc """
  A live combat encounter against a crime's villain. One process per active
  fight, registered by crime id. Rounds tick every few seconds: players act
  by tapping abilities (once per round); the villain hits back on the tick.

  NPCs and players share the same action vocabulary — an AI agent could join
  a fight through this exact interface later.
  """

  use GenServer, restart: :transient

  alias Burner.{Characters, Crimes, Messaging}

  @round_ms 4_000

  # -- Client API --------------------------------------------------------

  def join(crime_id, character) do
    with {:ok, pid} <- ensure_started(crime_id) do
      GenServer.call(pid, {:join, character})
    end
  end

  def leave(crime_id, character_id) do
    with {:ok, pid} <- lookup(crime_id), do: GenServer.call(pid, {:leave, character_id})
  end

  def use_ability(crime_id, character_id, ability_slug) do
    with {:ok, pid} <- lookup(crime_id) do
      GenServer.call(pid, {:use_ability, character_id, ability_slug})
    end
  end

  def get_state(crime_id) do
    with {:ok, pid} <- lookup(crime_id), do: {:ok, GenServer.call(pid, :get_state)}
  end

  def topic(crime_id), do: "encounter:#{crime_id}"

  defp via(crime_id), do: {:via, Registry, {Burner.Engine.Registry, {:encounter, crime_id}}}

  defp lookup(crime_id) do
    case Registry.lookup(Burner.Engine.Registry, {:encounter, crime_id}) do
      [{pid, _}] -> {:ok, pid}
      [] -> {:error, :not_found}
    end
  end

  defp ensure_started(crime_id) do
    case DynamicSupervisor.start_child(
           Burner.Engine.EncounterSupervisor,
           {__MODULE__, crime_id}
         ) do
      {:ok, pid} -> {:ok, pid}
      {:error, {:already_started, pid}} -> {:ok, pid}
      error -> error
    end
  end

  def start_link(crime_id) do
    GenServer.start_link(__MODULE__, crime_id, name: via(crime_id))
  end

  # -- Server ------------------------------------------------------------

  @impl true
  def init(crime_id) do
    case Crimes.get_crime(crime_id) do
      %{status: "active"} = crime ->
        Process.send_after(self(), :round, @round_ms)

        {:ok,
         %{
           crime: crime,
           villain_hp: crime.villain_hp,
           villain_stunned: false,
           fighters: %{},
           acted: MapSet.new(),
           log: ["#{crime.villain_name} sneers. \"You're kidding, right?\""]
         }}

      _ ->
        {:stop, :crime_not_active}
    end
  end

  @impl true
  def handle_call({:join, character}, _from, state) do
    fighter = %{character: character, hp: character.hp}
    state = put_in(state.fighters[character.id], fighter)
    state = add_log(state, "#{character.codename} joins the fight!")
    broadcast(state)
    {:reply, {:ok, summary(state)}, state}
  end

  def handle_call({:leave, character_id}, _from, state) do
    state = flush_hp(state, character_id)
    state = update_in(state.fighters, &Map.delete(&1, character_id))
    broadcast(state)
    maybe_idle_stop(state)
  end

  def handle_call({:use_ability, character_id, ability_slug}, _from, state) do
    cond do
      MapSet.member?(state.acted, character_id) ->
        {:reply, {:error, :already_acted}, state}

      not Map.has_key?(state.fighters, character_id) ->
        {:reply, {:error, :not_in_fight}, state}

      true ->
        fighter = state.fighters[character_id]
        ability = find_ability(fighter.character, ability_slug)

        if ability do
          state = apply_ability(state, fighter, ability)
          state = update_in(state.acted, &MapSet.put(&1, character_id))
          broadcast(state)

          if state.villain_hp <= 0 do
            {:stop, :normal, {:ok, :victory}, finish_victory(state)}
          else
            {:reply, {:ok, summary(state)}, state}
          end
        else
          {:reply, {:error, :unknown_ability}, state}
        end
    end
  end

  def handle_call(:get_state, _from, state), do: {:reply, summary(state), state}

  @impl true
  def handle_info(:round, state) do
    state =
      if state.villain_stunned do
        state
        |> Map.put(:villain_stunned, false)
        |> add_log("#{state.crime.villain_name} shakes off the daze.")
      else
        villain_attack(state)
      end

    state = %{state | acted: MapSet.new()}
    broadcast(state)

    if map_size(state.fighters) == 0 do
      # Nobody left standing or everyone bailed; villain slips away eventually.
      Crimes.resolve_crime!(state.crime, "escaped")
      Messaging.scanner_post("#{state.crime.villain_name} has fled the scene at large.")
      {:stop, :normal, state}
    else
      Process.send_after(self(), :round, @round_ms)
      {:noreply, state}
    end
  end

  # -- Combat mechanics ---------------------------------------------------

  defp apply_ability(state, fighter, ability) do
    effects = ability.effects
    level = fighter.character.level
    damage = trunc((effects["damage"] || 0) * (1 + (level - 1) * 0.25))

    state =
      if damage > 0 do
        add_log(
          %{state | villain_hp: state.villain_hp - damage},
          "#{fighter.character.codename} #{ability.verb} #{state.crime.villain_name} for #{damage}!"
        )
      else
        add_log(state, "#{fighter.character.codename} uses #{ability.name}.")
      end

    state =
      if effects["stun"] && :rand.uniform() < effects["stun"] do
        add_log(%{state | villain_stunned: true}, "#{state.crime.villain_name} is stunned!")
      else
        state
      end

    if heal = effects["heal"] do
      update_fighter_hp(state, fighter.character.id, heal)
    else
      state
    end
  end

  defp villain_attack(state) do
    case Enum.take_random(state.fighters, 1) do
      [] ->
        state

      [{id, fighter}] ->
        damage = state.crime.villain_attack + :rand.uniform(3) - 1
        state = update_fighter_hp(state, id, -damage)

        state =
          add_log(
            state,
            "#{state.crime.villain_name} hits #{fighter.character.codename} for #{damage}!"
          )

        knock_out_if_down(state, id)
    end
  end

  defp update_fighter_hp(state, character_id, delta) do
    update_in(state.fighters[character_id], fn f ->
      %{f | hp: min(f.hp + delta, f.character.max_hp)}
    end)
  end

  defp knock_out_if_down(state, character_id) do
    fighter = state.fighters[character_id]

    if fighter.hp <= 0 do
      character = Characters.set_hp(fighter.character, fighter.character.max_hp)
      {:ok, _} = Characters.relocate(character, safehouse_id(), "is carried off")
      Characters.notify(character_id, {:knocked_out, state.crime})

      state
      |> update_in([:fighters], &Map.delete(&1, character_id))
      |> add_log("#{fighter.character.codename} is down! EMS pulls them out.")
    else
      state
    end
  end

  defp finish_victory(state) do
    Crimes.resolve_crime!(state.crime, "resolved")

    codenames = Enum.map(state.fighters, fn {_, f} -> f.character.codename end)

    Messaging.scanner_post(
      "#{state.crime.name} at scene resolved. Credit: #{Enum.join(codenames, ", ")}."
    )

    for {id, fighter} <- state.fighters do
      character = Characters.set_hp(fighter.character, fighter.hp)
      {character, leveled?} = Characters.gain_xp(character, state.crime.xp_reward)
      Characters.notify(id, {:crime_victory, state.crime, character, leveled?})
    end

    state = add_log(state, "#{state.crime.villain_name} goes down! NYPD is en route for pickup.")
    broadcast(%{state | villain_hp: 0})
    state
  end

  defp maybe_idle_stop(state) do
    if map_size(state.fighters) == 0 do
      {:stop, :normal, :ok, state}
    else
      {:reply, :ok, state}
    end
  end

  defp flush_hp(state, character_id) do
    case state.fighters[character_id] do
      nil -> state
      fighter -> tap(state, fn _ -> Characters.set_hp(fighter.character, max(fighter.hp, 1)) end)
    end
  end

  defp find_ability(character, slug) do
    Enum.find(character.power.abilities, &(&1.slug == slug and &1.category == "combat"))
  end

  defp add_log(state, line), do: update_in(state.log, &Enum.take([line | &1], 12))

  defp summary(state) do
    %{
      crime: state.crime,
      villain_hp: max(state.villain_hp, 0),
      villain_max_hp: state.crime.villain_max_hp,
      villain_stunned: state.villain_stunned,
      fighters:
        Map.new(state.fighters, fn {id, f} ->
          {id, %{codename: f.character.codename, hp: f.hp, max_hp: f.character.max_hp}}
        end),
      acted: state.acted,
      log: state.log
    }
  end

  defp broadcast(state) do
    Phoenix.PubSub.broadcast(
      Burner.PubSub,
      topic(state.crime.id),
      {:encounter_update, summary(state)}
    )
  end

  defp safehouse_id do
    Burner.World.get_room_by_slug!("safehouse").id
  end
end
