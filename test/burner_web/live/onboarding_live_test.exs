defmodule BurnerWeb.OnboardingLiveTest do
  use BurnerWeb.ConnCase, async: true

  import Phoenix.LiveViewTest
  import Burner.Fixtures

  setup do
    {:ok, world: world_fixture(), power: power_fixture()}
  end

  test "shows the pitch and the powers", %{conn: conn, power: power} do
    {:ok, _lv, html} = live(conn, ~p"/")

    assert html =~ "BURNER"
    assert html =~ "You found a phone"
    assert html =~ power.name
  end

  test "requires a power before creating", %{conn: conn} do
    {:ok, lv, _html} = live(conn, ~p"/")

    lv
    |> form("form", character: %{handle: "newhero", codename: "The New Hero"})
    |> render_submit()

    assert render(lv) =~ "Choose your power first."
  end

  test "creates a character and redirects into the city", %{conn: conn, power: power} do
    {:ok, lv, _html} = live(conn, ~p"/")

    lv |> element("button[phx-value-slug='#{power.slug}']") |> render_click()

    lv
    |> form("form", character: %{handle: "newhero", codename: "The New Hero"})
    |> render_submit()

    {path, _flash} = assert_redirect(lv)
    assert path =~ ~r"^/enter/"

    # Following the claim link logs us in and lands in the city
    conn = get(conn, path)
    assert redirected_to(conn) == ~p"/city"

    conn = get(conn, ~p"/city")
    assert html_response(conn, 200) =~ "The Safehouse"
  end

  test "shows validation errors for bad handles", %{conn: conn, power: power} do
    {:ok, lv, _html} = live(conn, ~p"/")

    lv |> element("button[phx-value-slug='#{power.slug}']") |> render_click()

    html =
      lv
      |> form("form", character: %{handle: "bad handle!", codename: "Bad"})
      |> render_submit()

    assert html =~ "letters, numbers, and underscores only"
  end

  test "redirects to city if already playing", %{conn: conn, world: world} do
    character = character_fixture(world.west)

    conn = log_in_character(conn, character)
    assert {:error, {:redirect, %{to: "/city"}}} = live(conn, ~p"/")
  end
end
