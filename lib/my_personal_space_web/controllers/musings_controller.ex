defmodule MyPersonalSpaceWeb.MusingsController do
  use MyPersonalSpaceWeb, :controller

  alias MyPersonalSpace.Contexts.MusingContext
  alias MyPersonalSpace.Models.Musing
  alias MyPersonalSpaceWeb.Authentication
  alias MyPersonalSpaceWeb.ErrorHTML
  alias MyPersonalSpaceWeb.Plugs.Authenticate

  plug Authenticate when action not in [:index, :show]

  def index(conn, _params) do
    musings =
      if Authentication.signed_in?(conn) do
        MusingContext.list_musings()
      else
        MusingContext.list_published_musings()
      end

    render(conn, "index.html", musings: musings, page_title: "Musings")
  end

  def show(conn, %{"slug" => slug}) do
    case MusingContext.get_musing_by_slug(slug) do
      {:ok, %Musing{status: "draft"} = musing} ->
        if Authentication.signed_in?(conn) do
          render_musing(conn, musing)
        else
          not_found(conn)
        end

      {:ok, musing} ->
        render_musing(conn, musing)

      {:error, _} ->
        not_found(conn)
    end
  end

  def new(conn, _params) do
    changeset = Musing.build(%{})

    render(conn, "new.html",
      form: Phoenix.Component.to_form(changeset),
      autosave_url: nil,
      editor: true,
      page_title: "New musing"
    )
  end

  def create(conn, %{"musing" => params}) do
    case MusingContext.create_musing(musing_params(params)) do
      {:ok, musing} ->
        conn
        |> put_flash(:info, "Saved.")
        |> redirect(to: ~p"/musings/#{musing.id}/edit")

      {:error, changeset} ->
        conn
        |> put_flash(:error, "Failed to save musing.")
        |> render("new.html",
          form: Phoenix.Component.to_form(changeset, action: :validate),
          autosave_url: nil,
          editor: true,
          page_title: "New musing"
        )
    end
  end

  def edit(conn, %{"id" => id}) do
    case MusingContext.get_musing(id) do
      {:ok, musing} ->
        changeset = Musing.build(musing, %{})

        render(conn, "edit.html",
          form: Phoenix.Component.to_form(changeset),
          musing: musing,
          autosave_url: autosave_url(musing),
          editor: true,
          page_title: "Edit #{musing.title}"
        )

      {:error, _} ->
        not_found(conn)
    end
  end

  def update(conn, %{"id" => id, "commit" => "delete"}) do
    delete(conn, %{"id" => id})
  end

  def update(conn, %{"id" => id, "musing" => params}) do
    case MusingContext.update_musing(id, musing_params(params)) do
      {:ok, musing} ->
        conn
        |> put_flash(:info, "Saved.")
        |> redirect(to: ~p"/musings/#{musing.id}/edit")

      {:error, %Ecto.Changeset{} = changeset} ->
        musing = changeset.data

        conn
        |> put_flash(:error, "Failed to save musing.")
        |> render("edit.html",
          form: Phoenix.Component.to_form(changeset, action: :validate),
          musing: musing,
          autosave_url: autosave_url(musing),
          editor: true,
          page_title: "Edit #{musing.title}"
        )

      {:error, _} ->
        not_found(conn)
    end
  end

  def delete(conn, %{"id" => id}) do
    case MusingContext.delete_musing(id) do
      {:ok, _} ->
        conn
        |> put_flash(:info, "Musing deleted.")
        |> redirect(to: ~p"/musings")

      {:error, _} ->
        conn
        |> put_flash(:error, "Failed to delete musing.")
        |> redirect(to: ~p"/musings")
    end
  end

  def autosave(conn, %{"id" => id, "musing" => params}) do
    case MusingContext.autosave_musing(id, params) do
      {:ok, musing} ->
        json(conn, %{
          saved_at: DateTime.utc_now() |> DateTime.to_iso8601(),
          slug: musing.slug
        })

      {:error, :published} ->
        conn
        |> put_status(:conflict)
        |> json(%{error: "published musings are saved explicitly"})

      {:error, %Ecto.Changeset{}} ->
        conn
        |> put_status(:unprocessable_entity)
        |> json(%{error: "invalid musing"})

      {:error, _} ->
        conn
        |> put_status(:not_found)
        |> json(%{error: "not found"})
    end
  end

  def autosave(conn, %{"id" => _id}) do
    conn
    |> put_status(:unprocessable_entity)
    |> json(%{error: "invalid musing"})
  end

  defp musing_params(params) do
    Map.take(params, ["title", "body", "slug", "status"])
  end

  defp render_musing(conn, musing) do
    render(conn, "show.html", musing: musing, page_title: musing.title)
  end

  defp autosave_url(%Musing{status: "draft", id: id}) when is_integer(id) do
    ~p"/musings/#{id}/autosave"
  end

  defp autosave_url(_musing), do: nil

  defp not_found(conn) do
    conn
    |> put_status(:not_found)
    |> put_view(ErrorHTML)
    |> render("404.html")
  end
end
