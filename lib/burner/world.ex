defmodule Burner.World do
  @moduledoc """
  The city: rooms, exits, and movement.

  Rooms form a graph. Street rooms sit on a grid (x = avenue axis, y = street
  axis); POIs hang off streets; subway stations form the fast-travel network.
  """

  import Ecto.Query
  alias Burner.Repo
  alias Burner.World.{Room, RoomExit}

  def get_room!(id), do: Repo.get!(Room, id) |> Repo.preload(exits: :to_room)

  def get_room_by_slug!(slug),
    do: Repo.get_by!(Room, slug: slug) |> Repo.preload(exits: :to_room)

  def list_rooms, do: Repo.all(Room)

  def subway_stations do
    Repo.all(from r in Room, where: r.kind == "subway", order_by: r.name)
  end

  def street_room_ids do
    Repo.all(from r in Room, where: r.kind == "street", select: r.id)
  end

  def create_room!(attrs) do
    %Room{} |> Room.changeset(attrs) |> Repo.insert!()
  end

  @doc "Creates a one-way exit. Call twice (or use link_rooms!/3) for two-way."
  def create_exit!(from_id, to_id, direction) do
    %RoomExit{}
    |> RoomExit.changeset(%{from_room_id: from_id, to_room_id: to_id, direction: direction})
    |> Repo.insert!()
  end

  @opposites %{
    "north" => "south",
    "south" => "north",
    "east" => "west",
    "west" => "east",
    "in" => "out",
    "out" => "in",
    "down" => "up",
    "up" => "down"
  }

  def link_rooms!(from_id, to_id, direction) do
    create_exit!(from_id, to_id, direction)
    create_exit!(to_id, from_id, Map.fetch!(@opposites, direction))
  end

  def exit_in_direction(%Room{exits: exits}, direction) do
    Enum.find(exits, &(&1.direction == direction))
  end
end
