defmodule BurnerWeb.Presence do
  use Phoenix.Presence,
    otp_app: :burner,
    pubsub_server: Burner.PubSub
end
