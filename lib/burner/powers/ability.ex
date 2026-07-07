defmodule Burner.Powers.Ability do
  use Ecto.Schema
  import Ecto.Changeset

  @categories ~w(traversal combat utility)

  schema "abilities" do
    field :slug, :string
    field :name, :string
    field :category, :string
    field :verb, :string
    field :effects, :map, default: %{}

    belongs_to :power, Burner.Powers.Power

    timestamps(type: :utc_datetime)
  end

  def changeset(ability, attrs) do
    ability
    |> cast(attrs, [:slug, :name, :category, :verb, :effects])
    |> validate_required([:slug, :name, :category, :verb])
    |> validate_inclusion(:category, @categories)
  end
end
