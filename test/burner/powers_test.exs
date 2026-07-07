defmodule Burner.PowersTest do
  use Burner.DataCase, async: true

  alias Burner.Powers
  import Burner.Fixtures

  test "create_power!/2 creates the power with its ability bundle" do
    power = power_fixture(%{slug: "gravity", name: "Gravity Control"})

    assert power.name == "Gravity Control"
    assert length(power.abilities) == 3
  end

  test "combat_abilities/1 filters by category" do
    power = power_fixture()

    slugs = power |> Powers.combat_abilities() |> Enum.map(& &1.slug) |> Enum.sort()
    assert slugs == ["smash", "stun-slam"]

    assert [%{slug: "leap"}] = Powers.traversal_abilities(power)
  end
end
