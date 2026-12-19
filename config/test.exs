import Config

# Configure your database
#
# The MIX_TEST_PARTITION environment variable can be used
# to provide built-in test partitioning in CI environment.
# Run `mix help test` for more information.
config :burner, Burner.Repo,
  username: "postgres",
  password: "postgres",
  hostname: "localhost",
  database: "burner_test#{System.get_env("MIX_TEST_PARTITION")}",
  pool: Ecto.Adapters.SQL.Sandbox,
  pool_size: System.schedulers_online() * 2

# We don't run a server during test. If one is required,
# you can enable the server option below.
config :burner, BurnerWeb.Endpoint,
  http: [ip: {127, 0, 0, 1}, port: 4002],
  secret_key_base: "3a8TT6GV9Q0NaPUSPeJnghrVifZhjNlbGXZxMtUUNGFeK10IRZDoLBea9E03iNI8",
  server: false

# In test we don't send emails
config :burner, Burner.Mailer, adapter: Swoosh.Adapters.Test

# Disable swoosh api client as it is only required for production adapters
config :swoosh, :api_client, false

# Print only warnings and errors during test
config :logger, level: :warning

# Initialize plugs at runtime for faster test compilation
config :phoenix, :plug_init_mode, :runtime

# Enable helpful, but potentially expensive runtime checks
config :phoenix_live_view,
  enable_expensive_runtime_checks: true

# Sort query params output of verified routes for robust url comparisons
config :phoenix,
  sort_verified_routes_query_params: true

config :burner, disable_spawner: true

config :web_push_ex, :vapid,
  public_key:
    "BHzlQ5Uu6No83YNJra2WfBIybo0Qkm3E_9LRrYG5wvGEuVv033wOz0lSVy20Oxq8738bWa_2wwlBRJ-socpRrkg",
  subject: "mailto:jimmy@funkyboss.com",
  private_key: "889HmHgZ1e6I9Y4O73dcnS1bP3iKzo59-sOxtwKC_Ac"
