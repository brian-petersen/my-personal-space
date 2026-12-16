defmodule MyPersonalSpaceWeb.MusingsHTML do
  use MyPersonalSpaceWeb, :html

  Phoenix.Template.embed_templates("musings_html/*")

  def meta_line(%{status: "draft"} = musing) do
    "Draft · last edited " <> format_date(musing.updated_at)
  end

  def meta_line(%{published_at: nil}), do: "Draft"

  def meta_line(%{published_at: published_at}),
    do: "Published " <> format_date(published_at)

  def format_date(nil), do: ""

  def format_date(%DateTime{} = datetime),
    do: Calendar.strftime(datetime, "%B %-d, %Y")

  def format_date(%NaiveDateTime{} = datetime),
    do: Calendar.strftime(datetime, "%B %-d, %Y")

  def datetime_attr(%DateTime{} = datetime),
    do: Calendar.strftime(datetime, "%Y-%m-%d")

  def datetime_attr(%NaiveDateTime{} = datetime),
    do: Calendar.strftime(datetime, "%Y-%m-%d")

  def datetime_attr(_datetime), do: nil

  def reading_time(%{body: body}) when is_binary(body) do
    body
    |> String.split()
    |> length()
    |> div(200)
    |> max(1)
  end

  def reading_time(_musing), do: 1
end
