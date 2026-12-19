defmodule BurnerWeb.MessagesLive do
  use BurnerWeb, :live_view

  alias Burner.{Characters, Messaging}
  import Ecto.Query

  @impl true
  def mount(_params, _session, socket) do
    character = socket.assigns.character

    if connected?(socket) do
      Phoenix.PubSub.subscribe(Burner.PubSub, Characters.character_topic(character.id))
    end

    {:ok,
     socket
     |> assign(
       new_thread: false,
       push_enabled: Burner.Push.subscribed?(character.id),
       push_unsupported: false,
       vapid_key: Burner.Push.vapid_public_key()
     )
     |> assign_threads()}
  end

  @impl true
  def handle_event("push_subscribed", subscription_params, socket) do
    case Burner.Push.subscribe(socket.assigns.character.id, subscription_params) do
      {:ok, _} -> {:noreply, assign(socket, :push_enabled, true)}
      {:error, _} -> {:noreply, put_flash(socket, :error, "Couldn't save that device.")}
    end
  end

  def handle_event("push_status", %{"status" => "unsupported"}, socket) do
    {:noreply, assign(socket, :push_unsupported, true)}
  end

  def handle_event("push_status", %{"status" => "denied"}, socket) do
    {:noreply, put_flash(socket, :error, "Notifications are blocked in your browser settings.")}
  end

  def handle_event("push_status", _params, socket) do
    {:noreply, put_flash(socket, :error, "Couldn't enable notifications on this device.")}
  end

  def handle_event("new_thread", _params, socket) do
    {:noreply, assign(socket, :new_thread, true)}
  end

  def handle_event("cancel_thread", _params, socket) do
    {:noreply, assign(socket, :new_thread, false)}
  end

  def handle_event("create_thread", %{"subject" => subject, "handles" => handles}, socket) do
    me = socket.assigns.character

    handles =
      handles
      |> String.split([",", " "], trim: true)
      |> Enum.map(&String.trim/1)
      |> Enum.reject(&(&1 == me.handle))

    others =
      Burner.Repo.all(from c in Burner.Characters.Character, where: c.handle in ^handles)

    cond do
      subject == "" ->
        {:noreply, put_flash(socket, :error, "Give the thread a subject.")}

      others == [] ->
        {:noreply, put_flash(socket, :error, "No heroes found with those handles.")}

      true ->
        thread = Messaging.create_thread(subject, [me.id | Enum.map(others, & &1.id)])
        {:noreply, push_navigate(socket, to: ~p"/phone/#{thread.id}")}
    end
  end

  @impl true
  def handle_info({:message_notification, _thread, _message}, socket) do
    {:noreply, assign_threads(socket)}
  end

  def handle_info({:new_thread, _thread}, socket), do: {:noreply, assign_threads(socket)}
  def handle_info(_other, socket), do: {:noreply, socket}

  defp assign_threads(socket) do
    assign(socket, :threads, Messaging.list_threads(socket.assigns.character.id))
  end

  defp other_heroes(me) do
    Burner.Repo.all(
      from c in Burner.Characters.Character,
        where: c.id != ^me.id,
        order_by: c.codename,
        select: {c.handle, c.codename}
    )
  end

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash} character={@character} active_tab={:phone}>
      <div class="flex justify-between items-center">
        <h1 class="text-xl font-bold">Messages</h1>
        <button class="btn btn-primary btn-sm" phx-click="new_thread">+ New</button>
      </div>

      <div
        :if={!@push_enabled && !@push_unsupported}
        class="card card-border border-info/50 bg-info/5 p-3 space-y-2"
      >
        <div class="text-sm">
          <span class="font-semibold">This phone can buzz for real.</span>
          Get notified when your crew texts you, even with the app closed.
        </div>
        <button
          id="push-subscribe"
          phx-hook="PushSubscribe"
          data-vapid-key={@vapid_key}
          class="btn btn-info btn-sm w-fit"
        >
          🔔 Enable notifications
        </button>
        <div class="text-xs opacity-50">
          On iPhone: share → Add to Home Screen first, then open BURNER from there.
        </div>
      </div>

      <form :if={@new_thread} phx-submit="create_thread" class="card card-border p-3 space-y-2">
        <input
          name="subject"
          class="input input-sm w-full"
          placeholder="Subject (e.g. Bank job Friday?)"
        />
        <input
          name="handles"
          list="hero-handles"
          class="input input-sm w-full"
          placeholder="Handles, comma separated"
        />
        <datalist id="hero-handles">
          <option :for={{handle, codename} <- other_heroes(@character)} value={handle}>
            {codename}
          </option>
        </datalist>
        <div class="text-xs opacity-60 flex flex-wrap gap-1">
          <span>Out there:</span>
          <span
            :for={{handle, codename} <- other_heroes(@character)}
            class="badge badge-ghost badge-sm"
          >
            {codename} ({handle})
          </span>
        </div>
        <div class="flex gap-2">
          <button class="btn btn-primary btn-sm" type="submit">Start thread</button>
          <button class="btn btn-ghost btn-sm" type="button" phx-click="cancel_thread">Cancel</button>
        </div>
      </form>

      <div class="space-y-1">
        <.link
          :for={thread <- @threads}
          navigate={~p"/phone/#{thread.id}"}
          class="card card-border p-3 flex flex-row justify-between items-center hover:bg-base-200"
        >
          <span class={["font-semibold text-sm", thread.kind == "scanner" && "text-error"]}>
            <span :if={thread.kind == "scanner"}>📡</span> {thread.subject}
          </span>
          <span class="text-xs opacity-50">
            {Calendar.strftime(thread.updated_at, "%b %d %H:%M")}
          </span>
        </.link>
      </div>
    </Layouts.app>
    """
  end
end
