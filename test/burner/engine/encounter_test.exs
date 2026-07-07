defmodule Burner.Engine.EncounterTest do
  # Encounter processes outlive the test process's sandbox ownership, so we
  # run in shared mode and not async.
  use Burner.DataCase, async: false

  alias Burner.Engine.Encounter
  alias Burner.{Crimes, Characters}
  import Burner.Fixtures

  setup do
    Ecto.Adapters.SQL.Sandbox.mode(Burner.Repo, {:shared, self()})

    world = world_fixture()
    power = power_fixture()
    character = character_fixture(world.west, power)
    crime = crime_fixture(world.west, %{villain_hp: 10})

    on_exit(fn ->
      DynamicSupervisor.which_children(Burner.Engine.EncounterSupervisor)
      |> Enum.each(fn {_, pid, _, _} ->
        DynamicSupervisor.terminate_child(Burner.Engine.EncounterSupervisor, pid)
      end)
    end)

    {:ok, world: world, power: power, character: character, crime: crime}
  end

  test "joining an encounter announces the fighter", %{crime: crime, character: character} do
    assert {:ok, summary} = Encounter.join(crime.id, character)
    assert summary.fighters[character.id].codename == character.codename
    assert summary.villain_hp == 10
  end

  test "cannot act twice in one round", %{crime: crime, character: character} do
    {:ok, _} = Encounter.join(crime.id, character)

    # stun-slam does 1 damage, leaving the villain alive for the second attempt
    assert {:ok, _} = Encounter.use_ability(crime.id, character.id, "stun-slam")
    assert {:error, :already_acted} = Encounter.use_ability(crime.id, character.id, "stun-slam")
  end

  test "only combat abilities are usable", %{crime: crime, character: character} do
    {:ok, _} = Encounter.join(crime.id, character)
    assert {:error, :unknown_ability} = Encounter.use_ability(crime.id, character.id, "leap")
  end

  test "defeating the villain resolves the crime and awards xp", %{
    crime: crime,
    character: character
  } do
    Phoenix.PubSub.subscribe(Burner.PubSub, Characters.character_topic(character.id))

    {:ok, _} = Encounter.join(crime.id, character)
    # smash does 10 damage at level 1 — exactly the villain's hp
    assert {:ok, :victory} = Encounter.use_ability(crime.id, character.id, "smash")

    assert Crimes.get_crime(crime.id).status == "resolved"
    assert_receive {:crime_victory, _crime, updated, _leveled}
    assert updated.xp == crime.xp_reward
  end

  test "encounter broadcasts state updates", %{crime: crime, character: character} do
    Phoenix.PubSub.subscribe(Burner.PubSub, Encounter.topic(crime.id))

    {:ok, _} = Encounter.join(crime.id, character)

    assert_receive {:encounter_update, %{villain_hp: 10}}
  end

  test "cannot join an already-resolved crime", %{crime: crime, character: character} do
    Crimes.resolve_crime!(crime, "resolved")
    assert {:error, _} = Encounter.join(crime.id, character)
  end
end
