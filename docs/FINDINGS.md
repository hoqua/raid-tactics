# What is verified in the game

Facts from running `TacticsProbe` in the WoW Forever client, and what is still open. Add a dated entry per run.

## Run of 2026-12-13

Client 1.60.1, build 71346, interface 16001, `WOW_PROJECT_ID` 18 (Camelot), locale enUS. Run inside Blackrock Spire (a party instance), monolithic version 0.1.0 of the bench.

Works:

- **Onyxia's model.** Display ID 8570 loads in 0.25 s both in a `PlayerModel` (`SetDisplayInfo`) and as a `ModelScene` actor (`SetModelByCreatureDisplayID`). Model file 123465.
- **Animations.** The model has 87. The ones the guide needs are all there: `0 Stand`, `4 Walk`, `16 AttackUnarmed`, `55 BattleRoar`, `99/100/101 Sleep` (before the pull), `180 DragonTail`, `181 DragonStomp`, `182 DragonSpit`, `458 ToFly`, `229 FlyStand`, `411 FlyDragonSpit`, `463 FlyToGround`, `1 Death`. The full list is in the journal of that run.
- **ModelScene.** It exists on WoW Forever although no installed addon uses it. The background is transparent (the panel shows through), 2D marks on a frame above it are visible, and `Project3DPointTo2D` put the mark for the scene's origin at the model's feet in the centre of the frame. Whether a mark is drawn over the model's own pixels is still open.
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

## Open

- How many scene units a yard of the lair is, to scale the model against the map (needs the room's size in yards).
- The lair itself (instance ID 249): `ENCOUNTER_START` and `BOSS_KILL` there, and any behaviour during combat.
- Whether addon messages pass inside an instance.
- Which animations to use for Cleave and Wing Buffet (candidates by name: `16 AttackUnarmed`, `118 SpecialUnarmed`, `181 DragonStomp`, `125 ChannelCastOmni`).
