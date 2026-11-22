defmodule MyPersonalSpace.Contexts.AuthorContext do
  import Ecto.Query

  alias MyPersonalSpace.Models.Author
  alias MyPersonalSpace.Repo

  def create_author(params) do
    params
    |> Author.build()
    |> Repo.insert()
  end

  def find_or_create_by_name(name) when is_binary(name) do
    name = String.trim(name)
    slug = Author.generate_slug(name)

    case get_author_by_slug(slug) do
      nil ->
        case create_author(%{name: name}) do
          {:ok, author} ->
            {:ok, author}

          {:error, changeset} ->
            {:error, changeset}
        end

      author ->
        {:ok, author}
    end
  end

  def get_author_by_slug(slug) do
    query =
      from(u in Author,
        where: u.slug == ^slug
      )

    Repo.one(query)
  end

  def list_authors_sorted do
    query =
      from(a in Author,
        order_by: a.name
      )

    Repo.all(query)
  end
end
