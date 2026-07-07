defmodule Burner.Powers do
  @moduledoc """
  Powers as data. A power is a themed bundle of abilities; abilities are
  verbs with a category (traversal / combat / utility) and an effects map
  the engine interprets. Adding a power is content, not code.
  """

  import Ecto.Query
  alias Burner.Repo
  alias Burner.Powers.{Power, Ability}

  def list_powers do
    Repo.all(from p in Power, order_by: p.id, preload: :abilities)
  end

  def get_power!(id), do: Repo.get!(Power, id) |> Repo.preload(:abilities)

  def get_power_by_slug!(slug),
    do: Repo.get_by!(Power, slug: slug) |> Repo.preload(:abilities)

  def create_power!(attrs, abilities) do
    power = %Power{} |> Power.changeset(attrs) |> Repo.insert!()

    for ability_attrs <- abilities do
      %Ability{power_id: power.id}
      |> Ability.changeset(ability_attrs)
      |> Repo.insert!()
    end

    Repo.preload(power, :abilities)
  end

  def combat_abilities(%Power{abilities: abilities}) do
    Enum.filter(abilities, &(&1.category == "combat"))
  end

  def traversal_abilities(%Power{abilities: abilities}) do
    Enum.filter(abilities, &(&1.category == "traversal"))
  end
end
