defmodule MyPersonalSpaceWeb.MusingsControllerTest do
  use MyPersonalSpace.ConnCase

  import MyPersonalSpace.Fixtures.{MusingFixtures, UserFixtures}

  alias MyPersonalSpace.Contexts.MusingContext
  alias MyPersonalSpace.Models.Musing
  alias MyPersonalSpace.Repo

  describe "GET /musings" do
    test "only shows published musings to anonymous visitors", %{conn: conn} do
      published = published_musing_fixture(%{title: "A published musing"})
      _draft = musing_fixture(%{title: "A private draft"})

      response = conn |> get("/musings") |> html_response(200)

      assert response =~ published.title
      refute response =~ "A private draft"
    end

    test "hides drafts from the public archive even when signed in", %{conn: conn} do
      conn = authenticated_conn(conn)
      published = published_musing_fixture(%{title: "A published musing"})
      draft = musing_fixture(%{title: "A private draft"})

      response = conn |> get("/musings") |> html_response(200)

      assert response =~ published.title
      refute response =~ draft.title
      assert response =~ "Manage Musings"
      refute response =~ ~s(href="/musings/new")
      refute response =~ ~s(class="btn btn-outline-secondary">Manage Musings)
      refute response =~ ~s(class="btn btn-primary ml-2">New musing)
    end

    test "shows an empty state when nothing is published", %{conn: conn} do
      Repo.delete_all(Musing)

      response = conn |> get("/musings") |> html_response(200)
      assert response =~ "Nothing published yet."
    end

    test "renders the musings heading", %{conn: conn} do
      response = conn |> get("/musings") |> html_response(200)
      assert response =~ "Musings"
      assert response =~ "Essays, notes, and things"
    end
  end

  describe "GET /musings/manage" do
    test "requires authentication", %{conn: conn} do
      conn = get(conn, "/musings/manage")
      assert response(conn, 401)
    end

    test "lists drafts and published musings with counts and actions", %{conn: conn} do
      conn = authenticated_conn(conn)
      published = published_musing_fixture(%{title: "Published Post"})
      draft = musing_fixture(%{title: "Draft Post"})

      response = conn |> get("/musings/manage") |> html_response(200)

      assert response =~ "Manage Musings"
      assert response =~ published.title
      assert response =~ draft.title
      assert response =~ "Published"
      assert response =~ "Draft"
      assert response =~ ~s(href="/musings/#{published.id}/edit")
      assert response =~ ~s(href="/musings/#{draft.id}/edit")
      assert response =~ ~s(href="/musings/#{published.slug}")
      assert response =~ ~s(href="/musings/#{draft.slug}")
      assert response =~ ~s(data-method="delete")
      assert response =~ "data-confirm"
    end

    test "filters to published musings", %{conn: conn} do
      conn = authenticated_conn(conn)
      published = published_musing_fixture(%{title: "Published Post"})
      draft = musing_fixture(%{title: "Draft Post"})

      response = conn |> get("/musings/manage?status=published") |> html_response(200)

      assert response =~ published.title
      refute response =~ draft.title
    end

    test "filters to drafts", %{conn: conn} do
      conn = authenticated_conn(conn)
      published = published_musing_fixture(%{title: "Published Post"})
      draft = musing_fixture(%{title: "Draft Post"})

      response = conn |> get("/musings/manage?status=draft") |> html_response(200)

      assert response =~ draft.title
      refute response =~ published.title
    end

    test "shows an empty state when there are no musings", %{conn: conn} do
      Repo.delete_all(Musing)
      conn = authenticated_conn(conn)
      response = conn |> get("/musings/manage") |> html_response(200)

      assert response =~ "No musings yet."
      assert response =~ "Write your first musing"
    end

    test "shows an empty filter state when no musings match", %{conn: conn} do
      conn = authenticated_conn(conn)
      _draft = musing_fixture(%{title: "Draft Post"})

      response = conn |> get("/musings/manage?status=published") |> html_response(200)

      assert response =~ "No published musings yet."
      assert response =~ "Show all musings"
    end
  end

  describe "GET /musings/:slug" do
    test "renders a published musing with markdown", %{conn: conn} do
      musing =
        published_musing_fixture(%{
          title: "Rendered Musing",
          body: "# A heading\n\nSome **bold** text."
        })

      response = conn |> get("/musings/#{musing.slug}") |> html_response(200)

      assert response =~ "Rendered Musing"
      assert response =~ "<h1>A heading</h1>"
      assert response =~ "<strong>bold</strong>"
      assert response =~ "min read"
      refute response =~ "/assets/editor.js"
    end

    test "returns 404 for a draft to anonymous visitors", %{conn: conn} do
      draft = musing_fixture()

      conn = get(conn, "/musings/#{draft.slug}")
      assert html_response(conn, 404)
    end

    test "renders a draft to signed in visitors", %{conn: conn} do
      conn = authenticated_conn(conn)
      draft = musing_fixture(%{title: "My draft", body: "Draft body"})

      response = conn |> get("/musings/#{draft.slug}") |> html_response(200)

      assert response =~ "My draft"
      assert response =~ "Only you can see this"
    end

    test "shows signed in visitors only a link to the editor", %{conn: conn} do
      conn = authenticated_conn(conn)
      draft = musing_fixture(%{title: "Editable Draft"})

      response = conn |> get("/musings/#{draft.slug}") |> html_response(200)

      assert response =~ ~s(href="/musings/#{draft.id}/edit")
      refute response =~ "/publish"
      refute response =~ "/unpublish"
      refute response =~ ~s(data-confirm="Really delete this musing?")
    end

    test "returns 404 for an unknown slug", %{conn: conn} do
      conn = get(conn, "/musings/does-not-exist")
      assert html_response(conn, 404)
    end
  end

  describe "GET /musings/new" do
    test "requires authentication", %{conn: conn} do
      conn = get(conn, "/musings/new")
      assert response(conn, 401)
    end

    test "renders the editor", %{conn: conn} do
      conn = authenticated_conn(conn)
      response = conn |> get("/musings/new") |> html_response(200)

      assert response =~ "New musing"
      assert response =~ ~s(data-editor="markdown")
      assert response =~ "/assets/editor.js"
      assert response =~ "Publish"
      assert response =~ "Save Draft"
      assert response =~ "Preview"
      assert response =~ "Not saved yet"
      assert response =~ ~s(data-autosave-url="/musings/autosave")
      refute response =~ ~s(name="musing[status]")
      assert response =~ "vim-toggle"
      refute response =~ ~r/id="vim-toggle"[^>]*checked/
      assert response =~ ~s(name="musing[slug]")
      assert response =~ ~s(data-slug-input)
      assert response =~ ~s(<span class="input-group-text">/musings/</span>)
      refute response =~ "Permalink"
      refute response =~ ~s(value="delete")
    end

    test "starts with an empty slug and offers draft and publish actions", %{conn: conn} do
      conn = authenticated_conn(conn)
      response = conn |> get("/musings/new") |> html_response(200)

      refute response =~ ~r/name="musing\[slug\]"\s+value="/
      assert response =~ ~s(value="save")
      assert response =~ ~s(value="publish")
      refute response =~ ~s(value="update")

      title_position = :binary.match(response, ~s(name="musing[title]")) |> elem(0)
      slug_position = :binary.match(response, ~s(name="musing[slug]")) |> elem(0)
      assert title_position < slug_position
    end
  end

  describe "POST /musings" do
    test "requires authentication", %{conn: conn} do
      conn = post(conn, "/musings", %{"musing" => %{"title" => "Nope"}})
      assert response(conn, 401)
    end

    test "creates a draft and redirects to the editor", %{conn: conn} do
      conn = authenticated_conn(conn)

      conn =
        post(conn, "/musings", %{
          "musing" => %{
            "title" => "First Draft",
            "body" => "Some thoughts.",
            "slug" => "first-draft"
          }
        })

      musing = Repo.get_by(Musing, title: "First Draft")

      assert musing.status == "draft"
      assert redirected_to(conn, 302) == "/musings/#{musing.id}/edit"
      assert Phoenix.Flash.get(conn.assigns.flash, :info) =~ "Saved"
    end

    test "creates a draft with a manually entered slug", %{conn: conn} do
      conn = authenticated_conn(conn)

      conn =
        post(conn, "/musings", %{
          "musing" => %{
            "title" => "Manual Slug",
            "body" => "Some thoughts.",
            "slug" => "My Custom Slug!"
          }
        })

      musing = Repo.get_by(Musing, title: "Manual Slug")

      assert musing.slug == "my-custom-slug"
      assert redirected_to(conn, 302) == "/musings/#{musing.id}/edit"
    end

    test "re-renders the form when a manual slug is taken", %{conn: conn} do
      conn = authenticated_conn(conn)
      existing = musing_fixture()

      conn =
        post(conn, "/musings", %{
          "musing" => %{
            "title" => "Another Musing",
            "body" => "Some thoughts.",
            "slug" => existing.slug
          }
        })

      response = html_response(conn, 200)

      assert response =~ "has already been taken"
      refute Repo.get_by(Musing, title: "Another Musing")
    end

    test "publishes when the publish action is submitted", %{conn: conn} do
      conn = authenticated_conn(conn)

      conn =
        post(conn, "/musings", %{
          "musing" => %{
            "title" => "Published Now",
            "body" => "Live content.",
            "slug" => "published-now"
          },
          "commit" => "publish"
        })

      musing = Repo.get_by(Musing, title: "Published Now")

      assert redirected_to(conn, 302) == "/musings/#{musing.id}/edit"
      assert Phoenix.Flash.get(conn.assigns.flash, :info) =~ "Saved"
      assert musing.status == "published"
      assert musing.published_at != nil
    end

    test "saves a draft when the save draft action is submitted", %{conn: conn} do
      conn = authenticated_conn(conn)

      conn =
        post(conn, "/musings", %{
          "musing" => %{
            "title" => "Draft Action",
            "body" => "Draft content.",
            "slug" => "draft-action"
          },
          "commit" => "save"
        })

      musing = Repo.get_by(Musing, title: "Draft Action")

      assert redirected_to(conn, 302) == "/musings/#{musing.id}/edit"
      assert musing.status == "draft"
    end

    test "re-renders the form with errors", %{conn: conn} do
      conn = authenticated_conn(conn)

      conn =
        post(conn, "/musings", %{"musing" => %{"title" => "", "body" => "", "slug" => ""}})

      response = html_response(conn, 200)

      assert response =~ "New musing"
      assert response =~ "can&#39;t be blank"
      assert Phoenix.Flash.get(conn.assigns.flash, :error) =~ "Failed to save"
    end
  end

  describe "GET /musings/:id/edit" do
    test "requires authentication", %{conn: conn} do
      musing = musing_fixture()
      conn = get(conn, "/musings/#{musing.id}/edit")
      assert response(conn, 401)
    end

    test "renders the saved content and autosave URL", %{conn: conn} do
      conn = authenticated_conn(conn)
      musing = musing_fixture(%{title: "Editable", body: "Original body"})

      response = conn |> get("/musings/#{musing.id}/edit") |> html_response(200)

      assert response =~ "Editable"
      assert response =~ "Original body"
      assert response =~ "/musings/#{musing.id}/autosave"
      assert response =~ ~s(value="preview")
      assert response =~ ~s(formtarget="_blank")
      assert response =~ ~s(id="musing_slug" name="musing[slug]" value="editable")
      assert response =~ ~s(data-slug-input)
      assert response =~ "Publish"
      assert response =~ "Save Draft"
      refute response =~ ~s(name="musing[status]")
      assert response =~ ~s(value="delete")
      refute response =~ "Leave blank to generate one from the title"
      refute response =~ "Permalink"
      assert response =~ "Last edited"
      assert length(Regex.scan(~r/Last edited/, response)) == 1
      refute response =~ "Markdown supported"
      refute response =~ "Cmd"
      refute response =~ "Ctrl"
      refute response =~ ":w"
      refute response =~ "data-editor-status"
    end

    test "does not autosave published musings", %{conn: conn} do
      conn = authenticated_conn(conn)
      musing = published_musing_fixture()

      response = conn |> get("/musings/#{musing.id}/edit") |> html_response(200)

      refute response =~ "/autosave"
      refute response =~ ~s(name="musing[status]")
      assert response =~ ~s(value="update")
      assert response =~ ~s(value="unpublish")
      refute response =~ ~s(value="publish")
      refute response =~ ~s(value="save")
      assert response =~ "Update"
      assert response =~ "Preview changes"
      assert response =~ "Switch to draft"
      assert response =~ "View musing"
      assert response =~ "data-published-slug-warning"
      assert response =~ "d-none"
      assert response =~ "Changing the slug changes the live URL"
      assert response =~ ~s(badge-success)
      assert response =~ "Published"
      refute response =~ "Last edited"
    end

    test "returns 404 for an unknown musing", %{conn: conn} do
      conn = authenticated_conn(conn)
      conn = get(conn, "/musings/999999/edit")
      assert html_response(conn, 404)
    end
  end

  describe "previewing unsaved musings" do
    test "previews a new musing without saving it", %{conn: conn} do
      conn = authenticated_conn(conn)

      response =
        conn
        |> post("/musings", %{
          "musing" => %{"title" => "Preview Title", "body" => "Preview **body**"},
          "commit" => "preview"
        })
        |> html_response(200)

      assert response =~ "Previewing unsaved changes"
      assert response =~ "Preview Title"
      assert response =~ "<strong>body</strong>"
      refute response =~ ~r/href="\/musings\/\d+\/edit"/
      refute Repo.get_by(Musing, title: "Preview Title")
    end

    test "previews changes to a draft without saving them", %{conn: conn} do
      conn = authenticated_conn(conn)
      musing = musing_fixture(%{title: "Saved Title", body: "Saved body"})

      response =
        conn
        |> put("/musings/#{musing.id}", %{
          "musing" => %{"title" => "Unsaved Title", "body" => "Unsaved **body**"},
          "commit" => "preview"
        })
        |> html_response(200)

      assert response =~ "Previewing unsaved changes"
      assert response =~ "Unsaved Title"
      assert response =~ "<strong>body</strong>"

      unchanged = MusingContext.get_musing(musing.id) |> elem(1)
      assert unchanged.title == "Saved Title"
      assert unchanged.body == "Saved body"
    end

    test "previews changes to a published musing without changing the live version", %{conn: conn} do
      conn = authenticated_conn(conn)
      musing = published_musing_fixture(%{title: "Live Title", body: "Live body"})

      response =
        conn
        |> put("/musings/#{musing.id}", %{
          "musing" => %{"title" => "New Title", "body" => "New body"},
          "commit" => "preview"
        })
        |> html_response(200)

      assert response =~ "Previewing unsaved changes"
      assert response =~ "New Title"
      refute response =~ "Live Title"

      unchanged = MusingContext.get_musing(musing.id) |> elem(1)
      assert unchanged.title == "Live Title"
      assert unchanged.status == "published"
    end

    test "requires authentication to preview", %{conn: conn} do
      conn =
        post(conn, "/musings", %{
          "musing" => %{"title" => "Nope", "body" => "Nope"},
          "commit" => "preview"
        })

      assert response(conn, 401)
    end
  end

  describe "PUT /musings/:id" do
    test "requires authentication", %{conn: conn} do
      musing = musing_fixture()

      conn =
        put(conn, "/musings/#{musing.id}", %{"musing" => %{"title" => "Hacked"}})

      assert response(conn, 401)
    end

    test "updates a draft and stays in the editor", %{conn: conn} do
      conn = authenticated_conn(conn)
      musing = musing_fixture(%{title: "Before", body: "Old"})

      conn =
        put(conn, "/musings/#{musing.id}", %{
          "musing" => %{"title" => "After", "body" => "New **body**"},
          "commit" => "save"
        })

      assert redirected_to(conn, 302) == "/musings/#{musing.id}/edit"

      updated = MusingContext.get_musing(musing.id) |> elem(1)
      assert updated.title == "After"
      assert updated.body_rendered =~ "<strong>body</strong>"
      assert updated.status == "draft"
    end

    test "changes the slug", %{conn: conn} do
      conn = authenticated_conn(conn)
      musing = musing_fixture(%{title: "Slug Change", body: "Body"})

      conn =
        put(conn, "/musings/#{musing.id}", %{
          "musing" => %{"slug" => "A Better URL"},
          "commit" => "save"
        })

      assert redirected_to(conn, 302) == "/musings/#{musing.id}/edit"

      updated = MusingContext.get_musing(musing.id) |> elem(1)
      assert updated.slug == "a-better-url"
    end

    test "saves a published slug change and stays in the editor", %{conn: conn} do
      musing = published_musing_fixture(%{title: "Old URL", body: "Body"})

      conn =
        conn
        |> authenticated_conn()
        |> put("/musings/#{musing.id}", %{
          "musing" => %{"slug" => "New URL"},
          "commit" => "update"
        })

      assert redirected_to(conn, 302) == "/musings/#{musing.id}/edit"

      updated = MusingContext.get_musing(musing.id) |> elem(1)
      assert updated.slug == "new-url"
      assert updated.status == "published"
    end

    test "re-renders the form with an error when the slug is taken", %{conn: conn} do
      conn = authenticated_conn(conn)
      first = musing_fixture(%{title: "First Slug"})
      second = musing_fixture(%{title: "Second Slug"})

      conn =
        put(conn, "/musings/#{second.id}", %{"musing" => %{"slug" => first.slug}})

      response = html_response(conn, 200)

      assert response =~ "has already been taken"
      assert MusingContext.get_musing(second.id) |> elem(1) |> Map.get(:slug) == second.slug
    end

    test "publishes when the publish action is submitted", %{conn: conn} do
      conn = authenticated_conn(conn)
      musing = musing_fixture(%{title: "Publish Me", body: "Body"})

      conn =
        put(conn, "/musings/#{musing.id}", %{
          "musing" => %{"title" => "Publish Me", "body" => "Body"},
          "commit" => "publish"
        })

      assert redirected_to(conn, 302) == "/musings/#{musing.id}/edit"

      updated = MusingContext.get_musing(musing.id) |> elem(1)
      assert updated.status == "published"
      assert updated.published_at != nil
    end

    test "updates a published musing when the update action is submitted", %{conn: conn} do
      conn = authenticated_conn(conn)
      musing = published_musing_fixture(%{title: "Published", body: "Body"})

      conn =
        put(conn, "/musings/#{musing.id}", %{
          "musing" => %{"title" => "Updated", "body" => "Body"},
          "commit" => "update"
        })

      assert redirected_to(conn, 302) == "/musings/#{musing.id}/edit"

      updated = MusingContext.get_musing(musing.id) |> elem(1)
      assert updated.title == "Updated"
      assert updated.status == "published"
      assert updated.published_at == musing.published_at
    end

    test "unpublishes when the switch to draft action is submitted", %{conn: conn} do
      conn = authenticated_conn(conn)
      musing = published_musing_fixture(%{title: "Unpublish Me", body: "Body"})

      conn =
        put(conn, "/musings/#{musing.id}", %{
          "musing" => %{"title" => "Unpublish Me", "body" => "Body"},
          "commit" => "unpublish"
        })

      assert redirected_to(conn, 302) == "/musings/#{musing.id}/edit"

      updated = MusingContext.get_musing(musing.id) |> elem(1)
      assert updated.status == "draft"
      assert updated.published_at == nil
    end

    test "rejects an unknown status", %{conn: conn} do
      conn = authenticated_conn(conn)
      musing = musing_fixture(%{title: "Bad Status"})

      conn =
        put(conn, "/musings/#{musing.id}", %{
          "musing" => %{"title" => "Bad Status", "body" => "Body", "status" => "archived"}
        })

      response = html_response(conn, 200)
      assert response =~ "Failed to save musing"
      assert MusingContext.get_musing(musing.id) |> elem(1) |> Map.get(:status) == "draft"
    end

    test "deletes when commit is delete", %{conn: conn} do
      conn = authenticated_conn(conn)
      musing = musing_fixture(%{title: "Delete Me", body: "Body"})

      conn =
        put(conn, "/musings/#{musing.id}", %{
          "musing" => %{"title" => "Delete Me", "body" => "Body"},
          "commit" => "delete"
        })

      assert redirected_to(conn, 302) == "/musings/manage"
      assert Phoenix.Flash.get(conn.assigns.flash, :info) =~ "Musing deleted"
      assert MusingContext.get_musing(musing.id) == {:error, "Musing not found"}
    end
  end

  describe "DELETE /musings/:id" do
    test "requires authentication", %{conn: conn} do
      musing = musing_fixture()
      conn = delete(conn, "/musings/#{musing.id}")
      assert response(conn, 401)
    end

    test "deletes the musing", %{conn: conn} do
      conn = authenticated_conn(conn)
      musing = musing_fixture()

      conn = delete(conn, "/musings/#{musing.id}")

      assert redirected_to(conn, 302) == "/musings/manage"
      assert MusingContext.get_musing(musing.id) == {:error, "Musing not found"}
    end
  end

  describe "POST /musings/autosave" do
    test "requires authentication", %{conn: conn} do
      conn =
        post(conn, "/musings/autosave", %{
          "musing" => %{"title" => "Nope", "body" => "Nope"}
        })

      assert response(conn, 401)
    end

    test "creates a draft and returns its id and slug", %{conn: conn} do
      conn =
        conn
        |> authenticated_conn()
        |> put_req_header("accept", "application/json")

      conn =
        post(conn, "/musings/autosave", %{
          "musing" => %{
            "title" => "Autosaved Draft",
            "body" => "Some **text**",
            "slug" => "autosaved-draft"
          }
        })

      body = json_response(conn, 200)
      assert body["saved_at"]
      assert body["id"]
      assert body["slug"] == "autosaved-draft"

      musing = Repo.get(Musing, body["id"])
      assert musing.title == "Autosaved Draft"
      assert musing.status == "draft"
      assert musing.body_rendered =~ "<strong>text</strong>"
    end

    test "accepts a custom slug when creating a draft", %{conn: conn} do
      conn =
        conn
        |> authenticated_conn()
        |> put_req_header("accept", "application/json")

      conn =
        post(conn, "/musings/autosave", %{
          "musing" => %{
            "title" => "Custom Slug Draft",
            "body" => "Body",
            "slug" => "My Custom Slug"
          }
        })

      body = json_response(conn, 200)
      assert body["slug"] == "my-custom-slug"
      assert Repo.get_by(Musing, slug: "my-custom-slug")
    end

    test "returns 422 when the content is invalid", %{conn: conn} do
      conn =
        conn
        |> authenticated_conn()
        |> put_req_header("accept", "application/json")

      conn =
        post(conn, "/musings/autosave", %{
          "musing" => %{"title" => "", "body" => "", "slug" => ""}
        })

      assert json_response(conn, 422)
    end

    test "returns slug errors when creating with a taken slug", %{conn: conn} do
      _existing = musing_fixture(%{slug: "taken-slug"})

      conn =
        conn
        |> authenticated_conn()
        |> put_req_header("accept", "application/json")

      conn =
        post(conn, "/musings/autosave", %{
          "musing" => %{
            "title" => "Duplicate Slug",
            "body" => "Body",
            "slug" => "taken-slug"
          }
        })

      assert %{"errors" => %{"slug" => ["has already been taken"]}} = json_response(conn, 422)
    end
  end

  describe "POST /musings/:id/autosave" do
    test "requires authentication", %{conn: conn} do
      musing = musing_fixture()

      conn =
        post(conn, "/musings/#{musing.id}/autosave", %{
          "musing" => %{"title" => "Nope", "body" => "Nope"}
        })

      assert response(conn, 401)
    end

    test "saves title, body, and slug for a draft", %{conn: conn} do
      conn =
        conn
        |> authenticated_conn()
        |> put_req_header("accept", "application/json")

      musing = musing_fixture(%{title: "Before", body: "Old"})

      conn =
        post(conn, "/musings/#{musing.id}/autosave", %{
          "musing" => %{
            "title" => "Autosaved",
            "body" => "New **body**",
            "slug" => "sneaky-slug"
          }
        })

      body = json_response(conn, 200)
      assert body["saved_at"]
      assert body["slug"] == "sneaky-slug"

      updated = MusingContext.get_musing(musing.id) |> elem(1)
      assert updated.title == "Autosaved"
      assert updated.body_rendered =~ "<strong>body</strong>"
      assert updated.status == "draft"
      assert updated.slug == "sneaky-slug"
    end

    test "returns slug errors when autosaving a taken slug", %{conn: conn} do
      first = musing_fixture(%{slug: "first-slug"})
      musing = musing_fixture(%{slug: "second-slug"})

      conn =
        conn
        |> authenticated_conn()
        |> put_req_header("accept", "application/json")

      conn =
        post(conn, "/musings/#{musing.id}/autosave", %{
          "musing" => %{"slug" => first.slug}
        })

      assert %{"errors" => %{"slug" => ["has already been taken"]}} = json_response(conn, 422)
      assert MusingContext.get_musing(musing.id) |> elem(1) |> Map.get(:slug) == "second-slug"
    end

    test "returns 409 for a published musing", %{conn: conn} do
      conn =
        conn
        |> authenticated_conn()
        |> put_req_header("accept", "application/json")

      musing = published_musing_fixture()

      conn =
        post(conn, "/musings/#{musing.id}/autosave", %{
          "musing" => %{"title" => "Changed", "body" => "Changed"}
        })

      assert json_response(conn, 409)
      assert MusingContext.get_musing(musing.id) |> elem(1) |> Map.get(:title) == musing.title
    end

    test "returns 422 when the content is invalid", %{conn: conn} do
      conn =
        conn
        |> authenticated_conn()
        |> put_req_header("accept", "application/json")

      musing = musing_fixture()

      conn =
        post(conn, "/musings/#{musing.id}/autosave", %{
          "musing" => %{"title" => "", "body" => ""}
        })

      assert json_response(conn, 422)
    end
  end
end
