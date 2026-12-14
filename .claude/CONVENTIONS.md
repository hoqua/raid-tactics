# Conventions

## Code style and engineering principles

- **Embrace strictness.** Use strict typing, explicit contracts, and robust validation. Never bypass type safety for convenience.
- **Keep it simple.** Prefer the simplest correct solution. Avoid unnecessary complexity and overengineering.
- **Write self-explanatory code.** Use meaningful names, clear control flow, and predictable behavior. Explain why, not what.
- **Favor composition over inheritance.** Build modular, loosely coupled, composable components.
- **Maintain clear architectural layers.** Separate presentation, business logic, data access, and infrastructure. Enforce clear boundaries and dependency direction. Never leak implementation details across layers.
- **Enforce separation of concerns.** Each module should have a clear, focused responsibility. Keep related logic together.
- **Use appropriate abstractions.** Abstract meaningful concepts and responsibilities, not every repeated line. Avoid premature abstractions.
- **Follow modern best practices.** Prefer current, stable, idiomatic solutions over legacy patterns and outdated workarounds.
- **Continuously seek better solutions.** Before implementing, consider whether a simpler, cleaner, or more maintainable approach exists.
- **Maintain consistency.** Respect established architectural patterns and conventions unless there is a compelling reason to improve them.
- **Avoid unnecessary code.** No redundant logic, dead code, speculative features, or unnecessary dependencies.
- **Prioritize correctness and maintainability.** Never sacrifice long-term code quality for short-term convenience.
- **Be pragmatic.** Do not introduce patterns, layers, or technologies without a concrete benefit.
- **No hacks.** No workarounds, tricks or reinvented wheels: use what the client and the repo already give, the way they are meant to be used. If only a hack would do, stop and ask the owner; it goes in only with their approval, and the comment beside it says so.

The best code is simple, strict, clean, cohesive, loosely coupled, composable, idiomatic, and easy to maintain. Architecture should reduce complexity, not introduce it.

## Monorepo architecture

The owner's Nx architecture rules, applied here without Nx: the layout and `pnpm lint` do what Nx tags and `@nx/enforce-module-boundaries` do elsewhere. The repo is a plain pnpm project, Node runs only the tools in `tools/`, and no project has a config file of its own.

- **Keep applications thin.** An app (`apps/<app>`) is one addon and a composition root: its `.toc` header, `src/main.lua` and the scenarios in `smoke/`. It owns settings, saved variables, slash commands and the events that start things, and wires libraries together. Only an app reads or writes its own globals.
- **Organize by domain first, technical layer second.** A library is `libs/<scope>/<type>-<name>` and is named `<scope>-<type>-<name>`. The scope is the product area it belongs to; the type is its layer.
- **Use explicit library responsibilities.**
  - `feature`: orchestration and user-facing workflows, with their state and text.
  - `domain`: entities, rules and contracts. Plain Lua with no client API, so it runs and is tested outside the game.
  - `ui`: presentational widgets that take data and callbacks. No business logic, no user-facing text.
  - `data-access`: reads the client's API, saved data and assets; returns plain tables.
  - `utils`: focused, reusable, preferably pure helpers.
