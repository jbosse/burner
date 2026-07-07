defmodule Burner.Repo.Migrations.CreateGameTables do
  use Ecto.Migration

  def change do
    create table(:rooms) do
      add :slug, :string, null: false
      add :name, :string, null: false
      add :description, :text, null: false
      add :kind, :string, null: false, default: "street"
      add :region, :string, null: false, default: "midtown"
      add :x, :integer, null: false
      add :y, :integer, null: false
      timestamps(type: :utc_datetime)
    end

    create unique_index(:rooms, [:slug])

    create table(:room_exits) do
      add :from_room_id, references(:rooms, on_delete: :delete_all), null: false
      add :to_room_id, references(:rooms, on_delete: :delete_all), null: false
      add :direction, :string, null: false
      timestamps(type: :utc_datetime)
    end

    create unique_index(:room_exits, [:from_room_id, :direction])

    create table(:powers) do
      add :slug, :string, null: false
      add :name, :string, null: false
      add :tagline, :string, null: false
      add :description, :text, null: false
      timestamps(type: :utc_datetime)
    end

    create unique_index(:powers, [:slug])

    create table(:abilities) do
      add :power_id, references(:powers, on_delete: :delete_all), null: false
      add :slug, :string, null: false
      add :name, :string, null: false
      add :category, :string, null: false
      add :verb, :string, null: false
      add :effects, :map, null: false, default: %{}
      timestamps(type: :utc_datetime)
    end

    create unique_index(:abilities, [:power_id, :slug])

    create table(:characters) do
      add :handle, :string, null: false
      add :codename, :string, null: false
      add :power_id, references(:powers), null: false
      add :room_id, references(:rooms), null: false
      add :level, :integer, null: false, default: 1
      add :xp, :integer, null: false, default: 0
      add :max_hp, :integer, null: false, default: 30
      add :hp, :integer, null: false, default: 30
      timestamps(type: :utc_datetime)
    end

    create unique_index(:characters, [:handle])
    create unique_index(:characters, [:codename])

    create table(:threads) do
      add :subject, :string, null: false
      add :kind, :string, null: false, default: "dm"
      timestamps(type: :utc_datetime)
    end

    create table(:thread_participants) do
      add :thread_id, references(:threads, on_delete: :delete_all), null: false
      add :character_id, references(:characters, on_delete: :delete_all), null: false
      add :last_read_at, :utc_datetime
      timestamps(type: :utc_datetime)
    end

    create unique_index(:thread_participants, [:thread_id, :character_id])
    create index(:thread_participants, [:character_id])

    create table(:messages) do
      add :thread_id, references(:threads, on_delete: :delete_all), null: false
      add :sender_id, references(:characters, on_delete: :nilify_all)
      add :sender_name, :string, null: false
      add :body, :text, null: false
      timestamps(type: :utc_datetime)
    end

    create index(:messages, [:thread_id])

    create table(:crimes) do
      add :room_id, references(:rooms, on_delete: :delete_all), null: false
      add :name, :string, null: false
      add :description, :text, null: false
      add :villain_name, :string, null: false
      add :villain_hp, :integer, null: false
      add :villain_max_hp, :integer, null: false
      add :villain_attack, :integer, null: false, default: 4
      add :xp_reward, :integer, null: false, default: 20
      add :status, :string, null: false, default: "active"
      timestamps(type: :utc_datetime)
    end

    create index(:crimes, [:room_id, :status])
  end
end
