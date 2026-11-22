defmodule MyPersonalSpace.Contexts.QuoteContext do
  import Ecto.Query

  alias MyPersonalSpace.Contexts.AuthorContext
  alias MyPersonalSpace.Models.{Author, Quote}
  alias MyPersonalSpace.Repo

  def create_quote(params) do
    Repo.transaction(fn ->
      with {:ok, params} <- resolve_author(params),
           {:ok, quote} <- params |> Quote.build() |> Repo.insert() do
        quote
      else
        {:error, changeset} -> Repo.rollback(changeset)
      end
    end)
  end

  def update_quote(quote_id, params) do
    case get_quote(quote_id) do
      {:ok, quote} ->
        Repo.transaction(fn ->
          with {:ok, params} <- resolve_author(params),
               {:ok, quote} <- quote |> Quote.build(params) |> Repo.update() do
            quote
          else
            {:error, changeset} -> Repo.rollback(changeset)
          end
        end)

      error ->
        error
    end
  end

  def get_quote(quote_id) do
    Quote
    |> Repo.get(quote_id)
    |> case do
      nil -> {:error, "Quote not found"}
      quote -> {:ok, Repo.preload(quote, :author)}
    end
  end

  def get_quote_by_permalink(permalink) do
    from(q in Quote,
      where: q.permalink == ^permalink,
      preload: [:author],
      limit: 1
    )
    |> Repo.one()
    |> case do
      nil -> {:error, "Quote not found"}
      quote -> {:ok, quote}
    end
  end

  def get_random_quote() do
    query =
      from(q in Quote,
        join: a in assoc(q, :author),
        order_by: fragment("random()"),
        limit: 1,
        preload: [author: a]
      )

    Repo.one(query)
  end

  @doc """
  Returns all quotes sorted by inserted at with their author preloaded.
  """
  def list_quotes() do
    query =
      from(Quote,
        preload: [:author],
        order_by: [desc: :inserted_at]
      )

    Repo.all(query)
  end

  @doc """
  Returns all quotes sorted by inserted at for an author.
  """
  def list_quotes_by_author(%Author{id: author_id}) do
    list_quotes_by_author(author_id)
  end

  def list_quotes_by_author(author_id) do
    query =
      from(q in Quote,
        where: q.author_id == ^author_id,
        order_by: [desc: :inserted_at]
      )

    Repo.all(query)
  end

  def delete_quote_by_id(id) do
    case Repo.get(Quote, id) do
      nil -> {:error, "No quote found to delete"}
      q -> Repo.delete(q)
    end
  end

  defp resolve_author(%{"author_name" => name} = params) when is_binary(name) do
    name = String.trim(name)

    if name == "" do
      {:error,
       params
       |> Quote.build()
       |> Ecto.Changeset.add_error(:author_name, "can't be blank")}
    else
      case AuthorContext.find_or_create_by_name(name) do
        {:ok, author} ->
          {:ok, Map.put(params, "author_id", author.id)}

        {:error, _changeset} ->
          {:error,
           params
           |> Quote.build()
           |> Ecto.Changeset.add_error(:author_name, "could not be saved")}
      end
    end
  end

  defp resolve_author(params), do: {:ok, params}
end