- **Enforce module boundaries.** `pnpm lint` fails on a violation; the rules live in `tools/addon/workspace.mjs`. `libs/shared` uses only `libs/shared`; any other scope uses itself and `shared`.
- **Maintain unidirectional dependencies.** `utils` → `utils`; `domain` → `domain`, `utils`; `data-access` → `data-access`, `domain`, `utils`; `ui` → `ui`, `utils`; `feature` → any library; an app → any library. Lower layers never depend on higher ones.
- **Prevent circular dependencies.** Lint fails on a cycle. Fix the design; do not route around the rule.
- **Expose intentional public APIs.** A library's public API is the PascalCase members of its table. Members that start with `_` are shared between the library's own files and are off limits to others. Objects a library hands out (`Stage.Create`, `MapView.Create`) are plain tables with methods.
- **Keep shared libraries truly shared.** A library lives in `shared` when a second scope uses it or is about to under an agreed plan. One consumer means it belongs to that consumer's scope.
- **Avoid excessive library fragmentation.** A library is a meaningful boundary, not one function or one data table. Fold a small single-use piece into the library that uses it.
- **Build windows from the kit.** Colours, spacing, text, buttons, surfaces, panels and the window come from `shared-ui-kit`; the colours of text and surfaces, the border and the padding are never written as numbers outside it. The kit holds what any window is made of; a widget that belongs to one product (a strip of phases, an ability card) lives in the `ui` library of its scope.
- **Prefer colocation.** Keep an implementation, its data and its tests together.
- **Respect platform boundaries.** The client's API is the platform. It is used in `ui`, `data-access` and `feature` libraries; lint keeps it out of `domain`.
- **Prefer the tools that exist.** Extend `tools/addon` (lint, build, unit runner, mock client) before adding another tool, and add a check only for a failure that has happened or cannot be seen by reading.
- **Keep configuration centralized.** Formatting is `stylua.toml` and `.prettierrc`; architecture rules are in `tools/addon/workspace.mjs`. No per-project overrides.
- **Validate architectural changes.** Run `pnpm quality` (lint, unit tests, mock-client run of every app, formatting) before calling a change complete.

## Lua in this repo

- Lua has no imports. Every file of a library starts with `local X = ns.lib("<its name>")`; other libraries are taken with `local Y = ns.use("<name>")`. Both are written only as top-level statements with the name spelled out, and the alias is used only as `Y.Member`: never copied, passed around or reused as another name. Those `ns.use` lines are the dependency graph: the build and lint read them.
- A library may hold XML next to its Lua, only for what the client takes from XML alone (a template with scripts on a scene actor). Names declared in XML are global to the client: write `@ADDON@` where the addon's name goes, the build fills it in, and Lua builds the same name from the first value of `...`.
- Load order: libraries in dependency order; inside a library `src/lib/**` by path, then `src/index.lua`. At file scope only define things. Anything that must run happens in a function the app calls, so order inside a library never matters.
- Lua has no static types, so strictness is carried by contracts: the comment above a public function states the shape of what it takes and returns, and data that comes from outside the code (guide content, saved variables, user input, the client's answers) is checked where it enters.
- Do not catch errors below an entry point. A client call that is known to work on WoW Forever (see `docs/FINDINGS.md`) is called directly; one that is not yet known to work is wrapped in `pcall` and its failure is returned to the caller as data, so that "empty" and "failed" stay different. Never use `pcall` to hide an error in our own code.
- Wrap every entry point (a click, a timer, an event or frame script) once with `Log.Guard` in the library that registers it. The client shows Lua errors only to players who turned that on; the guard writes them to the journal.
- Never read a secret value: use `Log.Str`.
- Check API names before using them: lint fails on a global, widget method, event or frame template that `tools/wow-api/forever.json` does not list. Run `pnpm api:fetch` after a game patch.
- Every app has mock-client scenarios in `apps/<app>/smoke/*.lua`, each run in a fresh VM: one that opens the UI and uses every control, and one where the client refuses calls, to show that failures reach the journal. In the mock a widget has exactly the methods the real client gives its type (`widgetMethodsByType` in `tools/wow-api/forever.json`); a method the type lacks, or a global the mock does not define, is nil on purpose. Extend `tools/addon/smoke/wow-mock.lua` when new client API needs behaviour.

## WoW Forever

- Combat data is closed to addons: no combat log, no unit positions in instances, and addon messages reportedly do not pass in instances (not yet checked by us). The player is local and never reads the fight: it is driven by the viewer's clicks and by time.
- A green `pnpm quality` means the code loads and its paths run. What something looks like in the game is established only by a run in the game: say which of the two a claim rests on. Never launch the game; the user runs it.
- FallenDungeonMap and ChocoBoard are All Rights Reserved: ideas only, no code or assets. The unrelated Raid Tactics addon already on CurseForge (Retail only, 2D diagrams) is MIT; ours was first called the same and is `DontWipe` for now.
