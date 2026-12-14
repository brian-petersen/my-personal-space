defmodule MyPersonalSpace.Contexts.MusingContext do
  import Ecto.Query

  alias MyPersonalSpace.Models.Musing
  alias MyPersonalSpace.Repo

  @max_slug_attempts 50

  def create_musing(params) do
    params = normalize_params(params)

    case Map.get(params, "slug") do
      slug when is_binary(slug) and slug != "" ->
        params |> Musing.build() |> Repo.insert()

      _ ->
        base_slug = Musing.generate_slug(Map.get(params, "title"))
        insert_with_unique_slug(params, base_slug, 1)
    end
  end

  def update_musing(id, params) do
    case get_musing(id) do
      {:ok, musing} -> musing |> Musing.build(params) |> Repo.update()
      error -> error
    end
  end

  @doc """
  Saves title and body without touching the publication status.

  Autosave is intentionally limited to drafts so a live musing only changes
  when the author explicitly saves it.
  """
  def autosave_musing(id, params) do
    with {:ok, musing} <- get_musing(id),
         :ok <- ensure_draft(musing) do
      musing
      |> Musing.build(Map.take(params, ["title", "body"]))
      |> Repo.update()
    end
  end

  def get_musing(id) do
    Musing
    |> Repo.get(id)
    |> case do
      nil -> {:error, "Musing not found"}
      musing -> {:ok, musing}
    end
  end

  def get_musing_by_slug(slug) do
    from(m in Musing, where: m.slug == ^slug, limit: 1)
    |> Repo.one()
    |> case do
      nil -> {:error, "Musing not found"}
      musing -> {:ok, musing}
    end
  end

  @doc """
  Returns published musings, newest publication first.
  """
  def list_published_musings do
    from(Musing,
      where: [status: "published"],
      order_by: [desc: :published_at]
    )
    |> Repo.all()
  end

  @doc """
  Returns every musing, most recently edited first. Used for the author view.
  """
  def list_musings do
    from(Musing, order_by: [desc: :updated_at])
    |> Repo.all()
  end

  def delete_musing(id) do
    case Repo.get(Musing, id) do
      nil -> {:error, "No musing found to delete"}
      musing -> Repo.delete(musing)
    end
  end

  defp ensure_draft(%Musing{status: "draft"}), do: :ok
  defp ensure_draft(%Musing{}), do: {:error, :published}

  defp normalize_params(params) do
    Map.new(params, fn {key, value} -> {to_string(key), value} end)
  end

  defp insert_with_unique_slug(_params, _base_slug, attempt) when attempt > @max_slug_attempts do
    {:error, Musing.build(%{})}
  end

  defp insert_with_unique_slug(params, base_slug, attempt) do
    slug = if attempt == 1, do: base_slug, else: "#{base_slug}-#{attempt}"

    case params |> Map.put("slug", slug) |> Musing.build() |> Repo.insert() do
      {:ok, musing} ->
        {:ok, musing}

      {:error, changeset} ->
        if slug_taken?(changeset) do
          insert_with_unique_slug(params, base_slug, attempt + 1)
        else
          {:error, changeset}
        end
    end
  end

  defp slug_taken?(%Ecto.Changeset{errors: errors}) do
    case Keyword.get(errors, :slug) do
      {message, _opts} -> String.contains?(message, "already been taken")
      _ -> false
    end
  end
end
