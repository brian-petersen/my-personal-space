defmodule MyPersonalSpace.Fixtures.MusingFixtures do
  @moduledoc """
  This module defines test helpers for creating musing entities.
  """

  alias MyPersonalSpace.Contexts.MusingContext

  def unique_musing_title, do: "Musing #{System.unique_integer([:positive])}"

  def musing_fixture(attrs \\ %{}) do
    {:ok, musing} =
      attrs
      |> Enum.into(%{
        title: unique_musing_title(),
        body: "A **thought** worth keeping."
      })
      |> MusingContext.create_musing()

    musing
  end

  def published_musing_fixture(attrs \\ %{}) do
    musing = musing_fixture(attrs)

    {:ok, musing} = MusingContext.update_musing(musing.id, %{"status" => "published"})
    musing
  end
end
