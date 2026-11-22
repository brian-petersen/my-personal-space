defmodule MyPersonalSpaceWeb.AuthorsControllerTest do
  use MyPersonalSpace.ConnCase

  import MyPersonalSpace.Fixtures.{AuthorFixtures, QuoteFixtures}

  describe "GET /quotes/authors (index)" do
    test "returns 200 status and renders authors list", %{conn: conn} do
      # Create some test authors
      author_fixture(name: "Alice")
      author_fixture(name: "Bob")
      author_fixture(name: "Charlie")

      conn = get(conn, "/quotes/authors")
      response = html_response(conn, 200)

      # Verify page renders correctly
      assert response =~ "Authors"
      assert response =~ "Alice"
      assert response =~ "Bob"
    end

    test "renders empty list when no authors exist", %{conn: conn} do
      conn = get(conn, "/quotes/authors")
      assert html_response(conn, 200) =~ "Authors"
    end
  end

  describe "GET /quotes/authors/:slug (show)" do
    test "returns 200 status for valid author slug", %{conn: conn} do
      author = author_fixture(name: "Test Author")
      quote = quote_fixture(author_id: author.id)

      conn = get(conn, "/quotes/authors/#{author.slug}")
      response = html_response(conn, 200)

      # Verify author name and quotes are displayed
      assert response =~ author.name
      assert response =~ quote.text
    end

    test "returns 404 status for invalid author slug", %{conn: conn} do
      conn = get(conn, "/quotes/authors/non-existent-slug")
      assert html_response(conn, 404)
    end

    test "displays page title with author name", %{conn: conn} do
      author = author_fixture(name: "Jane Doe")

      conn = get(conn, "/quotes/authors/#{author.slug}")
      response = html_response(conn, 200)

      assert response =~ "Quotes by Jane Doe"
    end
  end
end
