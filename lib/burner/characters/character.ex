defmodule Burner.Characters.Character do
  use Ecto.Schema
  import Ecto.Changeset

  schema "characters" do
    field :handle, :string
    field :codename, :string
    field :level, :integer, default: 1
    field :xp, :integer, default: 0
    field :max_hp, :integer, default: 30
    field :hp, :integer, default: 30
    field :hp_updated_at, :utc_datetime
    field :recovery_code_hash, :string

    belongs_to :power, Burner.Powers.Power
    belongs_to :room, Burner.World.Room

    timestamps(type: :utc_datetime)
  end

  def changeset(character, attrs) do
    character
    |> cast(attrs, [:handle, :codename, :power_id, :room_id])
    |> validate_required([:handle, :codename, :power_id, :room_id])
    |> validate_length(:handle, min: 2, max: 20)
    |> validate_length(:codename, min: 2, max: 30)
    |> validate_format(:handle, ~r/^[a-zA-Z0-9_]+$/,
      message: "letters, numbers, and underscores only"
    )
    |> unique_constraint(:handle)
    |> unique_constraint(:codename)
  end
end
