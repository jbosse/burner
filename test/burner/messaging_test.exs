defmodule Burner.MessagingTest do
  use Burner.DataCase, async: true

  alias Burner.{Messaging, Characters}
  import Burner.Fixtures

  setup do
    world = world_fixture()
    power = power_fixture()

    {:ok, alice: character_fixture(world.west, power), bob: character_fixture(world.east, power)}
  end

  test "list_threads always includes the scanner first", %{alice: alice} do
    assert [%{kind: "scanner"} | _] = Messaging.list_threads(alice.id)
  end

  test "posting to a thread notifies other participants, not the sender", %{
    alice: alice,
    bob: bob
  } do
    thread = Messaging.create_thread("Bank job?", [alice.id, bob.id])

    Phoenix.PubSub.subscribe(Burner.PubSub, Characters.character_topic(alice.id))
    Phoenix.PubSub.subscribe(Burner.PubSub, Characters.character_topic(bob.id))

    Messaging.post_message(thread, alice.id, alice.codename, "meet at the vault")

    assert_receive {:message_notification, %{id: thread_id}, %{body: "meet at the vault"}}
    assert thread_id == thread.id
    alice_id = alice.id
    refute_receive {:message_notification, _, %{sender_id: ^alice_id}}
  end

  test "thread messages broadcast to the thread topic", %{alice: alice, bob: bob} do
    thread = Messaging.create_thread("Patrol", [alice.id, bob.id])
    Phoenix.PubSub.subscribe(Burner.PubSub, Messaging.thread_topic(thread.id))

    Messaging.post_message(thread, bob.id, bob.codename, "on my way")

    assert_receive {:new_message, %{body: "on my way"}}
  end

  test "scanner posts notify every character", %{alice: alice, bob: bob} do
    Phoenix.PubSub.subscribe(Burner.PubSub, Characters.character_topic(alice.id))
    Phoenix.PubSub.subscribe(Burner.PubSub, Characters.character_topic(bob.id))

    Messaging.scanner_post("Robbery in progress")

    assert_receive {:message_notification, %{kind: "scanner"}, %{body: "Robbery in progress"}}
    assert_receive {:message_notification, %{kind: "scanner"}, %{body: "Robbery in progress"}}
  end

  test "messages come back in chronological order", %{alice: alice, bob: bob} do
    thread = Messaging.create_thread("Order test", [alice.id, bob.id])
    Messaging.post_message(thread, alice.id, alice.codename, "first")
    Messaging.post_message(thread, bob.id, bob.codename, "second")

    assert ["first", "second"] = thread.id |> Messaging.list_messages() |> Enum.map(& &1.body)
  end
end
