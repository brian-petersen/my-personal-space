defmodule MyPersonalSpace.Models.Musing do
  use Ecto.Schema

  import Ecto.Changeset

  alias MyPersonalSpace.Markdown

  @statuses ~w(draft published)
  @excerpt_length 200
  @reserved_slugs ~w(new manage)

  schema "musings" do
    field(:title, :string)
    field(:slug, :string)
    field(:body, :string)
    field(:body_rendered, :string)
    field(:excerpt, :string)
    field(:status, :string, default: "draft")
    field(:published_at, :utc_datetime)

    timestamps()
  end

  def build(struct \\ %__MODULE__{}, params) do
    struct
    |> cast(params, [:title, :body, :slug, :status])
    |> validate_required([:title, :body, :slug])
    |> validate_length(:title, max: 200)
    |> validate_inclusion(:status, @statuses)
    |> normalize_slug()
    |> validate_slug()
    |> unique_constraint(:slug)
    |> render_body()
    |> derive_excerpt()
    |> sync_published_at()
  end

  defp slugify(value) do
    case Slug.slugify(String.trim(value), truncate: 80) do
      slug when is_binary(slug) -> slug
      _ -> ""
    end
  end

  defp normalize_slug(changeset) do
    case fetch_change(changeset, :slug) do
      {:ok, slug} when is_binary(slug) ->
        put_change(changeset, :slug, blank_to_nil(slugify(slug)))

      _ ->
        changeset
    end
  end

  defp blank_to_nil(""), do: nil
  defp blank_to_nil(slug), do: slug

  defp validate_slug(changeset) do
    changeset =
      changeset
      |> validate_length(:slug, max: 80)
      |> validate_format(:slug, ~r/^[a-z0-9]+(?:-[a-z0-9]+)*$/,
        message: "can only contain lowercase letters, numbers, and hyphens"
      )

    case get_field(changeset, :slug) do
      slug when slug in @reserved_slugs -> add_error(changeset, :slug, "is reserved")
      _ -> changeset
    end
  end

  defp render_body(changeset) do
    case fetch_change(changeset, :body) do
      {:ok, body} -> put_change(changeset, :body_rendered, Markdown.render(body))
      :error -> changeset
    end
  end

  defp derive_excerpt(changeset) do
    case get_field(changeset, :body_rendered) do
      nil -> changeset
      html -> put_change(changeset, :excerpt, excerpt(html))
    end
  end

  defp sync_published_at(changeset) do
    case {get_field(changeset, :status), get_field(changeset, :published_at)} do
      {"published", nil} ->
        now = DateTime.utc_now() |> DateTime.truncate(:second)
        put_change(changeset, :published_at, now)

      {"draft", published_at} when not is_nil(published_at) ->
        put_change(changeset, :published_at, nil)

      _ ->
        changeset
    end
  end

  defp excerpt(html) do
    text = Markdown.plain_text(html)

    if String.length(text) > @excerpt_length do
      truncated =
        text
        |> String.slice(0, @excerpt_length)
        |> String.replace(~r/\s+\S*$/, "")

      truncated = if truncated == "", do: String.slice(text, 0, @excerpt_length), else: truncated

      truncated <> "…"
    else
      text
    end
  end
end
