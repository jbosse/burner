defmodule Burner.Repo.Migrations.AddRecoveryCodeToCharacters do
  use Ecto.Migration

  def change do
    alter table(:characters) do
      add :recovery_code_hash, :string
    end
  end
end
