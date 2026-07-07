defmodule BurnerWeb.CharacterAuth do
  @moduledoc """
  Session-based character identity. The burner phone conceit: possession of
  the session *is* the identity — no passwords in the MVP.
  """

  use BurnerWeb, :verified_routes
  import Phoenix.Component
  import Phoenix.LiveView

  alias Burner.Characters

  @salt "character auth"

  def sign_token(character_id) do
    Phoenix.Token.sign(BurnerWeb.Endpoint, @salt, character_id)
  end

  def verify_token(token) do
    Phoenix.Token.verify(BurnerWeb.Endpoint, @salt, token, max_age: 300)
  end

  def on_mount(:require_character, _params, session, socket) do
    case Characters.get_character(session["character_id"]) do
      nil ->
        {:halt, redirect(socket, to: ~p"/")}

      character ->
        {:cont, assign(socket, :character, character)}
    end
  end

  def on_mount(:redirect_if_character, _params, session, socket) do
    case Characters.get_character(session["character_id"]) do
      nil -> {:cont, socket}
      _character -> {:halt, redirect(socket, to: ~p"/city")}
    end
  end
end
