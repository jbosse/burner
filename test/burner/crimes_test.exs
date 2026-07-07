defmodule Burner.CrimesTest do
  use Burner.DataCase, async: true

  alias Burner.{Crimes, Characters}
  import Burner.Fixtures

  setup do
    {:ok, world: world_fixture()}
  end

  test "spawn_crime! broadcasts to the room", %{world: world} do
    Phoenix.PubSub.subscribe(Burner.PubSub, Characters.room_topic(world.west.id))

    crime = crime_fixture(world.west)

    assert crime.status == "active"
    assert crime.villain_max_hp == crime.villain_hp
    assert_receive {:crime_spawned, %{id: id}} when id == crime.id
  end

  test "active_crimes_in_room only returns active crimes", %{world: world} do
    crime = crime_fixture(world.west)
    _elsewhere = crime_fixture(world.east)

    assert [%{id: id}] = Crimes.active_crimes_in_room(world.west.id)
    assert id == crime.id

    Crimes.resolve_crime!(crime, "resolved")
    assert Crimes.active_crimes_in_room(world.west.id) == []
  end

  test "resolve_crime! broadcasts crime_ended", %{world: world} do
    crime = crime_fixture(world.west)
    Phoenix.PubSub.subscribe(Burner.PubSub, Characters.room_topic(world.west.id))

    Crimes.resolve_crime!(crime, "escaped")

    assert_receive {:crime_ended, %{status: "escaped"}}
  end
end
