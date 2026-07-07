defmodule Burner.Messaging.Message do
  use Ecto.Schema

  schema "messages" do
    field :sender_name, :string
    field :body, :string
    belongs_to :thread, Burner.Messaging.Thread
    belongs_to :sender, Burner.Characters.Character

    timestamps(type: :utc_datetime)
  end
end
