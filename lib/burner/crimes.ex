defmodule Burner.Crimes do
  @moduledoc """
  Street-level crimes: the solo/co-op combat content. Rows track persistent
  state; live encounters run in `Burner.Engine.Encounter` processes.
  """

  import Ecto.Query
  alias Burner.Repo
  alias Burner.Crimes.Crime
  alias Burner.Characters

  @templates [
    %{
      name: "Mugging in progress",
      description: "A thug has someone cornered against the scaffolding.",
      villain_name: "Street Thug",
      villain_hp: 15,
      villain_attack: 3,
      xp_reward: 15
    },
    %{
      name: "Smash-and-grab",
      description: "Two masked figures are prying open a storefront gate.",
      villain_name: "Burglar Crew",
      villain_hp: 25,
      villain_attack: 4,
      xp_reward: 25
    },
    %{
      name: "Armored car heist",
      description:
        "An armored car is on its side. Someone in powered armor is tearing the doors off.",
      villain_name: "Wrecker",
      villain_hp: 45,
      villain_attack: 7,
      xp_reward: 60
    },
    %{
      name: "Purse snatcher",
      description: "A blur of a man shoves through the crowd, bag in hand.",
      villain_name: "Snatcher",
      villain_hp: 10,
      villain_attack: 2,
      xp_reward: 10
    }
  ]

  def templates, do: @templates

  def get_crime(id), do: Repo.get(Crime, id)

  def active_crimes_in_room(room_id) do
    Repo.all(from c in Crime, where: c.room_id == ^room_id and c.status == "active")
  end

  def count_active do
    Repo.aggregate(from(c in Crime, where: c.status == "active"), :count)
  end

  def spawn_crime!(room_id, template) do
    crime =
      %Crime{}
      |> Crime.changeset(
        template
        |> Map.put(:room_id, room_id)
        |> Map.put(:villain_max_hp, template.villain_hp)
      )
      |> Repo.insert!()

    Characters.broadcast_room(room_id, {:crime_spawned, crime})
    crime
  end

  def resolve_crime!(crime, status) when status in ["resolved", "escaped"] do
    crime =
      crime
      |> Ecto.Changeset.change(status: status)
      |> Repo.update!()

    Characters.broadcast_room(crime.room_id, {:crime_ended, crime})
    crime
  end
end
