defmodule Burner.Repo do
  use Ecto.Repo,
    otp_app: :burner,
    adapter: Ecto.Adapters.Postgres
end
