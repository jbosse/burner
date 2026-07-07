defmodule Burner.Characters do
  @moduledoc """
  Player characters. One power per character; progression deepens it.
  Movement broadcasts room enter/leave events over PubSub.
  """

  import Ecto.Query
  alias Burner.Repo
  alias Burner.Characters.Character
  alias Burner.World

  @preloads [:room, power: :abilities]

  # HP regenerates lazily: computed from hp_updated_at on read, never ticked.
  # Works identically for offline characters and costs no processes.
  @ambient_regen_seconds 60
  @safehouse_regen_seconds 5

  def get_character(nil), do: nil

  def get_character(id) do
    case Repo.get(Character, id) do
      nil -> nil
      character -> character |> Repo.preload(@preloads) |> apply_regen()
    end
  end

  def get_character!(id) do
    Repo.get!(Character, id) |> Repo.preload(@preloads) |> apply_regen()
  end

  @doc """
  Returns the character with HP topped up for time elapsed since the last
  HP write: 1 HP per minute on the street, 1 per 5 seconds at a safehouse.
  In-memory only — the stored row is untouched, so the computation is
  idempotent. Persist via set_hp/2 when an authoritative value is needed.
  """
  def apply_regen(%Character{hp_updated_at: nil} = character), do: character

  def apply_regen(%Character{} = character) do
    rate =
      case character.room do
        %{kind: "safehouse"} -> @safehouse_regen_seconds
        _ -> @ambient_regen_seconds
      end

    elapsed = DateTime.diff(DateTime.utc_now(), character.hp_updated_at)
    gained = div(max(elapsed, 0), rate)

    # Advance the in-memory clock by the time consumed, so applying regen
    # again to this struct (e.g. on room change) never double-counts.
    %{
      character
      | hp: min(character.hp + gained, character.max_hp),
        hp_updated_at: DateTime.add(character.hp_updated_at, gained * rate)
    }
  end

  def create_character(attrs) do
    %Character{}
    |> Character.changeset(attrs)
    |> Repo.insert()
    |> case do
      {:ok, character} -> {:ok, Repo.preload(character, @preloads)}
      error -> error
    end
  end

  def change_character(character \\ %Character{}, attrs \\ %{}) do
    Character.changeset(character, attrs)
  end

  def characters_in_room(room_id) do
    Repo.all(
      from c in Character, where: c.room_id == ^room_id, preload: [power: :abilities]
    )
  end

  @doc "Moves a character through an exit direction. Returns {:ok, character} with new room."
  def move(character, direction) do
    room = World.get_room!(character.room_id)

    case World.exit_in_direction(room, direction) do
      nil ->
        {:error, :no_exit}

      room_exit ->
        relocate(character, room_exit.to_room_id, "heads #{direction}")
    end
  end

  @doc "Direct travel (subway, travel powers). Broadcasts with the given flavor verb."
  def relocate(character, to_room_id, verb \\ "arrives") do
    from_room_id = character.room_id

    # Settle regen accrued in the old room before the rate changes.
    character = apply_regen(character)

    character =
      character
      |> Ecto.Changeset.change(room_id: to_room_id)
      # force: the struct may already carry regenerated values that differ
      # from the row, which plain change/2 would treat as "no change"
      |> Ecto.Changeset.force_change(:hp, character.hp)
      |> Ecto.Changeset.force_change(:hp_updated_at, DateTime.utc_now(:second))
      |> Repo.update!()
      |> Repo.preload(@preloads, force: true)

    broadcast_room(from_room_id, {:character_left, character, verb})
    broadcast_room(to_room_id, {:character_entered, character})
    {:ok, character}
  end

  def gain_xp(character, amount) do
    xp = character.xp + amount
    level = div(xp, 100) + 1
    leveled? = level > character.level

    character =
      character
      |> Ecto.Changeset.change(
        xp: xp,
        level: level,
        max_hp: 30 + (level - 1) * 10,
        hp: if(leveled?, do: 30 + (level - 1) * 10, else: character.hp),
        hp_updated_at: DateTime.utc_now(:second)
      )
      |> Repo.update!()
      |> Repo.preload(@preloads, force: true)

    {character, leveled?}
  end

  def set_hp(character, hp) do
    character
    |> Ecto.Changeset.change(hp: max(hp, 0), hp_updated_at: DateTime.utc_now(:second))
    |> Repo.update!()
    |> Repo.preload(@preloads, force: true)
  end

  def room_topic(room_id), do: "room:#{room_id}"
  def character_topic(character_id), do: "character:#{character_id}"

  def broadcast_room(room_id, event) do
    Phoenix.PubSub.broadcast(Burner.PubSub, room_topic(room_id), event)
  end

  def notify(character_id, event) do
    Phoenix.PubSub.broadcast(Burner.PubSub, character_topic(character_id), event)
  end
end
