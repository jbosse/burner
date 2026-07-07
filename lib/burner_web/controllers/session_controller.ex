defmodule BurnerWeb.SessionController do
  use BurnerWeb, :controller

  alias BurnerWeb.CharacterAuth

  @doc "Claims a freshly created character via a short-lived signed token."
  def enter(conn, %{"token" => token}) do
    case CharacterAuth.verify_token(token) do
      {:ok, character_id} ->
        conn
        |> put_session(:character_id, character_id)
        |> redirect(to: ~p"/city")

      {:error, _} ->
        conn
        |> put_flash(:error, "That link expired. Pick up the phone again.")
        |> redirect(to: ~p"/")
    end
  end

  def logout(conn, _params) do
    conn
    |> configure_session(drop: true)
    |> redirect(to: ~p"/")
  end
end
