defmodule MyPersonalSpaceWeb.MusingsController do
  use MyPersonalSpaceWeb, :controller

  alias MyPersonalSpace.Contexts.MusingContext
  alias MyPersonalSpace.Models.Musing
  alias MyPersonalSpaceWeb.Authentication
  alias MyPersonalSpaceWeb.ErrorHTML
  alias MyPersonalSpaceWeb.Plugs.Authenticate

  plug Authenticate when action not in [:index, :show]

  def index(conn, _params) do
    musings = MusingContext.list_published_musings()

    render(conn, "index.html", musings: musings, page_title: "Musings")
  end

  def manage(conn, params) do
    status = if params["status"] in ["published", "draft"], do: params["status"]

    render(conn, "manage.html",
      musings: MusingContext.list_musings(status),
      counts: MusingContext.musing_counts(),
      current_status: status,
      page_title: "Manage Musings"
    )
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
      autosave_url: ~p"/musings/autosave",
      editor: true,
      page_title: "New musing"
    )
  end

  def create(conn, %{"commit" => "preview", "musing" => params}) do
    render_preview(conn, preview_musing(%Musing{}, params))
  end

  def create(conn, %{"musing" => params} = request_params) do
    params = params |> musing_params() |> apply_commit_status(request_params["commit"], :create)

    case MusingContext.create_musing(params) do
      {:ok, musing} ->
        conn
        |> put_flash(:info, "Saved.")
        |> redirect(to: ~p"/musings/#{musing.id}/edit")

      {:error, changeset} ->
        conn
        |> put_flash(:error, "Failed to save musing.")
        |> render("new.html",
          form: Phoenix.Component.to_form(changeset, action: :validate),
          autosave_url: ~p"/musings/autosave",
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

  def update(conn, %{"id" => id, "commit" => "preview", "musing" => params}) do
    case MusingContext.get_musing(id) do
      {:ok, musing} -> render_preview(conn, preview_musing(musing, params))
      {:error, _} -> not_found(conn)
    end
  end

  def update(conn, %{"id" => id, "musing" => params} = request_params) do
    params = params |> musing_params() |> apply_commit_status(request_params["commit"], :update)

    case MusingContext.update_musing(id, params) do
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
        |> redirect(to: ~p"/musings/manage")

      {:error, _} ->
        conn
        |> put_flash(:error, "Failed to delete musing.")
        |> redirect(to: ~p"/musings/manage")
    end
  end

  def autosave_new(conn, %{"musing" => params}) do
    params = Map.take(params, ["title", "body", "slug"])

    case MusingContext.create_musing(params) do
      {:ok, musing} ->
        json(conn, %{
          saved_at: DateTime.utc_now() |> DateTime.to_iso8601(),
          id: musing.id,
          slug: musing.slug
        })

      {:error, %Ecto.Changeset{} = changeset} ->
        conn
        |> put_status(:unprocessable_entity)
        |> json(%{error: "invalid musing", errors: changeset_errors(changeset)})

      {:error, _} ->
        conn
        |> put_status(:unprocessable_entity)
        |> json(%{error: "invalid musing"})
    end
  end

  def autosave_new(conn, _params) do
    conn
    |> put_status(:unprocessable_entity)
    |> json(%{error: "invalid musing"})
  end

  def autosave(conn, %{"id" => id, "musing" => params}) do
    case MusingContext.autosave_musing(id, params) do
      {:ok, musing} ->
        json(conn, %{
          saved_at: DateTime.utc_now() |> DateTime.to_iso8601(),
          id: musing.id,
          slug: musing.slug
        })

      {:error, :published} ->
        conn
        |> put_status(:conflict)
        |> json(%{error: "published musings are saved explicitly"})

      {:error, %Ecto.Changeset{} = changeset} ->
        conn
        |> put_status(:unprocessable_entity)
        |> json(%{error: "invalid musing", errors: changeset_errors(changeset)})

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

  defp changeset_errors(%Ecto.Changeset{errors: errors}) do
    Enum.reduce(errors, %{}, fn {field, {message, _opts}}, acc ->
      Map.update(acc, to_string(field), [message], &(&1 ++ [message]))
    end)
  end

  defp apply_commit_status(params, "publish", _action),
    do: Map.put(params, "status", "published")

  defp apply_commit_status(params, "save", :create),
    do: Map.put(params, "status", "draft")

  defp apply_commit_status(params, "save", :update),
    do: Map.put(params, "status", "draft")

  defp apply_commit_status(params, "update", :update),
    do: Map.put(params, "status", "published")

  defp apply_commit_status(params, "unpublish", :update),
    do: Map.put(params, "status", "draft")

  defp apply_commit_status(params, _commit, _action), do: params

  defp render_musing(conn, musing) do
    render(conn, "show.html", musing: musing, preview: false, page_title: musing.title)
  end

  defp render_preview(conn, musing) do
    render(conn, "show.html",
      musing: musing,
      preview: true,
      page_title: "Preview: #{musing.title}"
    )
  end

  defp preview_musing(musing, params) do
    musing
    |> Musing.build(musing_params(params))
    |> Ecto.Changeset.apply_changes()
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
