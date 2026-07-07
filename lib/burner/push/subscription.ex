defmodule Burner.Push.Subscription do
  use Ecto.Schema
  import Ecto.Changeset

  schema "push_subscriptions" do
    field :endpoint, :string
    field :p256dh, :string
    field :auth, :string
    belongs_to :character, Burner.Characters.Character

    timestamps(type: :utc_datetime)
  end

  def changeset(subscription, attrs) do
    subscription
    |> cast(attrs, [:character_id, :endpoint, :p256dh, :auth])
    |> validate_required([:character_id, :endpoint, :p256dh, :auth])
    |> unique_constraint(:endpoint)
  end
end
