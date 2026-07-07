defmodule Burner.Engine.CrimeSpawner do
  @moduledoc """
  Periodically spawns crimes into random street rooms and announces them on
  the police scanner. Keeps a cap on simultaneous active crimes so the
  neighborhood feels troubled, not apocalyptic.
  """

  use GenServer
  require Logger

  alias Burner.{Crimes, Messaging, World}

  @interval :timer.seconds(45)
  @max_active 6

  def start_link(opts) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc "Force a spawn immediately (useful for dev/testing)."
  def spawn_now, do: GenServer.cast(__MODULE__, :spawn)

  @impl true
  def init(opts) do
    unless opts[:disabled], do: schedule()
    {:ok, %{}}
  end

  @impl true
  def handle_cast(:spawn, state) do
    spawn_crime()
    {:noreply, state}
  end

  @impl true
  def handle_info(:tick, state) do
    spawn_crime()
    schedule()
    {:noreply, state}
  end

  defp schedule, do: Process.send_after(self(), :tick, @interval)

  defp spawn_crime do
    with true <- Crimes.count_active() < @max_active,
         [_ | _] = room_ids <- World.street_room_ids() do
      room_id = Enum.random(room_ids)
      room = World.get_room!(room_id)
      template = weighted_template()
      crime = Crimes.spawn_crime!(room_id, template)

      Messaging.scanner_post("#{crime.name} reported at #{room.name}. Units requested.")
    end
  rescue
    e -> Logger.warning("crime spawn failed: #{Exception.message(e)}")
  end

  # Small crimes are common; the big heist is rare.
  defp weighted_template do
    Crimes.templates()
    |> Enum.flat_map(fn t ->
      weight = if t.villain_hp >= 40, do: 1, else: 3
      List.duplicate(t, weight)
    end)
    |> Enum.random()
  end
end
