defmodule Burner.Fixtures do
  @moduledoc "Test data builders: a tiny two-block world, a power, characters, crimes."

  alias Burner.{World, Powers, Characters, Crimes}

  @doc """
  A minimal world: two street corners linked east/west, a safehouse off the
  west corner (slug \"safehouse\" — the engine's respawn point), and a subway.
  """
  def world_fixture do
    west =
      World.create_room!(%{
        slug: "test-west",
        name: "6th Ave & 42nd St",
        description: "A test corner.",
        kind: "street",
        x: 1,
        y: 2
      })

    east =
      World.create_room!(%{
        slug: "test-east",
        name: "5th Ave & 42nd St",
        description: "Another test corner.",
        kind: "street",
        x: 0,
        y: 2
      })

    safehouse =
      World.create_room!(%{
        slug: "safehouse",
        name: "The Safehouse",
        description: "Couches.",
        kind: "safehouse",
        x: 1,
        y: 2
      })

    subway =
      World.create_room!(%{
        slug: "test-subway",
        name: "Test Station",
        description: "Trains.",
        kind: "subway",
        x: 0,
        y: 2
      })

    World.link_rooms!(west.id, east.id, "east")
    World.link_rooms!(west.id, safehouse.id, "in")
    World.link_rooms!(east.id, subway.id, "down")

    %{west: west, east: east, safehouse: safehouse, subway: subway}
  end

  def power_fixture(attrs \\ %{}) do
    slug = attrs[:slug] || "test-strength-#{System.unique_integer([:positive])}"

    Powers.create_power!(
      %{
        slug: slug,
        name: attrs[:name] || "Test Strength",
        tagline: "Strong.",
        description: "Very strong."
      },
      [
        %{
          slug: "smash",
          name: "Smash",
          category: "combat",
          verb: "smashes",
          effects: %{"damage" => 10}
        },
        %{
          slug: "stun-slam",
          name: "Stun Slam",
          category: "combat",
          verb: "slams",
          effects: %{"damage" => 1, "stun" => 1.0}
        },
        %{
          slug: "leap",
          name: "Leap",
          category: "traversal",
          verb: "leaps to",
          effects: %{"travel" => "street"}
        }
      ]
    )
  end

  def character_fixture(room, power \\ nil, attrs \\ %{}) do
    power = power || power_fixture()
    n = System.unique_integer([:positive])

    {:ok, character, _recovery_code} =
      Characters.create_character(%{
        handle: attrs[:handle] || "hero#{n}",
        codename: attrs[:codename] || "Test Hero #{n}",
        power_id: power.id,
        room_id: room.id
      })

    character
  end

  def crime_fixture(room, attrs \\ %{}) do
    template =
      Map.merge(
        %{
          name: "Test Mugging",
          description: "A test crime.",
          villain_name: "Test Thug",
          villain_hp: 10,
          villain_attack: 3,
          xp_reward: 15
        },
        attrs
      )

    Crimes.spawn_crime!(room.id, template)
  end
end
