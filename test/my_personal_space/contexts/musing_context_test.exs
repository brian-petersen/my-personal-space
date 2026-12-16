defmodule MyPersonalSpace.Contexts.MusingContextTest do
  use MyPersonalSpace.DataCase

  import MyPersonalSpace.Fixtures.MusingFixtures

  alias MyPersonalSpace.Contexts.MusingContext
  alias MyPersonalSpace.Models.Musing

  describe "build/2" do
    test "does not derive the slug from the title" do
      changeset = Musing.build(%{"title" => "Hello There", "body" => "Body"})

      assert Ecto.Changeset.get_field(changeset, :slug) == nil
      assert %{slug: ["can't be blank"]} = errors_on(changeset)
    end
  end

  describe "create_musing/1" do
    test "creates a draft with rendered markdown and an excerpt" do
      {:ok, musing} =
        MusingContext.create_musing(%{
          "title" => "Hello There",
          "body" => "# Heading\n\nSome **bold** text.",
          "slug" => "hello-there"
        })

      assert musing.status == "draft"
      assert musing.slug == "hello-there"
      assert musing.published_at == nil
      assert musing.body_rendered =~ "<h1>"
      assert musing.body_rendered =~ "<strong>bold</strong>"
      assert musing.excerpt =~ "Heading Some bold text"
    end

    test "keeps the slug stable when a title changes" do
      musing = musing_fixture(%{title: "Original Title"})

      {:ok, updated} =
        MusingContext.update_musing(musing.id, %{"title" => "A New Title"})

      assert updated.slug == musing.slug
    end

    test "uses and normalizes a manually entered slug" do
      {:ok, musing} =
        MusingContext.create_musing(%{
          "title" => "Manual Slug",
          "body" => "Body",
          "slug" => "My Custom Slug!"
        })

      assert musing.slug == "my-custom-slug"
    end

    test "requires a slug" do
      assert {:error, changeset} =
               MusingContext.create_musing(%{
                 "title" => "Blank Slug",
                 "body" => "Body",
                 "slug" => "   "
               })

      assert %{slug: ["can't be blank"]} = errors_on(changeset)
    end

    test "returns an error when a slug is already taken" do
      {:ok, _first} =
        MusingContext.create_musing(%{
          "title" => "First",
          "body" => "One",
          "slug" => "shared-slug"
        })

      assert {:error, changeset} =
               MusingContext.create_musing(%{
                 "title" => "Second",
                 "body" => "Two",
                 "slug" => "shared-slug"
               })

      assert %{slug: ["has already been taken"]} = errors_on(changeset)
    end

    test "rejects reserved slugs" do
      assert {:error, changeset} =
               MusingContext.create_musing(%{
                 "title" => "New",
                 "body" => "Body",
                 "slug" => "new"
               })

      assert %{slug: ["is reserved"]} = errors_on(changeset)
    end

    test "rejects the manage reserved slug" do
      assert {:error, changeset} =
               MusingContext.create_musing(%{
                 "title" => "Manage",
                 "body" => "Body",
                 "slug" => "manage"
               })

      assert %{slug: ["is reserved"]} = errors_on(changeset)
    end

    test "updates the slug and rejects clearing it" do
      musing = musing_fixture(%{title: "Original Title"})

      {:ok, updated} =
        MusingContext.update_musing(musing.id, %{"slug" => "A New Slug"})

      assert updated.slug == "a-new-slug"

      assert {:error, changeset} =
               MusingContext.update_musing(musing.id, %{
                 "title" => "Regenerated Title",
                 "slug" => ""
               })

      assert %{slug: ["can't be blank"]} = errors_on(changeset)
    end

    test "returns an error when updating to a taken slug" do
      first = musing_fixture(%{title: "First Musing"})
      second = musing_fixture(%{title: "Second Musing"})

      assert {:error, changeset} =
               MusingContext.update_musing(second.id, %{"slug" => first.slug})

      assert %{slug: ["has already been taken"]} = errors_on(changeset)
    end

    test "validates title, body, and slug" do
      assert {:error, changeset} =
               MusingContext.create_musing(%{"title" => "", "body" => "", "slug" => ""})

      assert %{title: ["can't be blank"], body: ["can't be blank"], slug: ["can't be blank"]} =
               errors_on(changeset)
    end
  end

  describe "status handling" do
    test "publishes and unpublishes a musing" do
      musing = musing_fixture()

      assert {:ok, published} =
               MusingContext.update_musing(musing.id, %{"status" => "published"})

      assert published.status == "published"
      assert published.published_at != nil

      assert {:ok, unpublished} =
               MusingContext.update_musing(musing.id, %{"status" => "draft"})

      assert unpublished.status == "draft"
      assert unpublished.published_at == nil

      assert {:ok, republished} =
               MusingContext.update_musing(musing.id, %{"status" => "published"})

      assert republished.published_at != nil
    end

    test "keeps the original publication time when editing a published musing" do
      musing = published_musing_fixture()

      assert {:ok, updated} =
               MusingContext.update_musing(musing.id, %{
                 "title" => "A new title",
                 "status" => "published"
               })

      assert updated.published_at == musing.published_at
    end

    test "rejects an unknown status" do
      musing = musing_fixture()

      assert {:error, changeset} =
               MusingContext.update_musing(musing.id, %{"status" => "archived"})

      assert %{status: ["is invalid"]} = errors_on(changeset)
    end
  end

  describe "autosave_musing/2" do
    test "updates a draft without changing its status" do
      musing = musing_fixture(%{title: "Draft title", body: "Draft body"})

      assert {:ok, autosaved} =
               MusingContext.autosave_musing(musing.id, %{
                 "title" => "New title",
                 "body" => "New **body**",
                 "slug" => "new-slug"
               })

      assert autosaved.title == "New title"
      assert autosaved.body == "New **body**"
      assert autosaved.slug == "new-slug"
      assert autosaved.body_rendered =~ "<strong>body</strong>"
      assert autosaved.status == "draft"
    end

    test "rejects an invalid autosaved slug" do
      musing = musing_fixture()
      other = musing_fixture()

      assert {:error, changeset} =
               MusingContext.autosave_musing(musing.id, %{"slug" => other.slug})

      assert %{slug: ["has already been taken"]} = errors_on(changeset)
    end

    test "refuses to autosave a published musing" do
      musing = published_musing_fixture()

      assert {:error, :published} =
               MusingContext.autosave_musing(musing.id, %{"body" => "Changed"})
    end

    test "returns validation errors instead of overwriting with an empty title" do
      musing = musing_fixture()

      assert {:error, %Ecto.Changeset{}} =
               MusingContext.autosave_musing(musing.id, %{"title" => "", "body" => "Body"})
    end
  end

  describe "listing musings" do
    test "list_published_musings/0 excludes drafts" do
      published = published_musing_fixture()
      draft = musing_fixture()

      ids = MusingContext.list_published_musings() |> Enum.map(& &1.id)

      assert published.id in ids
      refute draft.id in ids
    end

    test "list_musings/0 includes drafts" do
      musing = musing_fixture()

      ids = MusingContext.list_musings() |> Enum.map(& &1.id)
      assert musing.id in ids
    end

    test "list_musings/1 filters by status" do
      published = published_musing_fixture()
      draft = musing_fixture()

      published_ids = MusingContext.list_musings("published") |> Enum.map(& &1.id)
      draft_ids = MusingContext.list_musings("draft") |> Enum.map(& &1.id)
      all_ids = MusingContext.list_musings() |> Enum.map(& &1.id)

      assert published.id in published_ids
      refute draft.id in published_ids
      assert draft.id in draft_ids
      refute published.id in draft_ids
      assert published.id in all_ids
      assert draft.id in all_ids
    end

    test "musing_counts/0 counts by status" do
      before = MusingContext.musing_counts()
      _published = published_musing_fixture()
      _draft = musing_fixture()

      assert MusingContext.musing_counts() == %{
               all: before.all + 2,
               published: before.published + 1,
               draft: before.draft + 1
             }
    end
  end
end
