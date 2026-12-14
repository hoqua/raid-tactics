# Raid Tactics

A World of Warcraft addon for WoW Forever that explains raid boss tactics inside the game: a top-down arena, the boss as a 3D model, role tokens that move, danger zones, phase rows and short DO / DON'T captions.

The repository holds the tactics player (`DontWipe`, a working name), the test bench (`TacticsProbe`) that checks in the game what the player is built on, and the libraries both share. See [what the bench found](docs/FINDINGS.md).

## Run

Requires Node.js 24 LTS (see `.nvmrc`) and pnpm 10.15; Node runs only the tools. Nothing here launches the game.

```sh
pnpm install --frozen-lockfile
pnpm to-game probe        # builds TacticsProbe and copies it into the game's AddOns folder
pnpm to-game tactics      # the same for DontWipe
```

The AddOns folder defaults to the macOS WoW Forever install; override it in `.local.env` (see [`.local.env.example`](.local.env.example)). `to-game` replaces only a folder it created itself; over a hand-made folder add `--force`.

In the game: `/reload` picks up changed Lua, but new files or a changed `.toc` need a full client restart. Then `/tactics` or `/tprobe`.

## Structure

- `apps/tactics`: the `DontWipe` addon (working name), the tactics player. Open with `/tactics`.
- `apps/probe`: the `TacticsProbe` addon. Its `.toc` header, the entry point `src/main.lua` (settings, saved variables, slash command) and the scenarios for the mock client in `smoke/`.
- `libs/shared`: what both addons use. `ui-stage` is a ModelScene with an orbit camera, `ui-map-view` and `data-access-map-art` the client's own map tiles, `ui-kit` what every window is built from (colours and spacing, text, buttons, surfaces, panels, the window itself), `utils-log` the journal every app reports through.
- `libs/probe`: the bench itself. `feature-bench` is the window and what it measures, `feature-auto-test` walks the bench through every view and takes screenshots, `ui-model-view` is a PlayerModel, which the bench uses to list a model's animations (a ModelScene actor cannot).
- `libs/tactics`: the tactics player. `domain-guide` is the guide format: what a boss guide may contain, what a step looks like, how one step becomes the next, and the arithmetic between a guide's yards and the screen. Plain Lua with unit tests in `test/`; it ships the Onyxia guide. `feature-tour` walks the player through every picture with a screenshot of each (`/tactour`), for judging a guide from the Screenshots folder and the saved journal; `ui-board` draws a picture's zones and tokens; `ui-player` is the widgets of the window (the home screen, a guide's page, the preparation list); `data-access-game-data` reads what the client holds about spells and items; `feature-player` decides what the widgets show and runs the playback.
- `tools/addon`: build, install, lint and the mock client. `tools/wow-api` holds the list of names the WoW Forever client exposes.

A library is `libs/<scope>/<type>-<name>` with `src/index.lua` as its entry point and optional `src/lib/*.lua`. There is no config per library: its name, scope and type come from the folder, and its dependencies from the code. Lua has no imports, so files find each other through a small registry: `ns.lib("name")` is the library's own table, `ns.use("name")` another library's. The build follows the `ns.use` calls from an app, copies the app and everything it reaches into one addon folder, and writes the file list of the `.toc` in dependency order.

## Verify

```sh
pnpm quality              # lint, unit tests, mock-client run of every app, formatting
pnpm lint                 # or: pnpm lint shared-ui-stage
pnpm test                 # unit tests of the plain-Lua libraries, then every app's scenarios in the mock client
pnpm test probe --verbose # one app, printing the addon's journal
pnpm build                # dist/apps/<app>/<AddonName>/
pnpm format               # StyLua for Lua, Prettier for the rest
pnpm api:fetch            # refresh the client's API list after a game patch
```

Lint checks syntax, module boundaries, members used across libraries, globals, widget methods, events and frame templates against the client's API list. The mock-client run loads the built addon into a Lua VM whose widgets have exactly the methods the real client gives each widget type, and plays the app's scenarios, including one where the client refuses calls. A scenario may call `Mock.Snapshot(name, frame)`: the run then writes `dist/pictures/<addon>/<scenario>-<name>.html`, a page that draws the frames, texts and colours the mock recorded, laid out by their anchors. It shows layout and wording; the client's textures, map and models are placeholders, and the mock does not wrap text. How anything really looks in the game is checked by a person, by running the addon and reading its journal and screenshots.
