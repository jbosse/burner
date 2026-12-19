defmodule Burner.Push do
  @moduledoc """
  Web push: subscription storage and delivery. The diegetic frame — your
  character's burner phone buzzing — made real.

  Delivery goes through the configured `:push_sender` (a 1-arity fun taking
  a `WebPushEx.Request`), so tests can capture instead of hitting push
  services. Dead subscriptions (404/410 from the push service) are pruned.
  """

  import Ecto.Query
  require Logger

  alias Burner.Repo
  alias Burner.Push.Subscription

  def vapid_public_key do
    :web_push_ex |> Application.fetch_env!(:vapid) |> Keyword.fetch!(:public_key)
  end

  @doc "Upserts a browser push subscription for a character."
  def subscribe(character_id, %{
        "endpoint" => endpoint,
        "keys" => %{"p256dh" => p256dh, "auth" => auth}
      }) do
    %Subscription{}
    |> Subscription.changeset(%{
      character_id: character_id,
      endpoint: endpoint,
      p256dh: p256dh,
      auth: auth
    })
    |> Repo.insert(
      on_conflict: {:replace, [:character_id, :p256dh, :auth, :updated_at]},
      conflict_target: :endpoint
    )
  end

  def subscriptions_for(character_id) do
    Repo.all(from s in Subscription, where: s.character_id == ^character_id)
  end

  def subscribed?(character_id) do
    Repo.exists?(from s in Subscription, where: s.character_id == ^character_id)
  end

  @doc """
  Pushes a notification to all of a character's devices, asynchronously.
  `payload` should have :title, :body, and :url keys.
  """
  def notify(character_id, payload) do
    for subscription <- subscriptions_for(character_id) do
      Task.Supervisor.start_child(Burner.TaskSupervisor, fn ->
        deliver(subscription, payload)
      end)
    end

    :ok
  end

  defp deliver(subscription, payload) do
    request =
      %WebPushEx.Subscription{
        endpoint: URI.parse(subscription.endpoint),
        keys: %{p256dh: subscription.p256dh, auth: subscription.auth}
      }
      |> WebPushEx.request(JSON.encode!(payload))

    case sender().(request) do
      {:ok, %{status: status}} when status in [404, 410] ->
        Repo.delete_all(from s in Subscription, where: s.id == ^subscription.id)

      {:ok, %{status: status}} when status in 200..299 ->
        :ok

      other ->
        Logger.warning("push delivery failed: #{inspect(other)}")
    end
  end

  defp sender do
    Application.get_env(:burner, :push_sender, &__MODULE__.http_send/1)
  end

  def http_send(%WebPushEx.Request{} = request) do
    Req.post(URI.to_string(request.endpoint), headers: request.headers, body: request.body)
  end
end
