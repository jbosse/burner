defmodule Burner.Messaging do
  @moduledoc """
  The diegetic phone: threads and messages. The "scanner" thread is a
  city-wide broadcast every character is subscribed to implicitly.
  """

  import Ecto.Query
  alias Burner.Repo
  alias Burner.Characters
  alias Burner.Messaging.{Thread, ThreadParticipant, Message}

  @scanner_subject "POLICE SCANNER"

  def scanner_thread do
    case Repo.get_by(Thread, kind: "scanner") do
      nil -> Repo.insert!(%Thread{subject: @scanner_subject, kind: "scanner"})
      thread -> thread
    end
  end

  def list_threads(character_id) do
    participant_threads =
      Repo.all(
        from t in Thread,
          join: p in ThreadParticipant,
          on: p.thread_id == t.id,
          where: p.character_id == ^character_id,
          order_by: [desc: t.updated_at]
      )

    [scanner_thread() | participant_threads]
  end

  def get_thread!(id), do: Repo.get!(Thread, id)

  def list_messages(thread_id, limit \\ 50) do
    Repo.all(
      from m in Message,
        where: m.thread_id == ^thread_id,
        order_by: [desc: m.id],
        limit: ^limit
    )
    |> Enum.reverse()
  end

  def create_thread(subject, character_ids, kind \\ "group") do
    thread = Repo.insert!(%Thread{subject: subject, kind: kind})

    for character_id <- character_ids do
      Repo.insert!(%ThreadParticipant{thread_id: thread.id, character_id: character_id})
    end

    for character_id <- character_ids do
      Characters.notify(character_id, {:new_thread, thread})
    end

    thread
  end

  def participant_ids(thread_id) do
    Repo.all(
      from p in ThreadParticipant,
        where: p.thread_id == ^thread_id,
        select: p.character_id
    )
  end

  @doc "Posts a message and notifies participants (scanner notifies everyone in-app)."
  def post_message(thread, sender_id, sender_name, body) do
    message =
      Repo.insert!(%Message{
        thread_id: thread.id,
        sender_id: sender_id,
        sender_name: sender_name,
        body: body
      })

    Repo.update!(Ecto.Changeset.change(thread, updated_at: DateTime.utc_now(:second)))

    Phoenix.PubSub.broadcast(Burner.PubSub, thread_topic(thread.id), {:new_message, message})

    recipients =
      case thread.kind do
        "scanner" -> all_character_ids()
        _ -> participant_ids(thread.id)
      end

    for character_id <- recipients, character_id != sender_id do
      Characters.notify(character_id, {:message_notification, thread, message})

      # Scanner chatter is ambient; only direct threads buzz the real phone.
      if thread.kind != "scanner" do
        Burner.Push.notify(character_id, %{
          title: "#{sender_name} · #{thread.subject}",
          body: String.slice(body, 0, 120),
          url: "/phone/#{thread.id}"
        })
      end
    end

    message
  end

  @doc "System post to the scanner thread — the city talking to everyone."
  def scanner_post(body) do
    post_message(scanner_thread(), nil, "SCANNER", body)
  end

  def thread_topic(thread_id), do: "thread:#{thread_id}"

  defp all_character_ids do
    Repo.all(from c in Burner.Characters.Character, select: c.id)
  end
end
