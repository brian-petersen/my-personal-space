defmodule MyPersonalSpace.Models.Quote do
  use Ecto.Schema

  alias MyPersonalSpace.Models.Author

  import Ecto.Changeset

  schema "quotes" do
    field(:text, :string)
    field(:text_rendered, :string)
    field(:source, :string)
    field(:permalink, :string)
    field(:author_name, :string, virtual: true)

    belongs_to(:author, Author)

    timestamps()
  end

  def build(struct \\ %__MODULE__{}, params) do
    struct
    |> cast(params, [:text, :author_id, :source, :author_name])
    |> validate_required([:text, :author_id])
    |> assoc_constraint(:author)
    |> validate_and_render_text()
    |> upsert_permalink()
  end

  def to_csv_map(%__MODULE__{text: text, source: source, author: %Author{name: name}}) do
    %{
      text: text,
      author: name,
      source: source
    }
  end

  defp generate_permalink() do
    16
    |> :crypto.strong_rand_bytes()
    |> Base.url_encode64(padding: false)
  end

  defp validate_and_render_text(changeset) do
    with {:ok, text} <- fetch_change(changeset, :text) do
      put_change(changeset, :text_rendered, MDEx.to_html!(text, render: [compact_html: true]))
    else
      :error ->
        changeset
    end
  end

  defp upsert_permalink(changeset) do
    permalink = get_field(changeset, :permalink)

    if permalink do
      changeset
    else
      put_change(changeset, :permalink, generate_permalink())
    end
  end
end
