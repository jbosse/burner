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

  def get_character(nil), do: nil

  def get_character(id) do
    case Repo.get(Character, id) do
      nil -> nil
      character -> Repo.preload(character, @preloads)
    end
  end

  def get_character!(id), do: Repo.get!(Character, id) |> Repo.preload(@preloads)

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

    character =
      character
      |> Ecto.Changeset.change(room_id: to_room_id)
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
        hp: if(leveled?, do: 30 + (level - 1) * 10, else: character.hp)
      )
      |> Repo.update!()
      |> Repo.preload(@preloads, force: true)

    {character, leveled?}
  end

  def set_hp(character, hp) do
    character
    |> Ecto.Changeset.change(hp: max(hp, 0))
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
