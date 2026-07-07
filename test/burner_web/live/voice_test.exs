defmodule BurnerWeb.VoiceTest do
  # Two live sessions share Presence, so shared sandbox / not async.
  use BurnerWeb.ConnCase, async: false

  import Phoenix.LiveViewTest
  import Burner.Fixtures

  setup %{conn: conn} do
    Ecto.Adapters.SQL.Sandbox.mode(Burner.Repo, {:shared, self()})

    world = world_fixture()
    power = power_fixture()
    alice = character_fixture(world.west, power, %{codename: "Aliceblur"})
    bob = character_fixture(world.west, power, %{codename: "Bobsmash"})

    {:ok, alice_lv, _} = live(log_in_character(conn, alice), ~p"/city")
    {:ok, bob_lv, _} = live(log_in_character(build_conn(), bob), ~p"/city")

    {:ok, world: world, alice: alice, bob: bob, alice_lv: alice_lv, bob_lv: bob_lv}
  end

  test "joining voice shows the mic badge to others in the room", %{
    alice_lv: alice_lv,
    bob_lv: bob_lv
  } do
    alice_lv |> element("button", "Join voice") |> render_click()

    assert render(bob_lv) =~ "🎙"
    assert render(alice_lv) =~ "Leave voice"
  end

  test "voice peers are pushed when both sides join", %{
    alice: alice,
    alice_lv: alice_lv,
    bob_lv: bob_lv
  } do
    alice_lv |> element("button", "Join voice") |> render_click()
    bob_lv |> element("button", "Join voice") |> render_click()

    # Bob's join triggers a presence diff; Alice's LV pushes her the new
    # peer list. Earlier pushes may be empty (from before Bob joined), so
    # drain until we see him.
    render(alice_lv)
    assert Enum.any?(drain_peer_pushes(alice_lv), &(&1.codename == "Bobsmash"))

    _ = alice
  end

  defp drain_peer_pushes(lv, acc \\ []) do
    assert_push_event(lv, "voice:peers", %{peers: peers})
    drain_peer_pushes(lv, acc ++ List.wrap(peers))
  rescue
    ExUnit.AssertionError -> acc
  end

  test "signals relay only to voice peers in the same room", %{
    alice_lv: alice_lv,
    bob_lv: bob_lv,
    bob: bob
  } do
    alice_lv |> element("button", "Join voice") |> render_click()
    bob_lv |> element("button", "Join voice") |> render_click()
    render(alice_lv)

    render_hook(alice_lv, "voice_signal", %{"to" => bob.id, "data" => %{"sdp" => "fake-offer"}})

    render(bob_lv)
    assert_push_event(bob_lv, "voice:signal", %{from: _, data: %{"sdp" => "fake-offer"}})
  end

  test "signals to someone not in voice are dropped", %{
    alice_lv: alice_lv,
    bob_lv: bob_lv,
    bob: bob
  } do
    alice_lv |> element("button", "Join voice") |> render_click()
    # bob never joined voice

    render_hook(alice_lv, "voice_signal", %{"to" => bob.id, "data" => %{"sdp" => "fake-offer"}})

    render(bob_lv)
    refute_push_event(bob_lv, "voice:signal", %{})
  end

  test "leaving voice tells the client to tear down", %{alice_lv: alice_lv} do
    alice_lv |> element("button", "Join voice") |> render_click()
    alice_lv |> element("button", "Leave voice") |> render_click()

    assert_push_event(alice_lv, "voice:off", %{})
    assert render(alice_lv) =~ "Join voice"
  end

  test "moving rooms drops out-of-room peers from the list", %{
    alice_lv: alice_lv,
    bob_lv: bob_lv
  } do
    alice_lv |> element("button", "Join voice") |> render_click()
    bob_lv |> element("button", "Join voice") |> render_click()
    render(alice_lv)

    # Alice walks east; her authoritative peer list must now be empty
    alice_lv |> element("button[phx-value-direction='east']") |> render_click()

    assert_push_event(alice_lv, "voice:peers", %{peers: []})
  end
end
