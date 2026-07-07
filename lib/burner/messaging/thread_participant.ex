defmodule Burner.Messaging.ThreadParticipant do
  use Ecto.Schema

  schema "thread_participants" do
    field :last_read_at, :utc_datetime
    belongs_to :thread, Burner.Messaging.Thread
    belongs_to :character, Burner.Characters.Character

    timestamps(type: :utc_datetime)
  end
end
