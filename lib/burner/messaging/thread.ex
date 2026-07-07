defmodule Burner.Messaging.Thread do
  use Ecto.Schema

  schema "threads" do
    field :subject, :string
    field :kind, :string, default: "dm"

    has_many :messages, Burner.Messaging.Message
    has_many :participants, Burner.Messaging.ThreadParticipant

    timestamps(type: :utc_datetime)
  end
end
