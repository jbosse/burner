defmodule BurnerWeb.MessagingLiveTest do
  use BurnerWeb.ConnCase, async: true

  import Phoenix.LiveViewTest
  import Burner.Fixtures

  alias Burner.Messaging

  setup %{conn: conn} do
    world = world_fixture()
    power = power_fixture()
    alice = character_fixture(world.west, power, %{handle: "alice", codename: "Aliceblur"})
    bob = character_fixture(world.east, power, %{handle: "bob", codename: "Bobsmash"})

    {:ok, conn: log_in_character(conn, alice), alice: alice, bob: bob}
  end

  test "lists the scanner thread", %{conn: conn} do
    {:ok, _lv, html} = live(conn, ~p"/phone")
    assert html =~ "POLICE SCANNER"
  end

  test "offers push notifications until the device subscribes", %{conn: conn, alice: alice} do
    {:ok, lv, html} = live(conn, ~p"/phone")
    assert html =~ "Enable notifications"

    subscription = %{
      "endpoint" => "https://push.example.com/sub/lv-test",
      "keys" => %{
        "p256dh" =>
          "BNcRdreALRFXTkOOUHK1EtK2wtaz5Ry4YfYCA_0QTpQtUbVlUls0VJXg7A8u-Ts1XbjhazAkj7I99e8QcYP7DkM",
        "auth" => "tBHItJI5svbpez7KI4CCXg"
      }
    }

    render_hook(lv, "push_subscribed", subscription)

    refute render(lv) =~ "Enable notifications"
    assert Burner.Push.subscribed?(alice.id)

    # once subscribed, a fresh mount doesn't offer again
    {:ok, _lv, html} = live(conn, ~p"/phone")
    refute html =~ "Enable notifications"
  end

  test "new thread form suggests other heroes", %{conn: conn} do
    {:ok, lv, _html} = live(conn, ~p"/phone")

    html = lv |> element("button", "+ New") |> render_click()
    assert html =~ "Bobsmash (bob)"
  end

  test "creates a thread with another hero by handle", %{conn: conn} do
    {:ok, lv, _html} = live(conn, ~p"/phone")

    lv |> element("button", "+ New") |> render_click()

    lv
    |> form("form", %{subject: "Bank job?", handles: "bob"})
    |> render_submit()

    {path, _} = assert_redirect(lv)
    assert path =~ ~r"^/phone/\d+$"
  end

  test "rejects a thread with unknown handles", %{conn: conn} do
    {:ok, lv, _html} = live(conn, ~p"/phone")

    lv |> element("button", "+ New") |> render_click()

    lv
    |> form("form", %{subject: "Ghosts", handles: "nobody_here"})
    |> render_submit()

    assert render(lv) =~ "No heroes found"
  end

  test "sends and receives messages in a thread live", %{conn: conn, alice: alice, bob: bob} do
    thread = Messaging.create_thread("Patrol", [alice.id, bob.id])

    {:ok, lv, _html} = live(conn, ~p"/phone/#{thread.id}")

    lv |> form("form", %{body: "heading to Bryant Park"}) |> render_submit()
    assert render(lv) =~ "heading to Bryant Park"

    # A message from Bob arrives over PubSub and appears without navigation
    Messaging.post_message(thread, bob.id, bob.codename, "right behind you")
    assert render(lv) =~ "right behind you"
  end

  test "cannot open a thread you are not part of", %{conn: conn, bob: bob} do
    world2 = %{}
    _ = world2
    charlie_thread = Messaging.create_thread("Private", [bob.id])

    assert_raise Ecto.NoResultsError, fn ->
      live(conn, ~p"/phone/#{charlie_thread.id}")
    end
  end

  test "scanner thread is receive-only", %{conn: conn} do
    scanner = Messaging.scanner_thread()
    Messaging.scanner_post("All quiet.")

    {:ok, _lv, html} = live(conn, ~p"/phone/#{scanner.id}")

    assert html =~ "All quiet."
    assert html =~ "Receive-only"
    refute html =~ "Text your crew"
  end
end
