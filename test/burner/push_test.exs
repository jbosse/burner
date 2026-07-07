defmodule Burner.PushTest do
  # Delivery runs in supervised tasks and the sender is configured globally.
  use Burner.DataCase, async: false

  alias Burner.Push
  import Burner.Fixtures

  @subscription_params %{
    "endpoint" => "https://push.example.com/sub/abc123",
    "keys" => %{
      # Valid P-256 public point + 16-byte auth secret (base64url), needed
      # because delivery really encrypts the payload.
      "p256dh" =>
        "BNcRdreALRFXTkOOUHK1EtK2wtaz5Ry4YfYCA_0QTpQtUbVlUls0VJXg7A8u-Ts1XbjhazAkj7I99e8QcYP7DkM",
      "auth" => "tBHItJI5svbpez7KI4CCXg"
    }
  }

  setup do
    Ecto.Adapters.SQL.Sandbox.mode(Burner.Repo, {:shared, self()})

    test_pid = self()

    Application.put_env(:burner, :push_sender, fn request ->
      send(test_pid, {:push_sent, request})
      {:ok, %{status: 201}}
    end)

    on_exit(fn -> Application.delete_env(:burner, :push_sender) end)

    world = world_fixture()
    {:ok, character: character_fixture(world.west)}
  end

  test "subscribe stores a device and is idempotent per endpoint", %{character: character} do
    assert {:ok, _} = Push.subscribe(character.id, @subscription_params)
    assert {:ok, _} = Push.subscribe(character.id, @subscription_params)

    assert [subscription] = Push.subscriptions_for(character.id)
    assert subscription.endpoint == "https://push.example.com/sub/abc123"
    assert Push.subscribed?(character.id)
  end

  test "notify encrypts and sends to each of the character's devices", %{character: character} do
    {:ok, _} = Push.subscribe(character.id, @subscription_params)

    Push.notify(character.id, %{title: "Aliceblur", body: "bank on 5th", url: "/phone/1"})

    assert_receive {:push_sent, %WebPushEx.Request{} = request}
    assert URI.to_string(request.endpoint) == "https://push.example.com/sub/abc123"
    assert request.headers["Content-Encoding"] == "aes128gcm"
    assert request.headers["Authorization"] =~ "vapid t="
  end

  test "notify for a character with no devices sends nothing", %{character: character} do
    Push.notify(character.id, %{title: "x", body: "y", url: "/"})
    refute_receive {:push_sent, _}, 100
  end

  test "dead subscriptions are pruned on 410", %{character: character} do
    test_pid = self()

    Application.put_env(:burner, :push_sender, fn request ->
      send(test_pid, {:push_sent, request})
      {:ok, %{status: 410}}
    end)

    {:ok, _} = Push.subscribe(character.id, @subscription_params)
    Push.notify(character.id, %{title: "x", body: "y", url: "/"})

    assert_receive {:push_sent, _}
    # pruning happens in the delivery task; give it a beat
    Process.sleep(50)
    assert Push.subscriptions_for(character.id) == []
  end

  test "a group message pushes to recipients but not the sender", %{character: character} do
    world2 = Burner.World.get_room_by_slug!("test-east")
    other = character_fixture(world2)

    {:ok, _} = Push.subscribe(character.id, @subscription_params)

    thread = Burner.Messaging.create_thread("Meetup", [character.id, other.id])
    Burner.Messaging.post_message(thread, other.id, other.codename, "you up?")

    assert_receive {:push_sent, _request}

    # Now the subscribed character sends; nobody else has a device
    Burner.Messaging.post_message(thread, character.id, character.codename, "yeah")
    refute_receive {:push_sent, _}, 100
  end

  test "scanner posts do not push", %{character: character} do
    {:ok, _} = Push.subscribe(character.id, @subscription_params)

    Burner.Messaging.scanner_post("All quiet.")

    refute_receive {:push_sent, _}, 100
  end
end
