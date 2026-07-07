defmodule Burner.WorldTest do
  use Burner.DataCase, async: true

  alias Burner.World
  import Burner.Fixtures

  setup do
    {:ok, world: world_fixture()}
  end

  test "rooms link two ways with opposite directions", %{world: world} do
    west = World.get_room!(world.west.id)
    east = World.get_room!(world.east.id)

    assert World.exit_in_direction(west, "east").to_room_id == east.id
    assert World.exit_in_direction(east, "west").to_room_id == west.id
  end

  test "exit_in_direction returns nil when there is no exit", %{world: world} do
    west = World.get_room!(world.west.id)
    assert World.exit_in_direction(west, "north") == nil
  end

  test "subway_stations lists only subway rooms", %{world: world} do
    assert [station] = World.subway_stations()
    assert station.id == world.subway.id
  end

  test "street_room_ids excludes POIs, safehouses, and subways", %{world: world} do
    ids = World.street_room_ids()
    assert Enum.sort(ids) == Enum.sort([world.west.id, world.east.id])
  end
end
