# Player, step 1: "Onyxia, phase 1: where to stand"

The plan for the first scene of the tactics player, and the research it rests on. Six research passes were made on 2026-12-13 against Blizzard's own UI source for build 1.60.1.71346, the client's API dumps, the addons installed on the client, and the web. Nothing here was run in the game unless it says so; `docs/FINDINGS.md` holds what the game itself has shown.

## What step 1 delivers

One window, opened by a slash command: a top-down view of Onyxia's room with the client's map as the floor, Onyxia as a 3D model at true scale, five role tokens, danger zones, a phase tab row with one tab, and four steps with a caption and DO / DON'T lines. Previous / next move between steps; tokens and zones glide to their new places and the boss plays one ability animation on arrival.

Left out on purpose: the editor, sharing, voice, other phases and bosses, opening by instance or encounter, role filters, localisation, arrows and paths, adds as models, motion inside a step.

## Decisions

| Question            | Decision                                                                                                                                                 | Rests on                                                                                                                                                                                                                                 |
| ------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Time model          | Discrete steps. A step is a complete picture; the player tweens between two pictures. The pure function is `Blend(from, to, progress)`                   | previous / next is the model itself; a boss animation fires once on arrival; an editor later needs "arrange and add a step", not a timeline                                                                                              |
| Driving animation   | One `OnUpdate` clock and a draw function of its value. No AnimationGroups                                                                                | groups cannot be positioned (`Play(offset)` only), so scrubbing and replay are not deterministic                                                                                                                                         |
| Units in guide data | Yards from the arena centre, x east (screen right), y north (screen up), angles in degrees clockwise from north                                          | ability ranges are in yards; map fractions appear only in the arena record                                                                                                                                                               |
| Floor scale         | The lair map spans 483.118 x 322.079 yd; 0.482 yd per pixel of the 1002x668 picture; north is up                                                         | retail `UiMapAssignment` for uiMap 248, whose art files are the IDs our bench saw in the game (448070-448081)                                                                                                                            |
| Boss size           | Actor scale stays 1; one scene unit is treated as 1.8 yd                                                                                                 | `CreatureDisplayInfo` 8570 has scale 1.8; an actor's scale also multiplies its position (seen in game, and in Blizzard's own code)                                                                                                       |
| Orientation         | Camera yaw 0 instead of pi, so scene +x is north and +y is west, as world coordinates are                                                                | to be confirmed in game                                                                                                                                                                                                                  |
| Cones               | A disc texture cut by the client's radial shader (`SetRadialProgressBarPercent`, `...StartOffset`), any angle, no wedge art                              | present in the API and used by Blizzard UI loaded on this flavour; no addon uses it; to be confirmed in game. Fallback: one wedge texture per angle, turned with `SetRotation`                                                           |
| One-shot animation  | `OnAnimFinished` on the actor returns the boss to Stand; a per-step time limit is the fallback                                                           | actors take no scripts from Lua on this client (no `SetScript`), so `shared-ui-stage` ships an XML actor template; whether the client accepts it and the script fires for 180 / 182 is to be confirmed in game                           |
| Window              | `BasicFrameTemplateWithInset`, plain buttons for tabs and steps, `UISpecialFrames`, TOC `AddonCompartmentFunc`. Shown with `Show()`, never `ShowUIPanel` | templates verified in this build; `ShowUIPanel` rejects insecure calls in combat                                                                                                                                                         |
| Slash command       | `/tactics`, with `/tac` as the short form. Not `/rt`                                                                                                     | `/rt` is an alias of Method Raid Tools, which is installed on this client and common among raiders; two addons on one command resolve unpredictably. `/tactics` and `/tac` are free in the client's strings and in every installed addon |
| Fonts               | `Fonts\ARIALN.TTF` as in the bench                                                                                                                       | Cyrillic seen in game on the enUS client; the stock font objects are reported to lack glyphs there                                                                                                                                       |
| Prior art           | No code or textures from Raid Tactics (MIT)                                                                                                              | with another time model, a 3D boss and validation, every part is shorter written fresh, and nothing is owed                                                                                                                              |

## Facts for the first scene

Ability shapes are from the Forever client's own spell tables (wago.tools, build 1.60.1.71346). Cones are measured from her centre.

| Ability                             | Spell ID | Shape                                         | Confidence                                                  |
| ----------------------------------- | -------- | --------------------------------------------- | ----------------------------------------------------------- |
| Flame Breath                        | 18435    | 2 s cast, 120° frontal cone, 45 yd            | Forever client data                                         |
| Wing Buffet                         | 18500    | 1 s cast, 120° frontal cone, 20 yd, knockback | Forever client data                                         |
| Tail Sweep                          | 15847    | instant, 120° rear cone, 30 yd, knockback     | Forever client data                                         |
| Knock Away                          | 19633    | instant, single target, knockback             | shape from client data; the threat cut is Classic knowledge |
| Cleave                              | 19983    | instant, melee, chains                        | Classic script; use on Forever unconfirmed                  |
| Blast Nova (Lair Guard, NPC 267197) | 1298428  | 5 s cast, 12 yd around the guard              | Forever client data; not part of phase 1                    |

With 120° cones front and rear, each flank has a 60° safe wedge: a player L yards to her side must stay within about 0.58 x L yards forward or back of her centre.

Positioning, from a Forever-specific guide (Method, updated 2026-12-10) and one more: she is tanked at the north wall with her head to the wall; the main tank stands with their back to the wall and is the only player in front; the backup tank is second on threat at her side; melee stand on the flanks between her front and back feet; ranged and healers stand level with her body further out (one source says her left side only, another both sides: unresolved). Combat reach is about 18 yd, so melee stand about 20 yd from her centre.

