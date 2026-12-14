defmodule MyPersonalSpace.Repo.Migrations.CreateMusings do
  use Ecto.Migration

  def change do
    create table(:musings) do
      add :title, :text, null: false
      add :slug, :text, null: false
      add :body, :text, null: false
      add :body_rendered, :text
      add :excerpt, :text
      add :status, :text, null: false, default: "draft"
      add :published_at, :utc_datetime

      timestamps()
    end

    create unique_index(:musings, [:slug])
    create index(:musings, [:status, :published_at])
  end
end
