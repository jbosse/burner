defmodule Burner.World.RoomExit do
  use Ecto.Schema
  import Ecto.Changeset

  @directions ~w(north south east west in out down up)

  schema "room_exits" do
    field :direction, :string
    belongs_to :from_room, Burner.World.Room
    belongs_to :to_room, Burner.World.Room

    timestamps(type: :utc_datetime)
  end

  def changeset(room_exit, attrs) do
    room_exit
    |> cast(attrs, [:direction, :from_room_id, :to_room_id])
    |> validate_required([:direction, :from_room_id, :to_room_id])
    |> validate_inclusion(:direction, @directions)
    |> unique_constraint([:from_room_id, :direction])
  end
end