Geometry, in world coordinates (X north, Y west). Room and positions are from one addon's walkability grid for build 71346 and agree with emulator data:

| Thing                         | Value                                                                                                          |
| ----------------------------- | -------------------------------------------------------------------------------------------------------------- |
| Onyxia at rest                | (-4.9, -217.2), facing south towards the entrance                                                              |
| North wall                    | X about +35 on the centreline Y about -215                                                                     |
| Room                          | about 156 yd north to south (X +35 to -121); 88-92 yd wide in the northern part, 110-136 yd with the egg caves |
| Egg caves                     | west and east flanks, mouths at X -29 to -38                                                                   |
| Entrance                      | from the south, a ramp at about (-118, -232)                                                                   |
| Map fraction of a world point | `x = (111.383 - Y) / 483.118`, `y = (98.246 - X) / 322.079`                                                    |
| Onyxia in the world           | about 53 x 39 x 28 yd (the measured box x 1.8)                                                                 |

IDs: instance 249, encounter 1084, creature 10184, display 8570. DBM's module for this fight is switched off on Forever by the client's restrictions, so it is not a source for timers or phases.

Client assets, verified present in the dumps (their look is unchecked): role icons `UI-LFG-RoleIcon-Tank`, `-Healer`, `-DPS`, `-RangedDPS`; `common-icon-checkmark` and `common-icon-redx` for DO and DON'T; raid markers `Interface\TargetingFrame\UI-RaidTargetingIcon_1..8`; the disc `Interface\CharacterFrame\TempPortraitAlphaMask` (seen in game). Spell name and icon: `C_Spell.GetSpellInfo(id)`; tooltip: `GameTooltip:SetSpellByID(id)`. If client art proves too coarse, four small textures of our own cover everything: a disc, a ring, an arrowhead and a dash tile.

Stage API, from Blizzard's code: `SetAnimation(animation, variation, speed, offsetSeconds)` has no loop switch or duration; speed 0 freezes a pose. The field of view is a full angle measured along the diagonal. There is no orthographic camera and no inverse of `Project3DPointTo2D`. Bounding boxes are model-local and are not affected by scale. For an add at scale `s`, call `SetScale(s)` and then `SetPosition(x / s, y / s, z / s)`. The functions we call accept ordinary values from addon code; the restriction annotations concern secret values only.

## Work

Three libraries and one app, as the conventions prescribe (`tactics` is a working scope name):

- `libs/tactics/domain-guide`: the guide format, `Load` with validation that names the path and the rule broken, `Picture(guide, scene, step)`, `Blend(from, to, progress)`, the yard-to-pixel and yard-to-scene conversions, and the shipped Onyxia guide. Plain Lua, unit-tested outside the game.
- `libs/tactics/ui-board`: draws a picture given in pixels on two layers, zones under the model and tokens over it. Pooled textures, role colours.
- `libs/tactics/feature-player`: the window, tab row, previous / next, caption and DO / DON'T, the playback state and the tween, the boss model and its animation.
- `apps/tactics`: saved variables with the journal, the slash command, wiring.

Order, with what can run side by side:

1. **Bench run 2** (the owner, about five minutes) settles what the design must not guess. The bench gets one more auto-test page that shows and journals: a radial wedge at 60°, 120° and 180° in three facings, tinted and half transparent; the model over the map at 1.8 yd per unit with marks where nose and tail should be; camera yaw 0 and actor yaw 0 and 90° with compass labels; `OnAnimFinished` set from Lua and its timing for animations 180 and 182; `C_Texture.GetAtlasInfo` and a rendered row of the chosen atlases; `C_Spell.GetSpellInfo` for the five spell IDs and a spell tooltip; Cyrillic in a stock font object beside ARIALN; `C_Map.GetMapWorldSize(248)` and `GetMapInfo(248)`.
2. **`domain-guide` and its unit tests**, at the same time as 1: it depends on none of those answers except two constants. Needs a small unit-test runner beside the mock-client runner.
3. **`ui-board`**, after the wedge answer.
4. **`feature-player` and the app**, after the animation and orientation answers; mock-client scenarios for a working client and a refusing one.
5. **The Onyxia phase 1 guide** with the numbers above; positions that no source fixes are marked for checking on a pull.
6. **Run in the game** (the owner): a screenshot per step, then corrections.

Unit tests for `domain-guide`: the shipped guide loads and the input is not changed; one case per validation rule with its exact message; `Picture` order and omissions; `Blend` at 0, 1 and halfway, tokens entering and leaving, facing 350° to 10° passing through 0°, a blended picture used as the next origin; conversions on a square and a wide view.

## Open, and who can close it

Bench run 2 (above) closes: the wedge shader, model scale, orientation, animation end, atlases, spell data, fonts, map API.

Only a raid can close: whether the window, models, animation and tooltips behave during an active encounter; `ENCOUNTER_START` / `BOSS_KILL` delivery on a pull, wipe and kill; and, for the guide itself, most important first: the tank spot and her distance from the wall; where Lair Guards spawn, how many and how often; whether the 120° cones match what players see; whether ranged stand on one side or both; lift-off and landing spots; phase thresholds.

Undecided by the owner: static types through LuaLS annotations (recommended from the first file of the player); the addon's final name: it is `DontWipe` for now, since `RaidTactics` is taken on CurseForge.
