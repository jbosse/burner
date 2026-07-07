defmodule Burner.CharactersTest do
  use Burner.DataCase, async: true

  alias Burner.Characters
  import Burner.Fixtures

  setup do
    world = world_fixture()
    {:ok, world: world, character: character_fixture(world.west)}
  end

  describe "create_character/1" do
    test "rejects duplicate handles", %{world: world, character: character} do
      assert {:error, changeset} =
               Characters.create_character(%{
                 handle: character.handle,
                 codename: "Someone Else",
                 power_id: character.power_id,
                 room_id: world.west.id
               })

      assert %{handle: ["has already been taken"]} = errors_on(changeset)
    end

    test "rejects handles with spaces", %{world: world, character: character} do
      assert {:error, changeset} =
               Characters.create_character(%{
                 handle: "bad handle",
                 codename: "Spacey",
                 power_id: character.power_id,
                 room_id: world.west.id
               })

      assert %{handle: [_]} = errors_on(changeset)
    end
  end

  describe "move/2" do
    test "moves through an exit and broadcasts to both rooms", %{world: world, character: character} do
      Phoenix.PubSub.subscribe(Burner.PubSub, Characters.room_topic(world.west.id))
      Phoenix.PubSub.subscribe(Burner.PubSub, Characters.room_topic(world.east.id))

      assert {:ok, moved} = Characters.move(character, "east")
      assert moved.room_id == world.east.id

      assert_receive {:character_left, %{id: id}, "heads east"} when id == character.id
      assert_receive {:character_entered, %{id: id}} when id == character.id
    end

    test "returns error when there is no exit", %{character: character} do
      assert {:error, :no_exit} = Characters.move(character, "north")
    end
  end

  describe "gain_xp/2" do
    test "levels up at 100 xp and raises max hp", %{character: character} do
      {character, leveled?} = Characters.gain_xp(character, 99)
      refute leveled?
      assert character.level == 1

      {character, leveled?} = Characters.gain_xp(character, 1)
      assert leveled?
      assert character.level == 2
      assert character.max_hp == 40
      assert character.hp == 40
    end
  end
end
