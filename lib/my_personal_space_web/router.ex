defmodule MyPersonalSpaceWeb.Router do
  use Phoenix.Router

  alias MyPersonalSpace.Repo
  alias MyPersonalSpaceWeb.AuthorsController
  alias MyPersonalSpaceWeb.MusingsController
  alias MyPersonalSpaceWeb.PagesController
  alias MyPersonalSpaceWeb.Plugs.Authenticate
  alias MyPersonalSpaceWeb.QuotesController
  alias MyPersonalSpaceWeb.SearchController
  alias MyPersonalSpaceWeb.SessionsController
  alias MyPersonalSpaceWeb.SqlDashboard
  alias MyPersonalSpaceWeb.Telemetry

  import Phoenix.Controller
  import Phoenix.LiveDashboard.Router
  import Plug.Conn

  pipeline :browser do
    plug :accepts, ["html", "json"]
    plug :fetch_session
    plug :fetch_flash
    plug :protect_from_forgery
    plug :put_secure_browser_headers
  end

  pipeline :authenticated do
    plug Authenticate
  end

  pipeline :api do
    plug :accepts, ["json"]
  end

  scope "/" do
    pipe_through :browser

    get "/", PagesController, :home

    get "/search", SearchController, :search

    resources "/sessions", SessionsController,
      only: [
        :create,
        :delete,
        :new
      ],
      singleton: true

    get "/quotes.csv", QuotesController, :index_csv

    scope "/quotes", as: :quotes do
      get "/", QuotesController, :index
      get "/random", QuotesController, :random
      get "/new", QuotesController, :new

      resources "/", QuotesController, only: [:create, :edit, :update, :delete]

      scope "/authors" do
        resources "/", AuthorsController,
          param: "slug",
          only: [:index, :show]
      end

      get "/:id", QuotesController, :show
    end

    scope "/musings", as: :musings do
      get "/", MusingsController, :index
      get "/manage", MusingsController, :manage
      get "/new", MusingsController, :new
      post "/autosave", MusingsController, :autosave_new

      resources "/", MusingsController, only: [:create, :edit, :update, :delete]

      post "/:id/autosave", MusingsController, :autosave

      get "/:slug", MusingsController, :show
    end
  end

  scope "/" do
    pipe_through [:browser, :authenticated]

    live_dashboard "/dashboard",
      ecto_repos: [Repo],
      metrics: Telemetry,
      additional_pages: [
        sql_dashboard: SqlDashboard
      ]
  end
end
