defmodule BurnerWeb.PageController do
  use BurnerWeb, :controller

  def home(conn, _params) do
    render(conn, :home)
  end
end
