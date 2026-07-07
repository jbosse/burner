defmodule Burner.World.Room do
  use Ecto.Schema
  import Ecto.Changeset

  @kinds ~w(street poi subway safehouse)

  schema "rooms" do
    field :slug, :string
    field :name, :string
    field :description, :string
    field :kind, :string, default: "street"
    field :region, :string, default: "midtown"
    field :x, :integer
    field :y, :integer

    has_many :exits, Burner.World.RoomExit, foreign_key: :from_room_id

    timestamps(type: :utc_datetime)
  end

  def changeset(room, attrs) do
    room
    |> cast(attrs, [:slug, :name, :description, :kind, :region, :x, :y])
    |> validate_required([:slug, :name, :description, :kind, :x, :y])
    |> validate_inclusion(:kind, @kinds)
    |> unique_constraint(:slug)
  end
end
