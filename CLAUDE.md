# Raid Tactics

WoW Forever addon for raid boss tactics (3D boss, animated positioning, infographic). Lua addons in a monorepo: `apps/` and `libs/<scope>/<type>-<name>`, plain pnpm scripts, no Nx.

- `pnpm quality`: lint, mock-client run, formatting.
- `pnpm to-game probe`: build the test bench and copy it into the game's AddOns folder.
- Never launch the game or touch its process. The user runs it and reports back; results are read from `WTF/Account/<account>/SavedVariables/<Addon>.lua` and the `Screenshots` folder.

Read `.claude/CONVENTIONS.md` before writing code: it is the code style and the architecture rules. `docs/FINDINGS.md` records what is verified in the game.
