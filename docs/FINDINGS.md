# What is verified in the game

Facts from running `TacticsProbe` in the WoW Forever client, and what is still open. Add a dated entry per run.

## Run of 2026-12-13

Client 1.60.1, build 71346, interface 16001, `WOW_PROJECT_ID` 18 (Camelot), locale enUS. Run inside Blackrock Spire (a party instance), monolithic version 0.1.0 of the bench.

Works:

- **Onyxia's model.** Display ID 8570 loads in 0.25 s both in a `PlayerModel` (`SetDisplayInfo`) and as a `ModelScene` actor (`SetModelByCreatureDisplayID`). Model file 123465.
- **Animations.** The model has 87. The ones the guide needs are all there: `0 Stand`, `4 Walk`, `16 AttackUnarmed`, `55 BattleRoar`, `99/100/101 Sleep` (before the pull), `180 DragonTail`, `181 DragonStomp`, `182 DragonSpit`, `458 ToFly`, `229 FlyStand`, `411 FlyDragonSpit`, `463 FlyToGround`, `1 Death`. The full list is in the journal of that run.
- **ModelScene.** It exists on WoW Forever although no installed addon uses it. The background is transparent (the panel shows through), 2D marks on a frame above it are visible, and `Project3DPointTo2D` put the mark for the scene's origin at the model's feet in the centre of the frame.
- **Map art.** All 12 classic tiles of `Interface\WorldMap\OnyxiasLair\OnyxiasLair1_1..12` exist (file IDs 448070–448081) and draw as the lair's parchment map.
- **Instance ID.** `GetInstanceInfo` returns the instance name and ID inside an instance (229 for Blackrock Spire).
- **Frame rate.** 80 FPS with the window open and one model in each 3D panel.

Does not work:

- **Encounter Journal.** `EJ_*` functions exist and `EJ_GetNumTiers` answers 0. No raids or dungeons were listed, though that version of the bench could not tell an empty list from a call that raised. Not pursued further: either way boss lists, NPC IDs and display IDs must be our own data.
- **Map API for the lair.** uiMapID 248 has no art layers; no map was found by name. Use the classic tile path.
- **Player map in an instance.** `C_Map.GetBestMapForUnit("player")` returned nothing inside the instance.
- **Bounding box.** `GetActiveBoundingBox` did not come back as two vectors, so the camera was not fitted and showed only the model's feet. The model is much larger than 10 scene units.

## Run of 2026-12-13, auto test

Version 0.2.0 (the monorepo build), outdoors on a flight path. Judged from the 13 screenshots of the auto test and the journal lines visible in them.

- **Top-down is pitch +90°**, for the scene camera and for `PlayerModel:SetPitch` alike. -90° looks at the belly.
- **Bounding box.** `GetActiveBoundingBox` returns six numbers, not two vectors: (-19.5, -10.8, -1.5) to (10.1, 11.0, 13.9). Onyxia standing is 29.6 long, 21.7 wide, 15.4 tall in scene units; the origin is between the feet, nearer the head.
- **Layers.** Map texture below the scene, the model, then 2D marks: they stack in that order. A 2D token is drawn over the model's own pixels, and the model is clipped by the scene's frame.
- **Projection follows the model.** The mark stayed under the model while it moved around a circle, at +90° and at -90°.
- **Field of view is diagonal.** At pitch 90°, camera height 156.9, fov 0.5: 14.8 scene units took 81.85 frame units in a 310x310 frame, i.e. 5.53 per unit. That matches `diagonal / (2 * height * tan(fov / 2))` (5.47), not the frame's height over it (3.87).
- **Axes from above with yaw π.** Scene +x goes down the screen and +y goes right; the model faces +x, so its head points down. Turn the camera or the actor to put the head up.
- **Actor scale also scales its position.** Copies set to scale 0.25 and position radius 23.7 appeared at radius about 6. Position an actor in its own scaled units, or keep the scale at 1.
- **Frame rate.** 80 FPS with six actors, the same as with one.
- **Animations seen playing:** `182 DragonSpit` (neck forward, wings spread), `180 DragonTail`, `229 FlyStand`, `100 Sleep` (curled up). `125 ChannelCastOmni` rears up; the user considered it for the frontal attacks.
- **Parchment map at ×3.** The boss room fills the panel and reads as a soft backdrop: the outline and the honeycomb floor are clear, fine detail is not. Usable as the first arena.
- **PlayerModel** tilts the model itself and is not fitted to the frame (wings are cut off at most tilts). The scene is the one to build on.

