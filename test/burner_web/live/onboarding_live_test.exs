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
    |> form("form[phx-submit='create']",
      character: %{handle: "newhero", codename: "The New Hero"}
    )
    |> render_submit()

    assert render(lv) =~ "Choose your power first."
  end

  test "creates a character and redirects into the city", %{conn: conn, power: power} do
    {:ok, lv, _html} = live(conn, ~p"/")

    lv |> element("button[phx-value-slug='#{power.slug}']") |> render_click()

    lv
    |> form("form[phx-submit='create']",
      character: %{handle: "newhero", codename: "The New Hero"}
    )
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
      |> form("form[phx-submit='create']", character: %{handle: "bad handle!", codename: "Bad"})
      |> render_submit()

    assert html =~ "letters, numbers, and underscores only"
  end

  test "new characters get the agency welcome with a recovery phrase", %{conn: conn, power: power} do
    {:ok, lv, _html} = live(conn, ~p"/")
    lv |> element("button[phx-value-slug='#{power.slug}']") |> render_click()

    lv
    |> form("form[phx-submit='create']",
      character: %{handle: "welcomed", codename: "The Welcomed"}
    )
    |> render_submit()

    character = Burner.Repo.get_by!(Burner.Characters.Character, handle: "welcomed")
    [_scanner, agency] = Burner.Messaging.list_threads(character.id)
    assert agency.subject == "THE AGENCY"

    [welcome] = Burner.Messaging.list_messages(agency.id)
    assert welcome.body =~ "welcomed / "
    assert welcome.sender_name == "HANDLER"
  end

  test "recovers a character from the onboarding screen", %{
    conn: conn,
    world: world,
    power: power
  } do
    {:ok, _c, code} =
      Burner.Characters.create_character(%{
        handle: "lostphone",
        codename: "The Lost",
        power_id: power.id,
        room_id: world.safehouse.id
      })

    {:ok, lv, _html} = live(conn, ~p"/")

    lv
    |> form("form[phx-submit='recover']", %{handle: "lostphone", code: code})
    |> render_submit()

    {path, _} = assert_redirect(lv)
    assert path =~ ~r"^/enter/"

    conn = get(conn, path)
    assert redirected_to(conn) == ~p"/city"
  end

  test "bad recovery attempts stay on onboarding with an error", %{conn: conn} do
    {:ok, lv, _html} = live(conn, ~p"/")

    lv
    |> form("form[phx-submit='recover']", %{handle: "nobody", code: "wrong-wrong-wrong"})
    |> render_submit()

    assert render(lv) =~ "No match"
  end

  test "redirects to city if already playing", %{conn: conn, world: world} do
    character = character_fixture(world.west)

    conn = log_in_character(conn, character)
    assert {:error, {:redirect, %{to: "/city"}}} = live(conn, ~p"/")
  end
end
