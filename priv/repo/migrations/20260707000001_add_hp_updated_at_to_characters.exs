defmodule Burner.Repo.Migrations.AddHpUpdatedAtToCharacters do
  use Ecto.Migration

  def change do
    alter table(:characters) do
      add :hp_updated_at, :utc_datetime, null: false, default: fragment("now()")
    end
  end
end
