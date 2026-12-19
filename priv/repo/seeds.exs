# Seeds: a hand-tuned slice of Midtown Manhattan and the five launch powers.
# Placeholder for the OSM generation pipeline — same shapes, hand-authored flavor.

alias Burner.{Repo, World, Powers}

if Repo.aggregate(Burner.World.Room, :count) > 0 do
  IO.puts("Already seeded, skipping.")
else
  # ---------------------------------------------------------------------------
  # Street grid: 5th/6th/7th Ave (x: 0..2) x 40th..45th St (y: 0..5)
  # ---------------------------------------------------------------------------
  avenues = [{0, "5th Ave"}, {1, "6th Ave"}, {2, "7th Ave"}]
  streets = for s <- 40..45, do: {s - 40, "#{s}th St"}

  street_flavor = [
    "Steam curls from a manhole. Cabs lean on their horns.",
    "A pretzel cart anchors the corner. Pigeons work the crowd.",
    "Scaffolding shadows the sidewalk. Somewhere above, a window washer whistles.",
    "Tourists cluster around a phone screen, arguing about directions.",
    "A saxophone echoes off the glass towers.",
    "The crosswalk countdown blinks. Nobody waits for it."
  ]

  grid =
    for {x, ave} <- avenues, {y, st} <- streets, into: %{} do
      room =
        World.create_room!(%{
          slug: String.downcase(String.replace("#{ave}-#{st}", " ", "-")),
          name: "#{ave} & #{st}",
          description: Enum.at(street_flavor, rem(x * 7 + y * 3, length(street_flavor))),
          kind: "street",
          x: x,
          y: y
        })

      {{x, y}, room}
    end

  # Connect the grid. North = increasing street number (y), east = toward 5th (x-).
  for {{x, y}, room} <- grid do
    if n = grid[{x, y + 1}], do: World.link_rooms!(room.id, n.id, "north")
    if e = grid[{x - 1, y}], do: World.link_rooms!(room.id, e.id, "east")
  end

  # ---------------------------------------------------------------------------
  # POIs hang off their nearest intersection via in/out
  # ---------------------------------------------------------------------------
  pois = [
    {"bryant-park", "Bryant Park", {1, 2},
     "The lawn glows green between the towers. Chess players ignore everything, including sirens."},
    {"ny-public-library", "New York Public Library", {0, 2},
     "Patience and Fortitude flank the steps. Inside, the reading room hums with quiet."},
    {"grand-central", "Grand Central Terminal", {0, 3},
     "The constellation ceiling wheels overhead. A thousand strangers cross the concourse without colliding."},
    {"times-square", "Times Square", {2, 3},
     "A canyon of screens. Costumed characters wave at tourists; one of them might be one of us."},
    {"midtown-bank", "Gotham First National", {1, 4},
     "Marble columns, brass doors, and a vault that keeps making the scanner interesting."},
    {"rays-bodega", "Ray's Bodega", {2, 1},
     "Open 24/7. Ray has seen everything and sells coffee to half the capes in Midtown. The cat is in charge."}
  ]

  poi_rooms =
    for {slug, name, {x, y}, desc} <- pois, into: %{} do
      room =
        World.create_room!(%{slug: slug, name: name, description: desc, kind: "poi", x: x, y: y})

      World.link_rooms!(grid[{x, y}].id, room.id, "in")
      {slug, room}
    end

  # Safehouse: where knocked-out heroes wake up. Hangs off Ray's block.
  safehouse =
    World.create_room!(%{
      slug: "safehouse",
      name: "The Safehouse",
      description:
        "A walk-up above Ray's. Mismatched couches, a first-aid kit, and a corkboard of unsolved cases.",
      kind: "safehouse",
      x: 2,
      y: 1
    })

  World.link_rooms!(poi_rooms["rays-bodega"].id, safehouse.id, "in")

  # ---------------------------------------------------------------------------
  # Subway: fast-travel nodes
  # ---------------------------------------------------------------------------
  subways = [
    {"subway-times-sq", "Times Sq–42 St Station", {2, 2},
     "Hot air, tile mosaics, and a drummer working a bucket kit. Every line in the city touches here."},
    {"subway-grand-central", "Grand Central–42 St Station", {0, 2},
     "The 4/5/6 rumble below the terminal. Commuters flow like a river with opinions."},
    {"subway-bryant-park", "42 St–Bryant Pk Station", {1, 2},
     "Quieter than its neighbors. The B/D/F/M and a persistent smell of roasted nuts."}
  ]

  for {slug, name, {x, y}, desc} <- subways do
    room =
      World.create_room!(%{slug: slug, name: name, description: desc, kind: "subway", x: x, y: y})

    World.link_rooms!(grid[{x, y}].id, room.id, "down")
  end

  # ---------------------------------------------------------------------------
  # Powers: themed bundles of abilities. Effects maps are engine data.
  # ---------------------------------------------------------------------------
  Powers.create_power!(
    %{
      slug: "flight",
      name: "Flight",
      tagline: "The city is a map, not a maze.",
      description: "You go where you want. Rooftops, ledges, the tops of things with no stairs."
    },
    [
      %{
        slug: "take-flight",
        name: "Take Flight",
        category: "traversal",
        verb: "flies to",
        effects: %{"travel" => "anywhere"}
      },
      %{
        slug: "dive-strike",
        name: "Dive Strike",
        category: "combat",
        verb: "dive-bombs",
        effects: %{"damage" => 6}
      },
      %{
        slug: "gust",
        name: "Gust",
        category: "combat",
        verb: "buffets",
        effects: %{"damage" => 3, "stun" => 0.3}
      },
      %{
        slug: "birds-eye",
        name: "Bird's Eye",
        category: "utility",
        verb: "scouts",
        effects: %{"scout" => true}
      }
    ]
  )

  Powers.create_power!(
    %{
      slug: "super-speed",
      name: "Super-Speed",
      tagline: "Everyone else is standing still.",
      description: "Crosstown in a blink. You act first, always, and twice while they think."
    },
    [
      %{
        slug: "blur",
        name: "Blur",
        category: "traversal",
        verb: "blurs to",
        effects: %{"travel" => "street"}
      },
      %{
        slug: "flurry",
        name: "Flurry",
        category: "combat",
        verb: "pummels",
        effects: %{"damage" => 5}
      },
      %{
        slug: "whirlwind",
        name: "Whirlwind",
        category: "combat",
        verb: "spins around",
        effects: %{"damage" => 2, "stun" => 0.4}
      },
      %{
        slug: "snatch",
        name: "Snatch",
        category: "utility",
        verb: "grabs",
        effects: %{"rescue" => true}
      }
    ]
  )

  Powers.create_power!(
    %{
      slug: "super-strength",
      name: "Super-Strength",
      tagline: "There is no obstacle. There is only stuff you haven't lifted yet.",
      description: "Cars are shields. Doors are suggestions. You hit like the M train."
    },
    [
      %{
        slug: "haymaker",
        name: "Haymaker",
        category: "combat",
        verb: "flattens",
        effects: %{"damage" => 9}
      },
      %{
        slug: "ground-slam",
        name: "Ground Slam",
        category: "combat",
        verb: "slams the ground under",
        effects: %{"damage" => 4, "stun" => 0.5}
      },
      %{
        slug: "brace",
        name: "Brace",
        category: "combat",
        verb: "braces",
        effects: %{"heal" => 4}
      },
      %{
        slug: "force-open",
        name: "Force Open",
        category: "utility",
        verb: "forces open",
        effects: %{"break" => 3}
      }
    ]
  )

  Powers.create_power!(
    %{
      slug: "telepathy",
      name: "Telepathy",
      tagline: "Their secrets are just loud thoughts.",
      description: "You hear intent before action. Minds open to you like unlocked phones."
    },
    [
      %{
        slug: "mind-spike",
        name: "Mind Spike",
        category: "combat",
        verb: "lances the mind of",
        effects: %{"damage" => 5}
      },
      %{
        slug: "daze",
        name: "Daze",
        category: "combat",
        verb: "clouds",
        effects: %{"damage" => 1, "stun" => 0.6}
      },
      %{
        slug: "calm",
        name: "Calming Focus",
        category: "combat",
        verb: "steadies",
        effects: %{"heal" => 5}
      },
      %{
        slug: "read-intent",
        name: "Read Intent",
        category: "utility",
        verb: "reads",
        effects: %{"detect" => "psychic"}
      }
    ]
  )

  Powers.create_power!(
    %{
      slug: "stealth",
      name: "Stealth",
      tagline: "You were never here.",
      description:
        "Cameras miss you. Crowds part and forget. You are the rumor they can't confirm."
    },
    [
      %{
        slug: "ambush",
        name: "Ambush",
        category: "combat",
        verb: "strikes from nowhere at",
        effects: %{"damage" => 8}
      },
      %{
        slug: "smoke-out",
        name: "Smoke Out",
        category: "combat",
        verb: "disorients",
        effects: %{"damage" => 2, "stun" => 0.4}
      },
      %{
        slug: "vanish",
        name: "Vanish",
        category: "traversal",
        verb: "slips away to",
        effects: %{"travel" => "adjacent"}
      },
      %{
        slug: "eavesdrop",
        name: "Eavesdrop",
        category: "utility",
        verb: "listens in on",
        effects: %{"detect" => "mundane"}
      }
    ]
  )

  IO.puts("Seeded #{Repo.aggregate(Burner.World.Room, :count)} rooms and 5 powers.")
end