After this run the bench was cut down to what a new boss needs (model, animations, bounding box, map tiles, the views of the auto test). Its checks for questions answered above were removed: the -90° views, the six-model load, the map API lookups and the Encounter Journal report.

## Run of 2026-12-13, first player window

The player 0.1.0 (then still named RaidTactics), outdoors. Judged from four screenshots of steps 1 to 4 and nine of the bench's auto test; no journal was saved, and the bench's "checks 2" page was not run.

- **The radial wedge works.** A disc cut with `SetRadialProgressBarPercent` and `...StartOffset` drew a clean 120° sector pointing north and another pointing south, tinted and half transparent, under the model.
- **North is up with camera yaw 0**, and an actor yaw of 0 points the head north, pi south: the map and the model agree.
- **1.8 yd per scene unit looks right**: the model takes about a quarter of the 170 yd view, as a 53 yd body should.
- **The actor template is accepted** and its `OnModelLoaded` runs ("скрипты шаблона актёра клиент выполняет" in the bench journal).
- **Layers** hold in the player: map, zones, model, tokens.
- **Seen and to fix in the guide, not the code:** the tank token sits on the model's head; the breath cone is drawn through the north wall and is cut by the arena's edge.
- **Frame rate** in the bench journal fell from 80 to 18 over the auto test's nine steps. Screenshots were being taken at each step, so the cause is not known.

## Run of 2026-12-13, bench checks 2

Bench 0.4.0, outdoors: the journal after `/reload` and seven screenshots. This run settles what the player's design had assumed.

- **Radial wedge.** `SetRadialProgressBarPercent(p)` with `...StartOffset(s)` shows the share `p` of the disc starting `s` of a turn from the bottom (south) and running clockwise: `s` 0.25 is west, 0.5 north, 0.75 east. A start past the end of the turn wraps (60° across south drew whole). The values read back as set. `...EndOffset` cuts from the other end, `SetRotation` turns the cut with the texture, and vertex colour and alpha apply. A 120° wedge facing `f` degrees is `p = 1/3`, `s = (f + 180 - 60) / 360`: north, east, south and west all drew where their marks were.
- **Axes with camera yaw 0, looking down.** Scene +x is up the screen (north) and +y is left (west): 10 units along x moved the projection 33.2 frame units up, along y the same to the left. An actor yaw of 0 points the head north, +90° west, 180° south: yaw is counter-clockwise seen from above, so a facing in degrees clockwise is `-rad(facing)`.
- **Scale.** With 1.8 yd per scene unit the model was drawn where the map arithmetic put it (computed 159.0, 224.5; drawn 159.05, 225.2) and at 1 yd per unit it is visibly too small for the room. 1.8 stays.
- **End of an animation.** The actor template's `OnAnimFinished` fired once in eight seconds: after 0.99 s for `182 DragonSpit` and 1.99 s for `180 DragonTail`. `GetAnimation` went on answering the same ID. So the event marks the end of the first play and is not repeated.
- **Client art.** Atlases `UI-LFG-RoleIcon-Tank`, `-Healer`, `-DPS` (85x85) and `-RangedDPS` (70x70) draw as round role badges; `common-icon-checkmark` and `common-icon-redx` (25x25) as a green tick and a red cross; `Interface\TargetingFrame\UI-RaidTargetingIcon_8` as the skull.
- **Fonts.** The stock `GameFontNormalLarge` uses `Fonts\FRIZQT___CYR.TTF` on this enUS client and shows Cyrillic, as ARIALN does.
- **Spells.** `C_Spell.GetSpellInfo` gave the name and icon at once for 18435, 18500, 15847, 19633, 19983 and 1298428; descriptions arrived later (data not loaded at the first call). `GameTooltip:SetSpellByID(18435)` showed "45 yd range, 2 sec cast, ... in a cone in front of the caster".
- **Map API.** `C_Map.GetMapInfo(248)` answers nothing and `GetMapWorldSize` 0 x 0: the map's size stays our own constant.
- **Frame rate.** 57 to 80 FPS through these checks. The 14 to 18 at the end of the auto test just before came with the PlayerModel panel tilted and screenshots in progress; not chased.

