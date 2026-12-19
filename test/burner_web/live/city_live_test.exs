defmodule BurnerWeb.CityLiveTest do
  # Presence and Encounter processes need shared sandbox access.
  use BurnerWeb.ConnCase, async: false

  import Phoenix.LiveViewTest
  import Burner.Fixtures

  alias Burner.Crimes

  setup %{conn: conn} do
    Ecto.Adapters.SQL.Sandbox.mode(Burner.Repo, {:shared, self()})

    world = world_fixture()
    power = power_fixture()
    character = character_fixture(world.west, power)

    on_exit(fn ->
      DynamicSupervisor.which_children(Burner.Engine.EncounterSupervisor)
      |> Enum.each(fn {_, pid, _, _} ->
        DynamicSupervisor.terminate_child(Burner.Engine.EncounterSupervisor, pid)
      end)
    end)

    {:ok,
     conn: log_in_character(conn, character), world: world, power: power, character: character}
  end

  test "requires a character", %{world: _world} do
    conn = build_conn()
    assert {:error, {:redirect, %{to: "/"}}} = live(conn, ~p"/city")
  end

  test "renders the current room with exits", %{conn: conn} do
    {:ok, _lv, html} = live(conn, ~p"/city")

    assert html =~ "6th Ave &amp; 42nd St"
    assert html =~ "5th Ave &amp; 42nd St"
  end

  test "moves through an exit", %{conn: conn} do
    {:ok, lv, _html} = live(conn, ~p"/city")

    html = lv |> element("button[phx-value-direction='east']") |> render_click()

    assert html =~ "Another test corner."
  end

  test "moving with no exit shows an error", %{conn: conn} do
    {:ok, lv, _html} = live(conn, ~p"/city")

    # The west room has no north exit; simulate the event directly.
    html = render_click(lv, "move", %{"direction" => "north"})
    assert html =~ "No way through there."
  end

  test "two characters in the same room see each other via presence", %{
    conn: conn,
    world: world,
    power: power
  } do
    other = character_fixture(world.west, power, %{codename: "The Other Guy"})
    other_conn = log_in_character(build_conn(), other)

    {:ok, _other_lv, _} = live(other_conn, ~p"/city")
    {:ok, lv, _html} = live(conn, ~p"/city")

    assert render(lv) =~ "The Other Guy"
  end

  test "subway station offers train travel", %{conn: conn} do
    {:ok, lv, _html} = live(conn, ~p"/city")

    # west -> east -> down into the subway
    lv |> element("button[phx-value-direction='east']") |> render_click()
    html = lv |> element("button[phx-value-direction='down']") |> render_click()

    assert html =~ "Ride the train"
  end

  test "crime appears in the room and can be fought to victory", %{
    conn: conn,
    world: world,
    character: character
  } do
    {:ok, lv, _html} = live(conn, ~p"/city")

    crime = crime_fixture(world.west, %{villain_hp: 10})
    assert render(lv) =~ "Test Mugging"

    lv |> element("button", "Intervene") |> render_click()
    assert render(lv) =~ "Test Thug"

    # smash does exactly 10 at level 1
    lv |> element("button[phx-value-slug='smash']") |> render_click()

    # the victory aftermath card arrives over PubSub after the click renders
    html = render(lv)
    assert html =~ "Test Thug is down."
    assert html =~ "+15 XP"
    assert Crimes.get_crime(crime.id).status == "resolved"

    # the card is dismissible
    refute lv |> element("button[phx-click='dismiss_aftermath']") |> render_click() =~ "+15 XP"
    assert Burner.Characters.get_character!(character.id).xp == 15
  end

  test "fleeing a fight returns to the street view", %{conn: conn, world: world} do
    {:ok, lv, _html} = live(conn, ~p"/city")

    crime_fixture(world.west, %{villain_hp: 50})
    lv |> element("button", "Intervene") |> render_click()
    html = lv |> element("button", "Flee") |> render_click()

    refute html =~ "phx-value-slug"
    assert html =~ "Intervene"
  end

  test "message notifications surface as a flash", %{
    conn: conn,
    world: world,
    power: power,
    character: character
  } do
    other = character_fixture(world.west, power)
    {:ok, lv, _html} = live(conn, ~p"/city")

    thread = Burner.Messaging.create_thread("Meetup", [character.id, other.id])
    Burner.Messaging.post_message(thread, other.id, other.codename, "bank on 5th, now")

    assert render(lv) =~ "bank on 5th, now"
  end
end
