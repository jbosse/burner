# BURNER

A mobile-first MUD. Superheroes in Midtown Manhattan, played from the phone in
your pocket — because the game *is* the phone in your pocket.

You found a burner phone taped under a bench in Bryant Park. It has one app.
Pick a codename, pick a power, and answer when the city texts you.

See [docs/design.md](docs/design.md) for the full design and roadmap
(OSM world generation, web push, AI NPCs, and the DM-platform vision).

## What's playable now

- **Onboarding** — claim a handle/codename and one of five powers (Flight,
  Super-Speed, Super-Strength, Telepathy, Stealth). Powers are data: themed
  bundles of abilities the engine interprets.
- **The city** — a 28-room slice of Midtown (5th–7th Ave × 40th–45th St, plus
  Bryant Park, Grand Central, Times Square, and Ray's Bodega). Real-time
  presence: heroes in the same room see each other come and go.
- **Getting around** — walk the grid, ride the subway between stations, or use
  a travel power (Flight goes anywhere; Super-Speed blurs between corners).
- **Crimes** — a spawner drops street crimes around the neighborhood and calls
  them out on the police scanner. Tap **Intervene** to fight: round-based
  encounters, ability buttons, co-op welcome, XP and level-ups. Go down and
  you wake up at the Safehouse.
- **The phone** — diegetic messaging. Threads with other heroes by handle, live
  chat, the receive-only scanner, and in-app notifications wherever you are.

## Running it

```sh
docker compose up -d      # Postgres
mix setup                 # deps, db, migrate, seed
mix phx.server            # http://localhost:4000
```

Open two browser windows and create two characters to see presence, chat, and
co-op combat working.

```sh
mix test                  # 49 tests
```

## Architecture notes

- Phoenix LiveView, server-authoritative; no client codebase.
- `Burner.Engine.Encounter` — one process per live fight (Registry +
  DynamicSupervisor), 4-second rounds. NPCs act through the same action
  interface as players, so AI-driven characters can slot in later without
  engine changes.
- `Burner.Engine.CrimeSpawner` — periodic content, capped, scanner-announced.
- PubSub topics: `room:<id>`, `character:<id>`, `thread:<id>`, `encounter:<id>`.
