defmodule Burner.Application do
  # See https://hexdocs.pm/elixir/Application.html
  # for more information on OTP Applications
  @moduledoc false

  use Application

  @impl true
  def start(_type, _args) do
    children = [
      BurnerWeb.Telemetry,
      Burner.Repo,
      {DNSCluster, query: Application.get_env(:burner, :dns_cluster_query) || :ignore},
      {Phoenix.PubSub, name: Burner.PubSub},
      BurnerWeb.Presence,
      {Task.Supervisor, name: Burner.TaskSupervisor},
      {Registry, keys: :unique, name: Burner.Engine.Registry},
      {DynamicSupervisor, strategy: :one_for_one, name: Burner.Engine.EncounterSupervisor},
      {Burner.Engine.CrimeSpawner,
       disabled: Application.get_env(:burner, :disable_spawner, false)},
      BurnerWeb.Endpoint
    ]

    # See https://hexdocs.pm/elixir/Supervisor.html
    # for other strategies and supported options
    opts = [strategy: :one_for_one, name: Burner.Supervisor]
    Supervisor.start_link(children, opts)
  end

  # Tell Phoenix to update the endpoint configuration
  # whenever the application is updated.
  @impl true
  def config_change(changed, _new, removed) do
    BurnerWeb.Endpoint.config_change(changed, removed)
    :ok
  end
end
