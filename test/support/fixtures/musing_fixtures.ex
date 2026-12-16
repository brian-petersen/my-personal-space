defmodule MyPersonalSpace.Fixtures.MusingFixtures do
  @moduledoc """
  This module defines test helpers for creating musing entities.
  """

  alias MyPersonalSpace.Contexts.MusingContext

  def unique_musing_title, do: "Musing #{System.unique_integer([:positive])}"

  def musing_fixture(attrs \\ %{}) do
    attrs = Map.new(attrs, fn {key, value} -> {to_string(key), value} end)
    title = attrs["title"] || unique_musing_title()
    slug = attrs["slug"] || fixture_slug(title)

    {:ok, musing} =
      attrs
      |> Map.put("title", title)
      |> Map.put("slug", slug)
      |> Map.put_new("body", "A **thought** worth keeping.")
      |> MusingContext.create_musing()

    musing
  end

  def published_musing_fixture(attrs \\ %{}) do
    musing = musing_fixture(attrs)

    {:ok, musing} = MusingContext.update_musing(musing.id, %{"status" => "published"})
    musing
  end

  defp fixture_slug(title) do
    case Slug.slugify(to_string(title), truncate: 80) do
      slug when is_binary(slug) and slug != "" -> slug
      _ -> "musing-#{System.unique_integer([:positive])}"
    end
  end
end
