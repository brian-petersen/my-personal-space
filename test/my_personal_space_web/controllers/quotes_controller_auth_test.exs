defmodule MyPersonalSpaceWeb.QuotesControllerAuthTest do
  use MyPersonalSpace.ConnCase

  import MyPersonalSpace.Fixtures.{AuthorFixtures, QuoteFixtures, UserFixtures}

  alias MyPersonalSpace.Models.{Author, Quote}
  alias MyPersonalSpace.Repo

  describe "GET /quotes/new (new quote form)" do
    test "returns 401 when not authenticated", %{conn: conn} do
      conn = get(conn, "/quotes/new")
      assert response(conn, 401) =~ "Not authorized"
    end

    test "returns 200 when authenticated", %{conn: conn} do
      conn = authenticated_conn(conn)
      conn = get(conn, "/quotes/new")
      response = html_response(conn, 200)

      assert response =~ "Quote"
      assert response =~ "Author"
      assert response =~ ~s(name="quote[author_name]")
    end
  end

  describe "POST /quotes (create quote)" do
    test "returns 401 when not authenticated", %{conn: conn} do
      author = author_fixture()

      conn =
        post(conn, "/quotes", %{
          "quote" => %{
            "text" => "New quote text",
            "author_id" => author.id
          }
        })

      assert response(conn, 401) =~ "Not authorized"
    end

    test "creates quote and redirects when authenticated", %{conn: conn} do
      author = author_fixture()
      conn = authenticated_conn(conn)

      conn =
        post(conn, "/quotes", %{
          "quote" => %{
            "text" => "New quote text",
            "author_id" => author.id
          }
        })

      assert redirected_to(conn, 302) =~ "/quotes/"
      assert Phoenix.Flash.get(conn.assigns.flash, :info) =~ "Successfully created"
    end

    test "creates a new author when given an unknown name", %{conn: conn} do
      author_count = Repo.aggregate(Author, :count)
      conn = authenticated_conn(conn)

      conn =
        post(conn, "/quotes", %{
          "quote" => %{
            "text" => "New quote text",
            "author_name" => "Brand New Author"
          }
        })

      assert redirected_to(conn, 302) =~ "/quotes/"
      assert Repo.aggregate(Author, :count) == author_count + 1

      author = Repo.get_by(Author, slug: "brand-new-author")
      quote = Repo.get_by(Quote, text: "New quote text")
      assert quote.author_id == author.id
    end

    test "does not create an author when the quote is invalid", %{conn: conn} do
      author_count = Repo.aggregate(Author, :count)
      conn = authenticated_conn(conn)

      conn =
        post(conn, "/quotes", %{
          "quote" => %{
            "text" => "",
            "author_name" => "Orphan Author"
          }
        })

      response = html_response(conn, 200)
      assert response =~ "Author"
      assert Repo.aggregate(Author, :count) == author_count
      refute Repo.get_by(Author, slug: "orphan-author")
    end

    test "renders an error when the author name is blank", %{conn: conn} do
      conn = authenticated_conn(conn)

      conn =
        post(conn, "/quotes", %{
          "quote" => %{
            "text" => "New quote text",
            "author_name" => "  "
          }
        })

      response = html_response(conn, 200)
      assert response =~ "Author"
      assert response =~ "can&#39;t be blank"
      refute Repo.get_by(Quote, text: "New quote text")
    end

    test "renders errors with invalid data when authenticated", %{conn: conn} do
      conn = authenticated_conn(conn)

      conn =
        post(conn, "/quotes", %{
          "quote" => %{
            "text" => "",
            "author_id" => nil
          }
        })

      assert html_response(conn, 200) =~ "Quote"
      assert Phoenix.Flash.get(conn.assigns.flash, :error) =~ "Failed to create"
    end
  end

  describe "GET /quotes/:id/edit (edit quote form)" do
    test "returns 401 when not authenticated", %{conn: conn} do
      author = author_fixture()
      quote = quote_fixture(author_id: author.id)

      conn = get(conn, "/quotes/#{quote.id}/edit")
      assert response(conn, 401) =~ "Not authorized"
    end

    test "returns 200 when authenticated", %{conn: conn} do
      author = author_fixture(name: "Edit Author")
      quote = quote_fixture(author_id: author.id)
      conn = authenticated_conn(conn)

      conn = get(conn, "/quotes/#{quote.id}/edit")
      response = html_response(conn, 200)

      assert response =~ "Quote"
      assert response =~ "Submit"
      assert response =~ ~s(name="quote[author_name]")
      assert response =~ ~s(value="Edit Author")
    end

    test "returns 404 for non-existent quote when authenticated", %{conn: conn} do
      conn = authenticated_conn(conn)
      conn = get(conn, "/quotes/99999/edit")
      assert html_response(conn, 404)
    end
  end

  describe "PUT /quotes/:id (update quote)" do
    test "returns 401 when not authenticated", %{conn: conn} do
      author = author_fixture()
      quote = quote_fixture(author_id: author.id)

      conn =
        put(conn, "/quotes/#{quote.id}", %{
          "quote" => %{"text" => "Updated text"}
        })

      assert response(conn, 401) =~ "Not authorized"
    end

    test "updates quote and redirects when authenticated", %{conn: conn} do
      author = author_fixture()
      quote = quote_fixture(author_id: author.id)
      conn = authenticated_conn(conn)

      conn =
        put(conn, "/quotes/#{quote.id}", %{
          "quote" => %{"text" => "Updated text"}
        })

      assert redirected_to(conn, 302) =~ "/quotes/"
      assert Phoenix.Flash.get(conn.assigns.flash, :info) =~ "Successfully edited"
    end

    test "reassigns the quote when given a new author name", %{conn: conn} do
      author = author_fixture()
      quote = quote_fixture(author_id: author.id)
      conn = authenticated_conn(conn)

      conn =
        put(conn, "/quotes/#{quote.id}", %{
          "quote" => %{
            "text" => "Updated text",
            "author_name" => "Another Author"
          }
        })

      assert redirected_to(conn, 302) =~ "/quotes/"

      new_author = Repo.get_by(Author, slug: "another-author")
      assert Repo.get(Quote, quote.id).author_id == new_author.id
    end

    test "renders errors with invalid data when authenticated", %{conn: conn} do
      author = author_fixture()
      quote = quote_fixture(author_id: author.id)
      conn = authenticated_conn(conn)

      conn =
        put(conn, "/quotes/#{quote.id}", %{
          "quote" => %{"text" => ""}
        })

      assert html_response(conn, 200) =~ "Quote"
      assert Phoenix.Flash.get(conn.assigns.flash, :error) =~ "Failed to edit"
    end
  end

  describe "DELETE /quotes/:id (delete quote)" do
    test "returns 401 when not authenticated", %{conn: conn} do
      author = author_fixture()
      quote = quote_fixture(author_id: author.id)

      conn = delete(conn, "/quotes/#{quote.id}")
      assert response(conn, 401) =~ "Not authorized"
    end

    test "deletes quote and redirects when authenticated", %{conn: conn} do
      author = author_fixture()
      quote = quote_fixture(author_id: author.id)
      conn = authenticated_conn(conn)

      conn = delete(conn, "/quotes/#{quote.id}")

      assert redirected_to(conn, 302) == "/quotes"
      assert Phoenix.Flash.get(conn.assigns.flash, :info) =~ "Successfully deleted"
    end
  end
end
