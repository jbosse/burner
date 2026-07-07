defmodule BurnerWeb.GameCaseHelpers do
  @moduledoc "Conn helpers for logging a character into the session."

  import Plug.Test, only: [init_test_session: 2]

  def log_in_character(conn, character) do
    init_test_session(conn, %{character_id: character.id})
  end
end
