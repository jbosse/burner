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
    test "moves through an exit and broadcasts to both rooms", %{
      world: world,
      character: character
    } do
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

  describe "recovery" do
    test "recovers a character by handle and code", %{world: world, character: character} do
      {:ok, fresh, code} =
        Characters.create_character(%{
          handle: "recoverme",
          codename: "The Recoverable",
          power_id: character.power_id,
          room_id: world.west.id
        })

      assert {:ok, found} = Characters.recover("recoverme", code)
      assert found.id == fresh.id

      # tolerant of case and spacing
      assert {:ok, _} = Characters.recover(" recoverme ", String.upcase(code))
    end

    test "rejects wrong codes and unknown handles", %{world: world, character: character} do
      {:ok, _fresh, _code} =
        Characters.create_character(%{
          handle: "recoverme2",
          codename: "The Unrecoverable",
          power_id: character.power_id,
          room_id: world.west.id
        })

      assert :error = Characters.recover("recoverme2", "wrong-wrong-wrong")
      assert :error = Characters.recover("nobody", "static-ember-ghost")
    end
  end

  describe "hp regeneration" do
    defp wound(character, hp, seconds_ago) do
      character
      |> Ecto.Changeset.change(
        hp: hp,
        hp_updated_at: DateTime.add(DateTime.utc_now(:second), -seconds_ago)
      )
      |> Burner.Repo.update!()
    end

    test "regenerates 1 HP per minute on the street", %{character: character} do
      wound(character, 10, 5 * 60)
      assert Characters.get_character!(character.id).hp == 15
    end

    test "caps at max hp", %{character: character} do
      wound(character, 10, 60 * 60 * 24)
      assert Characters.get_character!(character.id).hp == character.max_hp
    end

    test "regenerates 1 HP per 5 seconds at the safehouse", %{world: world, character: character} do
      {:ok, character} = Characters.relocate(character, world.safehouse.id)
      wound(character, 10, 50)
      assert Characters.get_character!(character.id).hp == 20
    end

    test "regen is idempotent — reading twice doesn't double-heal", %{character: character} do
      wound(character, 10, 5 * 60)
      assert Characters.get_character!(character.id).hp == 15
      assert Characters.get_character!(character.id).hp == 15
    end

    test "moving rooms settles accrued regen into the row", %{world: world, character: character} do
      wound(character, 10, 5 * 60)
      character = Characters.get_character!(character.id)

      {:ok, moved} = Characters.move(character, "east")
      assert moved.hp == 15

      # stored value is now authoritative at 15
      assert Burner.Repo.get!(Burner.Characters.Character, character.id).hp == 15
    end

    test "set_hp resets the regen clock", %{character: character} do
      character = Characters.set_hp(character, 5)
      assert Characters.get_character!(character.id).hp == 5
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
