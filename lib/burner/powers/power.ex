defmodule Burner.Powers.Power do
  use Ecto.Schema
  import Ecto.Changeset

  schema "powers" do
    field :slug, :string
    field :name, :string
    field :tagline, :string
    field :description, :string

    has_many :abilities, Burner.Powers.Ability

    timestamps(type: :utc_datetime)
  end

  def changeset(power, attrs) do
    power
    |> cast(attrs, [:slug, :name, :tagline, :description])
    |> validate_required([:slug, :name, :tagline, :description])
    |> unique_constraint(:slug)
  end
end
