defmodule MyPersonalSpace.Markdown do
  @moduledoc """
  Renders markdown for musings and other long-form content.

  Raw HTML is escaped so published content cannot inject markup. The enabled
  extensions mirror GitHub-flavored markdown where it is useful for prose.
  """

  @extension_options [
    autolink: true,
    footnotes: true,
    strikethrough: true,
    table: true,
    tasklist: true
  ]

  @render_options [compact_html: true]

  def render(markdown) when is_binary(markdown) do
    MDEx.to_html!(markdown,
      extension: @extension_options,
      render: @render_options
    )
  end

  @block_tags ~r/<\/(?:p|div|h[1-6]|li|ul|ol|blockquote|pre|table|thead|tbody|tr|td|th|figure|figcaption)>/i

  @doc """
  Strips HTML tags and collapses whitespace, returning readable plain text.
  """
  def plain_text(html) when is_binary(html) do
    html
    |> String.replace(@block_tags, " ")
    |> String.replace(~r/<br\s*\/?>/i, " ")
    |> PhoenixHtmlSanitizer.Helpers.sanitize(:strip_tags)
    |> Phoenix.HTML.safe_to_string()
    |> decode_entities()
    |> String.replace(~r/\s+/, " ")
    |> String.trim()
  end

  defp decode_entities(text) do
    text
    |> String.replace("&lt;", "<")
    |> String.replace("&gt;", ">")
    |> String.replace("&quot;", "\"")
    |> String.replace("&#39;", "'")
    |> String.replace("&#x27;", "'")
    |> String.replace("&amp;", "&")
  end
end
