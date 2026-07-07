# BURNER — Design Doc
## A Mobile-First Superhero MUD

*Drafted 2026-07-06*

## Vision

A MUD built for phones, not terminals. Set in real-world New York City, where every
player has one superpower. The game lives on your phone the way your actual social
life does: an in-fiction messaging app delivers push notifications ("bank robbery on
5th Ave, need a flyer"), and one tap drops you into the action. Solo street-level
play anytime; co-op missions coordinated with friends through the game itself.

Long-term, the single game becomes a **platform**: a DM-style builder where anyone
can create a MUD set somewhere *their* friend group knows — their campus, office, or
hometown — with custom powers, NPCs, and missions. Every v1 decision below is made
with that future in mind, but v1 ships as one game.

## Core loop

- **Async (offline):** Your character's phone receives texts — mission invites,
  informant tips, group-chat chatter. Delivered as real web push notifications. The
  notification isn't the game nagging you; it's your character's phone buzzing.
- **Solo (short sessions):** Patrol the neighborhood, stop procedurally spawned
  petty crimes, gather intel/resources, deepen your power.
- **Co-op (scheduled via in-game chat):** Bigger missions requiring complementary
  powers. Coordination through the diegetic messaging app *is* gameplay.

The whole product in one interaction: friend texts you in-game → phone buzzes →
tap → you're in the group chat, one tap from joining the mission.

## Stack

- **Phoenix LiveView** (Elixir/OTP), server-authoritative. One process per
  player/room/NPC; PubSub for room events and chat.
- **PWA** with Web Push. Note: iOS Safari requires add-to-home-screen for push —
  onboarding must guide users through this.
- **Postgres** for persistence.
- Touch-first UI: tappable exits, contextual action buttons, command palette.
  No raw text command entry required.

Decision record: SpacetimeDB was considered and rejected — it duplicates what
OTP/LiveView already provide, with a younger ecosystem and no advantage for a
browser-rendered text game.

## World

- Generated from **OpenStreetMap** data (Google Maps data is license-prohibited).
  Pipeline: intersections → rooms, streets → exits, notable buildings/POIs →
  enterable locations with names. Hand-authored flavor layered on top.
- **v1 scope: one dense Manhattan neighborhood** (~few hundred rooms, e.g. Midtown
  or the Village). Empty streets are worse than fewer streets. The generation
  pipeline makes geographic expansion cheap as the game grows.

### Movement

Hybrid model:
1. Room-to-room adjacent movement (baseline).
2. **Subway fast-travel** between stations — the in-fiction mechanic, very NYC.
3. **Travel powers** as premium traversal: flight goes anywhere/rooftops,
   super-speed is instant at street level.

## Characters & powers

- **One power per character**, chosen at creation. Progression deepens it
  (super-strength: lift cars → stop trains) rather than adding new powers.
  Specialists need each other, which drives co-op composition.
- **Powers are data, not code.** The primitive is the **ability** (a verb with
  traversal/combat/utility context); a *power* is a themed bundle of 3–4 abilities.
  The world reacts to ability tags (an obstacle tagged `strength:3`, a clue tagged
  `detect:psychic`).
- Stress test for the model: a web-slinger hybrid (swinging = flight-lite traversal,
  webs = combat control/restrain, wall-crawling = stealth-like access, spider-sense
  = telepathy-lite detection) must be expressible by composing abilities across
  categories with no engine changes.
- This is quietly the most platform-critical decision in the build: DMs authoring
  custom powers is an obvious platform killer feature.

### v1 roster (5 powers)

| Power | Traversal | Combat | Utility/puzzle |
|---|---|---|---|
| Flight | anywhere, rooftops | aerial hit-and-run | reach/scout high places |
| Super-speed | instant street travel | many fast weak hits | act first, rescue |
| Super-strength | — | big slow hits, tank | move obstacles, break in |
| Telepathy | — | confuse/control | read NPCs, find hidden |
| Stealth | slip past anything | ambush | infiltrate, eavesdrop |

## Combat

Short tactical encounters: rounds every few seconds; your power surfaces 2–4
contextual actions as buttons. Fast enough to feel real-time, slow enough for
touch input on a subway commute.

## NPCs & AI

Design rule baked into v1: **NPCs act through the same action interface as players**
(`say`, `move`, `attack`, `use ability`). Each NPC is an OTP process receiving world
events in its mailbox. This makes the AI roadmap an implementation swap, not a
rearchitecture — an AI agent (or a future MCP server spinning up agents to play
characters) is just another kind of client.

Tiered roadmap:
1. **Scripted** (v1): spawn tables, patrol routes, canned barks. Fine for petty
   criminals and pedestrians.
2. **LLM-flavored dialogue** (v1.x, maybe a taste in v1): named NPCs (informants,
   shopkeepers, villains) generate dialogue from a persona prompt + memory of you.
   Cheap, low-risk, huge "alive" payoff in an all-text medium.
3. **Agentic NPCs** (later): villains that plan, recruit, and react. Cost/latency/
   guardrail challenges. Natural platform framing: "AI co-DM runs your villains."
   Cost control: agents act on events, not on a clock (free with the mailbox model).

## Data model sketch

- `room` — OSM-derived id, name, description, exits, POI type, region
- `ability` — verb, category (traversal/combat/utility), tags, tier effects
- `power` — name, theme, ability set
- `character` — user, power, progression tier, location, inventory
- `npc` — persona, behavior (script ref | llm persona), spawn rules, abilities
- `mission` — beats/objectives, required ability tags, participants, state
- `message` / `thread` — the diegetic messaging app; push subscription per user
- `crime_spawn` — procedural solo content: templates, weights, region

## MVP slice (playtest target)

Two players, one neighborhood, 2–3 powers, one co-op mission, scripted NPCs, and
the full messaging/push loop. Success = the "buzz → tap → meetup → mission" loop
feels good with one real friend.

Deliberately deferred: economy/crafting, PvP, factions, more boroughs, AI dialogue,
character customization beyond power choice.

## Roadmap

1. MVP slice above
2. Full v1: five powers, solo crime loop, several missions, progression
3. Geographic expansion + LLM dialogue for named NPCs
4. More powers (incl. hybrid archetypes), economy, factions
5. Agentic NPCs / AI co-DM
6. **Platform**: multi-tenancy, DM builder UI (worlds, powers, NPCs, missions),
   invite links, OSM import wizard for "your town"

## Open questions

- Which neighborhood for v1
- Progression currency (XP from crimes/missions vs. something more diegetic)
- How much LLM dialogue, if any, sneaks into v1
