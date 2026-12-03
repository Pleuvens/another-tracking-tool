# This file is responsible for configuring your application
# and its dependencies with the aid of the Config module.
#
# This configuration file is loaded before any dependency and
# is restricted to this project.

# General application configuration
import Config

config :another_tracking_tool, :scopes,
  user: [
    default: true,
    module: AnotherTrackingTool.Accounts.Scope,
    assign_key: :current_scope,
    access_path: [:user, :id],
    schema_key: :user_id,
    schema_type: :binary_id,
    schema_table: :users,
    test_data_fixture: AnotherTrackingTool.AccountsFixtures,
    test_setup_helper: :register_and_log_in_user
  ]

config :another_tracking_tool, Oban,
  engine: Oban.Engines.Basic,
  notifier: Oban.Notifiers.Postgres,
  repo: AnotherTrackingTool.Repo,
  queues: [default: 10, sync: 5, imports: 3, metadata: 5],
  plugins: [
    {Oban.Plugins.Pruner, max_age: 60 * 60 * 24 * 7},
    {Oban.Plugins.Cron,
     crontab: [
       {"0 3 * * *", AnotherTrackingTool.Providers.Tmdb.SyncGenresWorker},
       {"30 4 * * *", AnotherTrackingTool.Tracking.RequestRecommendationsWorker},
       {"0 * * * *", AnotherTrackingTool.Providers.Tmdb.SeedWorker, args: %{source: "trending"}}
     ]}
  ]

config :another_tracking_tool,
  ecto_repos: [AnotherTrackingTool.Repo],
  generators: [timestamp_type: :utc_datetime, binary_id: true]

config :another_tracking_tool, AnotherTrackingTool.Repo,
  migration_primary_key: [type: :binary_id],
  migration_foreign_key: [type: :binary_id],
  migration_timestamps: [type: :utc_datetime]

config :another_tracking_tool, AnotherTrackingTool.Tmdb,
  base_url: "https://api.themoviedb.org/3",
  language: "fr-FR"

# Configure the endpoint
config :another_tracking_tool, AnotherTrackingToolWeb.Endpoint,
  url: [host: "localhost"],
  adapter: Bandit.PhoenixAdapter,
  render_errors: [
    formats: [html: AnotherTrackingToolWeb.ErrorHTML, json: AnotherTrackingToolWeb.ErrorJSON],
    layout: false
  ],
  pubsub_server: AnotherTrackingTool.PubSub,
  live_view: [signing_salt: "qVeYtpXI"]

# Configure LiveView
config :phoenix_live_view,
  # the attribute set on all root tags. Used for Phoenix.LiveView.ColocatedCSS.
  root_tag_attribute: "phx-r"

# Configure the mailer
#
# By default it uses the "Local" adapter which stores the emails
# locally. You can see the emails in your browser, at "/dev/mailbox".
#
# For production it's recommended to configure a different adapter
# at the `config/runtime.exs`.
config :another_tracking_tool, AnotherTrackingTool.Mailer, adapter: Swoosh.Adapters.Local

# Sender for account emails; the address must be verified with the mail
# provider in production (overridden in config/runtime.exs).
config :another_tracking_tool, :mailer_from, {"AnotherTrackingTool", "contact@example.com"}

# API-based mail adapters (e.g. Resend in prod) send over Req; dev and test
# disable the API client.
config :swoosh, :api_client, Swoosh.ApiClient.Req

# Configure esbuild (the version is required)
config :esbuild,
  version: "0.25.4",
  another_tracking_tool: [
    args:
      ~w(js/app.js --bundle --target=es2022 --outdir=../priv/static/assets/js --external:/fonts/* --external:/images/* --alias:@=.),
    cd: Path.expand("../assets", __DIR__),
    env: %{"NODE_PATH" => [Path.expand("../deps", __DIR__), Mix.Project.build_path()]}
  ]

# Configure tailwind (the version is required)
config :tailwind,
  version: "4.3.0",
  another_tracking_tool: [
    args: ~w(
      --input=assets/css/app.css
      --output=priv/static/assets/css/app.css
    ),
    cd: Path.expand("..", __DIR__),
    env: %{"NODE_PATH" => [Path.expand("../deps", __DIR__), Mix.Project.build_path()]}
  ]

# Configure Elixir's Logger
config :logger, :default_formatter,
  format: "$time $metadata[$level] $message\n",
  metadata: [:request_id]

# Use Jason for JSON parsing in Phoenix
config :phoenix, :json_library, Jason

config :gettext, :default_locale, "en"

# Import environment specific config. This must remain at the bottom
# of this file so it overrides the configuration defined above.
import_config "#{config_env()}.exs"
