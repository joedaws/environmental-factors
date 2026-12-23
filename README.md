# Environmental Factors

Some like it hot, some like it cold. You are looking for a home: a place whose
light, warmth, noise, smell and thirty-six other qualities suit you. Walk the
dungeon in first person until you find one, or play cards to turn the place you
are standing in into it.

![The title page](docs/title.png)

![Meeting a creature in a corridor](docs/encounter.png)

It runs in any current browser, on phones and desktops:

<img src="docs/phone.png" width="270" alt="The same dungeon on a phone">

## Run it

You need Erlang/OTP 25 or later, rebar3, make and [Caddy](https://caddyserver.com)
2. On Ubuntu:

    sudo apt install erlang-nox erlang-dev erlang-eunit erlang-dialyzer rebar3 caddy make

Then

    make run

and open <http://localhost:8080>. Open it in a second browser, or on a phone on
the same network, to play with somebody else.

| Variable | Default | What it sets |
| --- | --- | --- |
| `EF_SITE` | `:8080` | The address Caddy serves. With a domain name, Caddy gets a certificate and serves HTTPS. |
| `EF_PORT` | `8081` | The port Cowboy listens on, on this machine only. |
| `EF_DATA_DIR` | `data` | Where the world is saved. A new directory is a new world. |
| `EF_SOCKET` | none | A socket file to listen on in place of the port. |
| `EF_SITE_ORIGIN` | none | Another site that may use this server, such as `https://games.example.com`. |

`make test` runs the rules, world, front-end and deployment tests (the last two
need Node 22.7+).
`make check` adds xref, Dialyzer and shellcheck.

## How to play

**Learn it by playing.** After the opening, every new character is offered the
practice rooms: four short matches against partners who play from a script, with
notes that point at what to look at and say why a card is worth playing. They
cover planning around the biggest gaps, cards that keep working, when to swap,
and winning a match you cannot finish. The last room is a match of your own with
a hint button. Nothing in there counts, and the way back in is on your page in
the notebook.

![A note in the practice rooms](docs/lesson.png)

**Home.** You pick an archetype and get a home point: a value for six of the 40
dimensions, which you can change. The other 34 you don't mind. Every so often,
as you walk, your tastes drift.

**Explore.** Walk with the buttons, the arrow keys (or WASD, with Q and E to
turn), or by tapping the view: edges turn, the middle walks. The dungeon is a
maze of 25 regions, each with its own environment, and what you see is what it
is: the walls are its material, the weather falls in the corridor, the fog is
its haze. The mini-map draws itself as you go. The number on a region is its
distance from your home point.

**Meet.** Wanderers and other players stand in the corridors. Get within a step
of someone to contest the region or work together. Other things find you.

**Play.** Each side has a point it is steering the region toward. Hands are five
cards, and you play two a turn. Swapping a card for the next in your deck costs
one of the two.

- A card moves one dimension, by up to 3 on a scale of -5 to +5, or sets a
  discrete one such as the smell. Your own cards never overshoot your target.
- Many cards also leave an effect on the table: *While Warm 2 or more: Cozy +2.*
  It goes off on each of your turns while its condition holds, and one effect
  can set up the next. Building toward the environment where they all fire at
  once is the fun of it.
- You win at once if the environment reaches your point. After eight rounds,
  whoever is closest wins.

**Work together.** Two allies share the point that would suit them both best and
play against the Unravelling, which pulls the other way.

**Afterwards** the region stays as the match left it, and moves one step further
toward what the winner needs. "This place" also shows *harmony*: the condition
in which everybody nearby would flourish.

![The map](docs/map.png)

## How it is built

    browser --- Caddy (:8080) --- files in web/
                   `------------- /ws, /api --- Cowboy (:8081) --- one Erlang node

The server decides everything; the browser draws it and sends intentions.

| Where | What |
| --- | --- |
| `priv/content/` | The dimensions, cards, archetypes, places and neighbors. Plain Erlang terms, checked when the server starts. |
| `src/ef_env`, `ef_point`, `ef_match`, `ef_deck`, `ef_bot`, `ef_maze`, `ef_world`, `ef_meetings` | The rules, as pure functions. |
| `src/ef_lesson*`, `ef_coach` | The practice rooms: a small private world with real matches, stacked decks and a script, and the hints. |
| `src/ef_world_server`, `ef_match_server`, `ef_lesson_server`, `ef_store` | The processes that hold the world, each match and each lesson, and save the world. |
| `src/ef_ws_handler`, `ef_protocol`, `ef_http` | The WebSocket, and checking what comes in over it. |
| `src/ef_*_view` | What one player is told. They never learn a rival's hand, or of a region they have not seen. |
| `web/js/dungeon/` | The first-person view (three.js). Walls, creatures and props are drawn in code from the environment; there are no image files. |
| `web/js/front/` | The title page and the opening scene, filmed in the same 3D view. The beats are in `places.js`. |
| `web/js/coach.js` | The practice notes, and what they point at. |
| `web/js/screens/` | Creating a character, exploring, playing a match. |

To add a dimension: a line in `dimensions.config`, its cards in `cards.config`,
and a symbol for it (and for its states) in `web/js/icons.js`. The tests say what
is missing.

The practice rooms are written in `priv/content/lesson.config`. The tests play
them through and check the numbers its notes mention, so a change to the rules or
to a card that would make a note untrue fails there.

Cowboy is held at 2.17.0 because newer cowlib releases do not compile on OTP 25,
which is what Ubuntu ships. See `rebar.config`.

There are no accounts. The browser keeps a token that is your character, so
clearing site data loses it.

## Hosting it

Publishing a release on GitHub puts the page on GitHub Pages and attaches a
signed build of the server to the release (`.github/workflows/release.yml`).

    browser --- games.cyanhut.com ------ GitHub Pages
       `------- games-api.cyanhut.com -- nginx --- socket file --- the game server
                                                                        ^
                       GitHub releases --- update.sh, on a timer -------'

The server fetches releases itself, so this repository holds no key to it, and
no secrets at all. `deploy/update.sh` only installs a build that GitHub signed
for the release workflow and that tag, and goes back to the previous release if
the new one does not start. The game runs without a network, as a user that can
write nothing but its own world. `deploy/` has the units and the nginx site.

A restart ends the matches being played. The world and everybody in it are kept.

## Borrowed

[three.js](https://threejs.org) (MIT), and the fonts Patrick Hand and Atkinson
Hyperlegible (SIL Open Font License). Their licenses are next to them in `web/`.
