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

    test "shows drafts to signed in visitors", %{conn: conn} do
      conn = authenticated_conn(conn)
      draft = musing_fixture(%{title: "A private draft"})

      response = conn |> get("/musings") |> html_response(200)

      assert response =~ draft.title
      assert response =~ "Draft"
      assert response =~ "New musing"
    end

    test "renders the musings heading", %{conn: conn} do
      response = conn |> get("/musings") |> html_response(200)
      assert response =~ "Musings"
      assert response =~ "Essays, notes, and things"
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
      assert response =~ "Save"
      assert response =~ ~s(name="musing[status]")
      assert response =~ "Draft"
      assert response =~ "Published"
      assert response =~ "vim-toggle"
      assert response =~ ~s(name="musing[slug]")
      refute response =~ ~s(value="delete")
    end

    test "starts with an empty slug and orders status below title and slug", %{conn: conn} do
      conn = authenticated_conn(conn)
      response = conn |> get("/musings/new") |> html_response(200)

      refute response =~ ~r/name="musing\[slug\]"\s+value="/

      title_position = :binary.match(response, ~s(name="musing[title]")) |> elem(0)
      slug_position = :binary.match(response, ~s(name="musing[slug]")) |> elem(0)
      status_position = :binary.match(response, ~s(name="musing[status]")) |> elem(0)

      assert title_position < slug_position
      assert slug_position < status_position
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
          "musing" => %{"title" => "First Draft", "body" => "Some thoughts."}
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

    test "creates a published musing when status is published", %{conn: conn} do
      conn = authenticated_conn(conn)

      conn =
        post(conn, "/musings", %{
          "musing" => %{
            "title" => "Published Now",
            "body" => "Live content.",
            "status" => "published"
          }
        })

      musing = Repo.get_by(Musing, title: "Published Now")

      assert redirected_to(conn, 302) == "/musings/#{musing.id}/edit"
      assert Phoenix.Flash.get(conn.assigns.flash, :info) =~ "Saved"
      assert musing.status == "published"
      assert musing.published_at != nil
    end

    test "re-renders the form with errors", %{conn: conn} do
      conn = authenticated_conn(conn)

      conn = post(conn, "/musings", %{"musing" => %{"title" => "", "body" => ""}})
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
      assert response =~ "Preview draft"
      assert response =~ ~s(href="/musings/#{musing.slug}")
      assert response =~ ~s(name="musing[status]")
      assert response =~ ~s(value="delete")
      assert response =~ ~s(id="musing_slug" name="musing[slug]" value="editable")
      assert response =~ "Leave blank to generate one from the title"
      assert response =~ "Markdown supported"

      markdown_position = response |> :binary.match("Markdown supported") |> elem(0)
      save_position = response |> :binary.match("Save") |> elem(0)
      assert markdown_position < save_position
    end

    test "does not autosave published musings", %{conn: conn} do
      conn = authenticated_conn(conn)
      musing = published_musing_fixture()

      response = conn |> get("/musings/#{musing.id}/edit") |> html_response(200)

      refute response =~ "/autosave"
      assert response =~ ~s(name="musing[status]")
      refute response =~ ~s(value="unpublish")
      refute response =~ ~s(value="publish")
      assert response =~ "View musing"
      assert response =~ "Changing the slug changes the live URL"
    end

    test "returns 404 for an unknown musing", %{conn: conn} do
      conn = authenticated_conn(conn)
      conn = get(conn, "/musings/999999/edit")
      assert html_response(conn, 404)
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
          "musing" => %{"title" => "After", "body" => "New **body**"}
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
          "musing" => %{"slug" => "A Better URL"}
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
        |> put("/musings/#{musing.id}", %{"musing" => %{"slug" => "New URL"}})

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

    test "publishes when status is published", %{conn: conn} do
      conn = authenticated_conn(conn)
      musing = musing_fixture(%{title: "Publish Me", body: "Body"})

      conn =
        put(conn, "/musings/#{musing.id}", %{
          "musing" => %{"title" => "Publish Me", "body" => "Body", "status" => "published"}
        })

      assert redirected_to(conn, 302) == "/musings/#{musing.id}/edit"

      updated = MusingContext.get_musing(musing.id) |> elem(1)
      assert updated.status == "published"
      assert updated.published_at != nil
    end

    test "unpublishes when status is draft", %{conn: conn} do
      conn = authenticated_conn(conn)
      musing = published_musing_fixture(%{title: "Unpublish Me", body: "Body"})

      conn =
        put(conn, "/musings/#{musing.id}", %{
          "musing" => %{"title" => "Unpublish Me", "body" => "Body", "status" => "draft"}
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
      assert response =~ "is invalid"
    end

    test "deletes when commit is delete", %{conn: conn} do
      conn = authenticated_conn(conn)
      musing = musing_fixture(%{title: "Delete Me", body: "Body"})

      conn =
        put(conn, "/musings/#{musing.id}", %{
          "musing" => %{"title" => "Delete Me", "body" => "Body"},
          "commit" => "delete"
        })

      assert redirected_to(conn, 302) == "/musings"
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

      assert redirected_to(conn, 302) == "/musings"
      assert MusingContext.get_musing(musing.id) == {:error, "Musing not found"}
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

    test "saves title and body for a draft", %{conn: conn} do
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
      assert body["slug"] == musing.slug

      updated = MusingContext.get_musing(musing.id) |> elem(1)
      assert updated.title == "Autosaved"
      assert updated.body_rendered =~ "<strong>body</strong>"
      assert updated.status == "draft"
      assert updated.slug == musing.slug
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
