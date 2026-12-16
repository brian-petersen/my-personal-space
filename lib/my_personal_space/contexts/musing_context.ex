defmodule MyPersonalSpace.Contexts.MusingContext do
  import Ecto.Query

  alias MyPersonalSpace.Models.Musing
  alias MyPersonalSpace.Repo

  def create_musing(params) do
    params
    |> normalize_params()
    |> Musing.build()
    |> Repo.insert()
  end

  def update_musing(id, params) do
    case get_musing(id) do
      {:ok, musing} -> musing |> Musing.build(params) |> Repo.update()
      error -> error
    end
  end

  @doc """
  Saves title, body, and slug without touching the publication status.

  Autosave is intentionally limited to drafts so a live musing only changes
  when the author explicitly saves it.
  """
  def autosave_musing(id, params) do
    with {:ok, musing} <- get_musing(id),
         :ok <- ensure_draft(musing) do
      musing
      |> Musing.build(Map.take(params, ["title", "body", "slug"]))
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
  Returns musings, most recently edited first. Optionally filters by status.
  Used for the author view.
  """
  def list_musings(status \\ nil) do
    from(Musing, order_by: [desc: :updated_at])
    |> filter_by_status(status)
    |> Repo.all()
  end

  @doc """
  Returns counts of musings by status for the author view.
  """
  def musing_counts do
    counts =
      from(m in Musing, group_by: m.status, select: {m.status, count(m.id)})
      |> Repo.all()
      |> Map.new()

    published = Map.get(counts, "published", 0)
    draft = Map.get(counts, "draft", 0)

    %{all: published + draft, published: published, draft: draft}
  end

  defp filter_by_status(query, status) when status in ["published", "draft"] do
    where(query, [m], m.status == ^status)
  end

  defp filter_by_status(query, _status), do: query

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
end
