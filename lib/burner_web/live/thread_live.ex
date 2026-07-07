defmodule BurnerWeb.ThreadLive do
  use BurnerWeb, :live_view

  alias Burner.Messaging

  @impl true
  def mount(%{"id" => thread_id}, _session, socket) do
    thread = Messaging.get_thread!(thread_id)
    character = socket.assigns.character

    # Scanner is public; other threads require membership.
    unless thread.kind == "scanner" or character.id in Messaging.participant_ids(thread.id) do
      raise Ecto.NoResultsError, queryable: Burner.Messaging.Thread
    end

    if connected?(socket) do
      Phoenix.PubSub.subscribe(Burner.PubSub, Messaging.thread_topic(thread.id))
    end

    {:ok,
     socket
     |> assign(thread: thread, draft: "")
     |> stream(:messages, Messaging.list_messages(thread.id))}
  end

  @impl true
  def handle_event("send", %{"body" => body}, socket) do
    body = String.trim(body)

    if body != "" and socket.assigns.thread.kind != "scanner" do
      character = socket.assigns.character
      Messaging.post_message(socket.assigns.thread, character.id, character.codename, body)
    end

    {:noreply, assign(socket, :draft, "")}
  end

  @impl true
  def handle_info({:new_message, message}, socket) do
    {:noreply, stream_insert(socket, :messages, message)}
  end

  def handle_info(_other, socket), do: {:noreply, socket}

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash} character={@character} active_tab={:phone}>
      <div class="flex items-center gap-2">
        <.link navigate={~p"/phone"} class="btn btn-ghost btn-sm">←</.link>
        <h1 class="font-bold">{@thread.subject}</h1>
      </div>

      <div
        id="messages"
        phx-update="stream"
        class="space-y-2 min-h-[50vh] max-h-[60vh] overflow-y-auto flex flex-col"
      >
        <div
          :for={{dom_id, message} <- @streams.messages}
          id={dom_id}
          class={[
            "chat",
            message.sender_id == @character.id && "chat-end",
            message.sender_id != @character.id && "chat-start"
          ]}
        >
          <div class="chat-header text-xs opacity-60">{message.sender_name}</div>
          <div class={[
            "chat-bubble text-sm",
            message.sender_id == @character.id && "chat-bubble-primary",
            message.sender_id == nil && "chat-bubble-error font-mono"
          ]}>
            {message.body}
          </div>
        </div>
      </div>

      <form :if={@thread.kind != "scanner"} phx-submit="send" class="flex gap-2">
        <input
          name="body"
          value={@draft}
          class="input input-sm flex-1"
          placeholder="Text your crew…"
          autocomplete="off"
        />
        <button class="btn btn-primary btn-sm" type="submit">Send</button>
      </form>
      <div :if={@thread.kind == "scanner"} class="text-xs opacity-50 text-center">
        Receive-only. The scanner doesn't take requests.
      </div>
    </Layouts.app>
    """
  end
end
