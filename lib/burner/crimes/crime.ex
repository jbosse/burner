defmodule Burner.Crimes.Crime do
  use Ecto.Schema
  import Ecto.Changeset

  @statuses ~w(active resolved escaped)

  schema "crimes" do
    field :name, :string
    field :description, :string
    field :villain_name, :string
    field :villain_hp, :integer
    field :villain_max_hp, :integer
    field :villain_attack, :integer, default: 4
    field :xp_reward, :integer, default: 20
    field :status, :string, default: "active"

    belongs_to :room, Burner.World.Room

    timestamps(type: :utc_datetime)
  end

  def changeset(crime, attrs) do
    crime
    |> cast(attrs, [
      :name,
      :description,
      :villain_name,
      :villain_hp,
      :villain_max_hp,
      :villain_attack,
      :xp_reward,
      :status,
      :room_id
    ])
    |> validate_required([
      :name,
      :description,
      :villain_name,
      :villain_hp,
      :villain_max_hp,
      :room_id
    ])
    |> validate_inclusion(:status, @statuses)
  end
end