## The bench after these runs

With its questions answered, the bench was cut down on 2026-12-13 to what the next boss will need: loading a model, listing and stepping through its animations, its bounding box, the map tiles, the pitch views and the auto test over them. The run-2 page (wedges, axes, scale, animation end, atlases, fonts, spells, map API), the projection mark, the circling model and the layer props are gone from the code; what they showed is recorded above.

## Open

- The lair itself (instance ID 249): `ENCOUNTER_START` and `BOSS_KILL` there, and any behaviour during combat.
- Whether addon messages pass inside an instance.
- How the animations chosen by name look: `181 DragonStomp` for Wing Buffet and `16 AttackUnarmed` for Cleave (other candidates: `118 SpecialUnarmed`, `125 ChannelCastOmni`).
- Everything the player shows after its first four screenshots: the window with the ability card and the preparation list, how the icons `C_Item.GetItemIconByID` gives look (the call itself answered, see below), the `maxRange` field of `C_Spell.GetSpellInfo` (its `castTime` is not read, see below). The ability card with facts and a description was seen once, for Wing Buffet.
- The window after its third rework: a home screen of tiles and a page per guide with the phases along the bottom. `BackdropTemplate` frames with `SetBackdrop` (the client's plain white texture as a fill and as a one-unit border) for the window, panels, tiles and strip rows; `UIPanelCloseButton`; panel heights from `GetStringHeight`; `SetMaxLines` cutting long text; `Fonts\FRIZQT___CYR.TTF` set by path at sizes of our own; `GameTooltip:SetSpellByID` on an ability row under the pointer.
- Whether an empty label takes no height (a step without DON'T lines, a card without facts): the panels beside the arena rest on it.
- The journal saved at 23:29 on 2026-12-13, after the user walked the third rework's window (two visits to the guide, every step of phase 1), holds no `!` line: the lair map was found, every spell of the guide was known to the client, and `C_Item.GetItemIconByID` gave its icons without raising.
- The window after its fourth rework (seen only in the mock's pictures): the preparation list in a 300-wide column beside the arena, which shows the room before the pull with the boss in it; strip rows that share the width, each a title over a note with a gold line along the top of the one on show and the list highlight texture under the pointer; the home screen's tile as wide as the window, its banner drawn 792 by 132.
- The view of the lair after it was moved 20 yd north and widened to a radius of 105 yd: whether the map crop, the tokens and the model agree in game.
- Creatures beside the boss. Seen in game: display `397` (Onyxian Whelp) is a whelp, about 1.4 by 2.4 scene units; `SetModelByFileID(200964)` (`world/goober/g_dragoneggblack.m2`) loads, 1.3 units across. **An actor's scale stretches its position with it**: at scale 2 the whelps stood twice as far from the middle as told, and at scales 4 to 12 everything was outside the view, which is why guards and eggs were never seen. The player now divides a model's place by its scale. Unseen since: display `8711` (Onyxian Warder, standing in for the Lair Guard) at scale 3, eggs at scale 5, whelps at scale 4 in packs of eight running from the caves to the off-tanks. Display `12891` and file `201745` were taken by the client and never seen, for the same reason.
- The boss's sweep: on Deep Breath she flies the line from its north end to its south in 5 s, again and again, with `411 FlyDragonSpit` left repeating. Unseen. The line itself is a flat fill at 0.55 of a zone's strength, after the solid one hid what stood in it.
- Seen in game: what the client says of a spell is worked out for the viewer's character. Fireball `18392` read "2.6 sec cast, 185 to 225 Fire damage" and Blast Nova "4.3 sec cast, 228 Fire damage" where the spells cast in 3 s and 5 s: both are shorter by the same 15%, the character's haste, and the damage is not a level 60 raid's. The card therefore takes the cast time and its words from the guide (an ability's `note`); the client's description, numbers and all, is left to the spell's tooltip. A range of `50000` is the client's "unlimited" and is not shown.
- Spell effects on the boss: `ModelSceneActor:SetSpellVisualKit` is in the client's API list but was never called in game; a refusal is journalled as `! эффект ...`. The kit IDs are the caster's cast (or precast) kits of the classic client's data: Flame Breath `4450`, Fireball `4309`, Wing Buffet `2189`, Tail Sweep `3509`, Bellowing Roar `4310`, Knock Away `517`, and for Forever's own Deep Breath the classic one's `4570`. Whether each shows, and shows the right thing from above, is unseen.
- Phases 2 and 3 of the Onyxia guide: whether the client knows spells `18392`, `20172`, `1298428`, `1298438`, `1297517`, `22686`, `1297431` and `19633` (the journal says so if not); how `411 FlyDragonSpit`, `55 BattleRoar` and `118 SpecialUnarmed` look; `229 FlyStand` seen from straight above; a box zone drawn with `SetColorTexture`.
- The addon's own art: a TGA of `art/` shown by path (`Interface\AddOns\<addon>\art\<name>`) as a guide's tile on the home screen.
- Seen in game on 2026-12-14: the `UI-LFG-RoleIcon-*` badges are not one set on Forever. Tank, healer and DPS come from its own `uilfgpromptsc60` in a small ring; `-RangedDPS` is only in the older `uilfgprompts`, larger and in a gold frame. The quest parchment `QuestBG-Parchment` (299 by 407) stretched to a 300 by 570 page blurred and thickened its torn edges. The tiling `AdventureMap_TileBg_Parchment` in its place read as mottled clutter. The spellbook's own page `spellbook-Page-Right-C60`, laid over the whole window as Forever's spellbook lays it, was seen next and brought its binding and the pages behind it along the right edge. In its place is the addon's own `art/book-page.tga`, a dark band above plain parchment, laid where the spellbook lays its page. Unseen: that page, and the group organizer's signs `GO-icon-role-Header-*`. The tabs under the window are gone: the bar of the fight under the arena, a kit panel whose parts are plain buttons with the client's small fonts (`GameFontDisableSmall`, `GameFontNormalSmall`, `GameFontHighlightSmall`), opens Prep and the phases. Unseen. The arena wears the client's `DialogBorderNoCenterTemplate` (Forever's diamond metal, `uiframediamondmetal2xc60`), 14 out of its panel. Its XML sets `useParentLevel`, which would put it back at its parent's level, under the map, whenever the window is raised, so the player calls `SetUsingParentLevel(false)` before raising it. Unseen, and the metal's width in game (about 18 if the 2x file is drawn at half its pixels) is a guess. An orange piece at the window's left edge in the screenshot of 2026-12-14 lies under the window's frame, so it is the game's own interface behind it, not ours.
- The picture after the rework: the map at 0.85, a zone at 0.78, tokens of 24 with a tank's name beside its badge. The breath's 45 yd cone still runs through the north wall, 5 yd further than before she was moved to stand 10 yd from it.
- For the Onyxia guide, most important first: the tank spot and her distance from the wall; where Lair Guards spawn, how many and how often; whether the 120° cones match what players see; whether ranged stand on one side or both; lift-off and landing spots; phase thresholds.
