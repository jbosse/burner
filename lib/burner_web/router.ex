defmodule BurnerWeb.Router do
  use BurnerWeb, :router

  pipeline :browser do
    plug :accepts, ["html"]
    plug :fetch_session
    plug :fetch_live_flash
    plug :put_root_layout, html: {BurnerWeb.Layouts, :root}
    plug :protect_from_forgery
    plug :put_secure_browser_headers
  end

  pipeline :api do
    plug :accepts, ["json"]
  end

  scope "/", BurnerWeb do
    pipe_through :browser

    get "/enter/:token", SessionController, :enter
    get "/logout", SessionController, :logout

    live_session :onboarding,
      on_mount: [{BurnerWeb.CharacterAuth, :redirect_if_character}] do
      live "/", OnboardingLive
    end

    live_session :game,
      on_mount: [{BurnerWeb.CharacterAuth, :require_character}] do
      live "/city", CityLive
      live "/phone", MessagesLive
      live "/phone/:id", ThreadLive
    end
  end

  # Other scopes may use custom stacks.
  # scope "/api", BurnerWeb do
  #   pipe_through :api
  # end

  # Enable LiveDashboard and Swoosh mailbox preview in development
  if Application.compile_env(:burner, :dev_routes) do
    # If you want to use the LiveDashboard in production, you should put
    # it behind authentication and allow only admins to access it.
    # If your application does not have an admins-only section yet,
    # you can use Plug.BasicAuth to set up some basic authentication
    # as long as you are also using SSL (which you should anyway).
    import Phoenix.LiveDashboard.Router

    scope "/dev" do
      pipe_through :browser

      live_dashboard "/dashboard", metrics: BurnerWeb.Telemetry
      forward "/mailbox", Plug.Swoosh.MailboxPreview
    end
  end
end
