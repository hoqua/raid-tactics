-- Scenario for the mock client: open the player, walk the Onyxia guide forwards and back, and check
-- what is on the board and beside it at each step. Passing means the wiring and the arithmetic hold,
-- not that it looks right in the game.
local function Near(value, expected)
    return type(value) == "number" and math.abs(value - expected) < 0.001
end

local function Text(fragment)
    for _, text in ipairs(Mock.Widgets("FontString")) do
        if Mock.Visible(text) and (text.text or ""):find(fragment, 1, true) then return text end
    end
    Mock.Expect(false, "no text on screen with: " .. fragment)
    return {}
end

local function Exactly(whole)
    for _, text in ipairs(Mock.Widgets("FontString")) do
        if Mock.Visible(text) and text.text == whole then return text end
    end
    Mock.Expect(false, "no text on screen that reads: " .. whole)
    return {}
end

-- the frames of the role tokens with this label, west to east
local function Tokens(label)
    local found = {}
    for _, frame in ipairs(Mock.Widgets("Frame")) do
        if frame.label and frame.label.text == label and frame.shown then found[#found + 1] = frame end
    end
    table.sort(found, function(first, second)
        return first.point[4] < second.point[4]
    end)
    Mock.Expect(#found > 0, "no token " .. label)
    return found
end

local function At(widget, x, y, what)
    local point = widget.point or {}
    Mock.Expect(
        Near(point[4], x) and Near(point[5], y),
        ("%s should be at %.1f, %.1f and is at %s, %s"):format(what, x, y, tostring(point[4]), tostring(point[5]))
    )
end

-- the parts of the bar of the fight that are lit: the one on show; the phases share 344 px of it,
-- what is left of its 400 beside the preparation list's 56
local function LitHealth()
    local lit = {}
    for _, texture in ipairs(Mock.Widgets("Texture")) do
        local colour = texture.colour
        if texture.texture == "Interface\\TargetingFrame\\UI-StatusBar" and colour and Near(colour[1], 0.9) then
            lit[#lit + 1] = texture
        end
    end
    return lit
end
local function ExpectHealth(percent, message)
    local lit = LitHealth()
    Mock.Expect(#lit == 1 and Near(lit[1].parent.width, 344 * percent / 100 - 2), message)
end

-- the red discs on the floor that are shown, widest first
local function Zones()
    local shown = {}
    for _, texture in ipairs(Mock.Widgets("Texture")) do
        local colour = texture.colour or texture.fill
        if colour and Near(colour[1], 1) and Near(colour[2], 0.22) and texture.shown then
            shown[#shown + 1] = texture
        end
    end
    table.sort(shown, function(first, second)
        return first.width > second.width
    end)
    return shown
end

-- the icons of the step's abilities, left to right
local function Abilities()
    local buttons = {}
    for _, button in ipairs(Mock.Widgets("Button")) do
        if button.selected and button.icon and button.shown then buttons[#buttons + 1] = button end
    end
    return buttons
end

-- which of them is framed as the one on show: its number, 0 for none, -1 for more than one
local function Selected()
    local selected = 0
    for index, button in ipairs(Abilities()) do
        if button.selected.shown then selected = selected == 0 and index or -1 end
    end
    return selected
end

-- a part of the bar of the fight, by its title
local function Row(text)
    for _, button in ipairs(Mock.Widgets("Button")) do
        if button.text == text and button.surface then return button end
    end
    Mock.Expect(false, "no row " .. text)
    return {}
end

local function Card()
    for _, frame in ipairs(Mock.Widgets("Frame")) do
        if frame.width == 268 and frame.height == 96 then return frame end
    end
    Mock.Expect(false, "no ability card")
    return {}
end

-- the card is on show and one of its own lines reads exactly this
local function OnCard(expected)
    local card, texts = Card(), {}
    for _, text in ipairs(Mock.Widgets("FontString")) do
        if text.parent == card then texts[#texts + 1] = text.text end
    end
    local found = false
    for _, text in ipairs(texts) do
        found = found or text == expected
    end
    Mock.Expect(
        card.shown and found,
        ("the card should read '%s', reads: %s"):format(expected, table.concat(texts, " | "))
    )
end

Mock.spells[18500] = { name = "Wing Buffet", iconID = 136002, maxRange = 7.5 }
Mock.spells[15847] = { name = "Tail Sweep", iconID = 136000, maxRange = 30 }
Mock.spells[19983] = { name = "Cleave", iconID = 136001 }
Mock.itemIcons[16309], Mock.itemIcons[13457] = 133345, 134787

Mock.Slash("/tactics")
-- the window opens on its home screen: a tile for each guide
Mock.ExpectLine("плеер открыт: гайдов 1")
Text("Raids")
Text("Level 60, 40 players")
Mock.Snapshot("home", DontWipeFrame)
Mock.ClickHolding("Onyxia")
local scale = 480 / 210 -- pixels per yard: 480 px across a view of radius 105
local actor = Mock.Widgets("ModelSceneActor")[1]
local scene = Mock.Widgets("ModelScene")[1]
Mock.ExpectLine("гайд открыт: Onyxia")
Mock.Expect(
    DontWipeFrame.TitleContainer.TitleText.text == "DontWipe"
        and DontWipeFrame.PortraitContainer.portrait.portraitOf == 8570,
    "the window is the client's framed one, named, with Onyxia's face in its corner"
)
Mock.Expect(
    Near(scene.cameraPitch, math.pi / 2) and Near(scene.cameraYaw, 0),
    "the camera should look straight down, north up"
)
Mock.Expect(actor.displayID == 8570, "the boss should be Onyxia's model")
-- the camera covers 210 yd with 1.8 yd per scene unit; the map is laid out to the same scale
local span = 210 / 1.8
local height = span / (2 * math.tan(0.25) * (480 / math.sqrt(2 * 480 * 480)))
Mock.Expect(Near(scene.cameraPosition[3], height), "the camera should stand " .. height .. " above the arena")
-- the arena lies on the client's map of the lair, laid out to the same scale
local laidOut
for _, frame in ipairs(Mock.Widgets("Frame")) do
    if Near(frame.width, 483.118 * scale) then laidOut = frame end
end
Mock.Expect(laidOut ~= nil, "the map should be laid out at " .. scale .. " px per yard")
At(laidOut or {}, 240 - 0.676 * 483.118 * scale, -(240 - 0.377 * 483.118 * scale / 1.5), "the map's corner")

-- the Onyxia guide has a preparation list, so the player opens on it, beside the room before the pull
Mock.Advance(1.5)
Text("The raid")
Text("Most raids bring three tanks: one on her, two for the adds.")
Text("Drakefire Amulet: each raider carries their own")
Text("Fire Resistance Aura: +60 for the paladin's party in 30 yd.")
Text("Fear in phase 3")
Mock.Expect(#LitHealth() == 1 and Near(LitHealth()[1].parent.width, 54), "before the pull the Prep part is lit")
Text("65%")
Text("Preparation")
Mock.Expect(actor.animation == 100, "she sleeps beside the preparation list")
Mock.Snapshot("prep", DontWipeFrame)
Mock.Expect(Row("Prep").enabled == false, "Prep is the row on show")
wipe(DontWipeDB.log)
Mock.Click("Phase 1")

-- step 1, the pull: she sleeps at her resting place, facing south; no zones, no abilities
Mock.Advance(1.5)
Mock.ExpectLine("шаг 1 из сцены 1 показан")
Text("1 / 3")
ExpectHealth(35, "phase 1 is her health from 100% to 65%")
Text("The pull")
Text("Tank runs in first, healers right behind.")
Text("Do not run past the tank.")
Mock.Expect(actor.animation == 100, "she should sleep on step 1")
Mock.Snapshot("step-1", DontWipeFrame)
local north, west = actor:GetPosition()
Mock.Expect(Near(north, 18 / 1.8) and Near(west, -2 / 1.8), "she should lie 18 yd north and 2 yd east, in scene units")
Mock.Expect(Near(actor.yaw, -math.pi), "she should face south")
At(Tokens("Tank")[1], 4 * scale, -50 * scale, "the tank")
Mock.Expect(Tokens("Tank")[1].badge.atlas == "GO-icon-role-Header-Tank", "the tank should wear the tank sign")
Mock.Expect(Tokens("Tank")[1].label.point[1] == "LEFT", "a tank's name is beside its badge, clear of the boss")
Mock.Expect(Tokens("Melee")[1].label.point[1] == "TOP", "other names are under their badges")
Mock.Expect(Tokens("Ranged")[1].badge.atlas == "GO-icon-role-Header-DPS-Ranged", "ranged should wear the ranged sign")
Mock.Expect(Tokens("Healers")[1].badge.atlas == "GO-icon-role-Header-Healer", "healers should wear the healer sign")
Mock.Expect(Tokens("Melee")[1].badge.atlas == "GO-icon-role-Header-DPS", "melee should wear the damage sign")
Mock.Expect(#Tokens("Melee") == 2 and #Tokens("Ranged") == 2 and #Tokens("Healers") == 2, "two of each role")
At(Exactly("Tank runs in first"), 4 * scale, -36 * scale, "the pull's label")
Mock.Expect(#Zones() == 0, "step 1 has no zones")
Mock.Expect(#Abilities() == 0 and Card().shown == false, "step 1 has no abilities and no card")
for _, text in ipairs(Mock.Widgets("FontString")) do
    Mock.Expect(
        not (Mock.Visible(text) and text.text == "Abilities"),
        "a step without abilities has no heading for them"
    )
end
-- nothing changes while the step is watched
Mock.Advance(10)
Mock.Expect(actor.animation == 100, "she should stay asleep")

-- step 3: everyone at her sides, her abilities shown in turn
Mock.ClickPage(1)
Mock.ClickPage(1)
Mock.Advance(0.45)
local moving = Tokens("Melee")[1].point[5]
Mock.Expect(moving > -90 * scale and moving < 28 * scale, "melee should be on the way between two steps")
Mock.Expect(actor.animation == 0, "she should stand while things move")
Mock.Advance(0.5)
Mock.ExpectLine("шаг 3 из сцены 1 показан")
Text("3 / 3")
Text("Stand at her sides")
Text("Abilities")
Mock.Expect(Near(actor.yaw, 0), "she should face north at the wall")
At(Tokens("Melee")[1], -24 * scale, 28 * scale, "melee on the west side")
At(Tokens("Melee")[2], 24 * scale, 19 * scale, "melee on the east side")
At(Tokens("Healers")[2], 41 * scale, 16 * scale, "healers on the east side")
At(Text("North wall"), 0, 60 * scale, "the wall's label")
Mock.Expect(Near((Text("North wall").textColour or {})[2], 0.9), "a note on the floor is pale")

local abilities = Abilities()
Mock.Expect(#abilities == 4, "step 3 has four abilities, shows " .. #abilities)
Mock.Expect(abilities[1].icon.texture == 136243 and abilities[3].icon.texture == 136000, "each shows its spell's icon")

local function Pick(index)
    Mock.Expect(Mock.Visible(abilities[index]), "ability " .. index .. " is not on show to be clicked")
    abilities[index].scripts.OnClick(abilities[index], "LeftButton")
end

-- the first ability is on show: the breath alone is on the floor
Mock.Expect(Selected() == 1, "the breath should be the one picked out, is " .. Selected())
Mock.Expect(actor.animation == 182, "she should breathe fire")
Mock.Expect(actor.effect == 4450, "with the fire of the spell on her")
local zones = Zones()
Mock.Expect(#zones == 1, "one danger at a time is on the floor, there are " .. #zones)
At(zones[1], 0, 30 * scale, "the breath cone's apex")
Mock.Expect(Near(zones[1].width, 2 * 45 * scale), "the breath reaches 45 yd")
-- a 120° wedge pointing north: a third of the circle, starting a third of the way round from the bottom
Mock.Expect(
    Near(zones[1].radialPercent, 1 / 3) and Near(zones[1].radialStart, 1 / 3),
    "the breath should be cut to 120° north"
)
Mock.Expect(Near(zones[1].alpha, 0.78), "the zone on show is strong enough to read")
Mock.Expect(abilities[1].name.text == "Spell 18435", "a row names its spell as the client does")
OnCard("45 yd range, 2 sec cast")
OnCard("Fire in a cone in front of her. Only the tank stands there.")
Mock.Snapshot("step-3-breath", DontWipeFrame)
-- the client reports the end once; she goes back to standing and a later report changes nothing
actor:OnAnimFinished()
Mock.Expect(actor.animation == 0, "she should stand once the breath has played")
Mock.Expect(actor.effect == nil, "and the fire goes with the cast")
actor.animation = 7
actor:OnAnimFinished()
Mock.Expect(actor.animation == 7, "the end of the idle animation must not be handled")

-- it stays on show until the viewer picks another
Mock.Advance(12)
Mock.Expect(Selected() == 1, "an ability stays until another is picked")
-- under the pointer a row shows the game's own tooltip of its spell
abilities[3].scripts.OnEnter(abilities[3])
Mock.Expect(Mock.tooltip == 15847, "the tooltip should be Tail Sweep's, is " .. tostring(Mock.tooltip))
abilities[3].scripts.OnLeave(abilities[3])
Mock.Expect(Mock.tooltip == nil, "the tooltip goes when the pointer leaves")

Pick(2)
Mock.Advance(0.4)
Mock.Expect(Selected() == 2 and actor.animation == 181, "Wing Buffet should be on show with its animation")
zones = Zones()
Mock.Expect(#zones == 1 and Near(zones[1].width, 2 * 20 * scale), "only the buffet's 20 yd is on the floor")
Mock.Expect(abilities[2].name.text == "Wing Buffet", "the second row is Wing Buffet")
Mock.Snapshot("step-3-buffet", DontWipeFrame)
OnCard("7.5 yd range, 1 sec cast")
Pick(3)
Mock.Advance(0.4)
Mock.Expect(Selected() == 3 and actor.animation == 180, "she should sweep her tail")
OnCard("30 yd range, Instant")
Pick(4)
Mock.Advance(0.4)
Mock.Expect(Selected() == 4, "Cleave should be on show, is " .. Selected())
Mock.Expect(#Zones() == 0, "an ability without a zone leaves the floor clear")
-- the client gave neither range nor cast time for this one: the line of facts is empty, not wrong
Mock.Expect(abilities[4].name.text == "Cleave", "the fourth row is Cleave")
OnCard("")

-- nothing happens behind a hidden window: a pick made just before waits for it to be shown again
Pick(3)
Mock.Slash("/tactics")
Mock.Advance(6)
Mock.Slash("/tactics")
Mock.Expect(Selected() == 3 and actor.animation == 0, "the move to the pick must wait while the window is hidden")
Mock.Advance(0.4)
Mock.Expect(actor.animation == 180, "shown again, the move ends and she sweeps her tail")
OnCard("30 yd range, Instant")

-- the preparation list brings back the room before the pull; the phase starts from its first step
Mock.Click("Prep")
Mock.Advance(1.5)
Text("Preparation")
Mock.Expect(actor.animation == 100 and #Zones() == 0, "beside the list she sleeps again, with no zones")
Mock.Click("Phase 1")
Mock.Advance(1.5)
Text("1 / 3")
Mock.Expect(Row("Phase 1").enabled == false and Row("Prep").enabled == true, "Phase 1 is the row on show again")
Mock.ClickPage(1)
Mock.ClickPage(1)
Mock.Advance(1.5)
Text("3 / 3")

-- a phase's last step leads on to the next phase
Mock.Expect(Mock.PageArrow(1).enabled == true and Mock.PageArrow(-1).enabled == true, "a phase's last step leads on")

-- a click in the middle of a move carries on from what is on screen
Mock.ClickPage(-1)
Mock.Advance(0.45)
local midway = Tokens("Ranged")[1].point[5]
Mock.ClickPage(1)
Mock.Advance(0.05)
Mock.Expect(math.abs(Tokens("Ranged")[1].point[5] - midway) < 8, "a click during a move must not jump")
Mock.Advance(1.5)
Text("3 / 3")
Mock.Expect(Selected() == 1, "a step starts with its first ability: the pick of an earlier visit is forgotten")

-- an ability picked while the raid is still walking in does not hurry the walk
Mock.ClickPage(-1)
Mock.Advance(1.5)
Mock.ClickPage(1)
Mock.Advance(0.2)
Pick(2)
Mock.Advance(0.4)
Mock.Expect(Tokens("Melee")[1].point[5] < 20 * scale, "a pick during a move must not cut the move short")
Mock.Advance(1)
At(Tokens("Melee")[1], -24 * scale, 28 * scale, "melee, arrived")
Mock.Expect(Selected() == 2 and actor.animation == 181, "the pick made on the way should be on show")

-- back to step 1: zones and abilities leave and the raid returns to the entrance
Mock.ClickPage(-1)
Mock.ClickPage(-1)
Mock.Advance(1.5)
Text("1 / 3")
Mock.Expect(Mock.PageArrow(-1).enabled == false and Mock.PageArrow(1).enabled == true, "on the first step only > works")
Mock.Expect(#Zones() == 0, "back on step 1 the zones are gone")
Mock.Expect(#Abilities() == 0, "back on step 1 the abilities are gone")
At(Tokens("Tank")[1], 4 * scale, -50 * scale, "the tank, back at the entrance")
for _, text in ipairs(Mock.Widgets("FontString")) do
    Mock.Expect(not (text.shown and text.text == "North wall"), "a label of another step is still shown")
end

-- back to the raids and into the guide again: it is found as it was left
Mock.ClickPage(1)
Mock.Advance(1.5)
Mock.Click("Raids")
Text("Raids")
for _, text in ipairs(Mock.Widgets("FontString")) do
    Mock.Expect(not (Mock.Visible(text) and text.text == "2 / 3"), "the guide's page is hidden behind the home screen")
end
wipe(DontWipeDB.log)
Mock.Advance(5)
Mock.Expect(Mock.Journal() == "", "nothing moves in a guide that is not on show")
Mock.ClickHolding("Onyxia")
Text("2 / 3")
Mock.Expect(Row("Phase 1").enabled == false, "the phase the viewer left is the one on show")

-- phase 2: she hovers; every step arrives, and Deep Breath's line is a box on the floor
wipe(DontWipeDB.log)
Mock.Click("Phase 2")
Mock.Advance(1.5)
Mock.ExpectLine("шаг 1 из сцены 2 показан")
ExpectHealth(25, "phase 2 is her health from 65% to 40%")
Text("She takes off")
Mock.Expect(actor.animation == 411, "she spits a Fireball from the air")
actor:OnAnimFinished()
Mock.Expect(actor.animation == 229, "and hovers again")
Mock.Expect(#Zones() == 1 and Near(Zones()[1].width, 16 * scale), "Fireball's 8 yd splash is on the floor")
Mock.Snapshot("phase-2-fireball", DontWipeFrame)
Mock.ClickPage(1)
Mock.Advance(1.5)
Text("Whelps hatch")
-- the creatures of a step are models in the boss's scene, hidden again when the step has none;
-- a model's place is told in its own measure, the scene's divided by the model's scale
local function Models(displayID)
    local found = {}
    for _, model in ipairs(Mock.Widgets("ModelSceneActor")) do
        if model.displayID == displayID and model.shown then found[#found + 1] = model end
    end
    return found
end
Mock.Expect(#Models(397) == 8, "a pack of four whelps stands for the many at each cave")
Mock.Expect(Models(397)[1].scale == 4 and Models(397)[1].alpha == 1, "at their scale, in full")
Mock.Expect(Near(Models(397)[1].position[2] * 4, 52 / 1.8), "the west pack is out of its cave, 52 yd west")
Mock.Expect(#Models(8570) == 1, "and there is still one Onyxia")
local eggs = 0
for _, model in ipairs(Mock.Widgets("ModelSceneActor")) do
    if model.fileID == 200964 and model.shown then eggs = eggs + 1 end
end
Mock.Expect(eggs == 8, "four eggs lie in each cave, there are " .. eggs)
Mock.Snapshot("phase-2-whelps", DontWipeFrame)
Mock.ClickPage(1)
Mock.Advance(1.5)
Text("Kill the whelps")
Mock.Expect(#Models(397) == 8, "the same whelps")
Mock.Expect(Near(Models(397)[1].position[2] * 4, 40 / 1.8), "have run to the off-tank at the cave's mouth")
Text("AoE here")
Mock.Snapshot("phase-2-kill-whelps", DontWipeFrame)
Mock.ClickPage(1)
Mock.Advance(1.5)
Text("Lair Guards")
Mock.Expect(#Models(397) == 0 and #Models(8711) == 2, "the whelps are gone and two guards stand in the room")
Mock.Expect(
    Near(Models(8711)[1].position[2] * 3, 38 / 1.8) and Near(Models(8711)[2].position[2] * 3, -38 / 1.8),
    "one guard at each side of the room, 76 yd apart"
)
At(Tokens("Off-tank")[1], -38 * scale, -50 * scale, "the west off-tank, before its guard")
Mock.Expect(Near(Zones()[1].width, 24 * scale), "Blast Nova's 12 yd are on the floor")
Mock.Snapshot("phase-2-guards", DontWipeFrame)
Mock.ClickPage(1)
Mock.Advance(1.5)
Text("5 / 5")
Text("Deep Breath")
-- she flies the line for as long as the breath is shown: 130 yd in 5 s, and again from the start;
-- the move to the step took 0.9 of the 1.5 s, so she has flown for 0.6 s (the mock's clock
-- steps by 0.05 s and drifts by a step or two)
local function Flown(yards)
    return math.abs(actor.position[1] * 1.8 - yards) < 5
end
Mock.Expect(actor.animation == 411 and actor.effect == 4570, "she breathes")
Mock.Expect(Flown(50 - 26 * 0.6), "and has left the north end of the line")
Mock.Advance(1)
Mock.Expect(Flown(50 - 26 * 1.6), "a second later she is 26 yd further down it")
actor:OnAnimFinished()
Mock.Expect(actor.animation == 411, "and breathes on when the animation has played once")
Mock.Advance(5)
Mock.Expect(Flown(50 - 26 * 1.6), "five seconds later she is there again")
local line
for _, texture in ipairs(Mock.Widgets("Texture")) do
    if Mock.Visible(texture) and Near(texture.height or 0, 156 * scale) then line = texture end
end
Mock.Expect(line ~= nil and Near(line.width, 30 * scale), "the breath's line is 30 yd wide and 156 yd long")
At(line or {}, 0, -20 * scale, "the breath's line")
Mock.Snapshot("phase-2-breath", DontWipeFrame)

-- past the phase's last step is the next phase: she lands and stands; back at the wall she roars
Mock.ClickPage(1)
Mock.Advance(1.5)
Mock.Expect(Row("Phase 3").enabled == false, "the step after a phase's last is the next phase's first")
ExpectHealth(40, "phase 3 is her health from 40% to the kill")
Text("She lands")
Mock.Expect(actor.animation == 0 and #Zones() == 0, "landed, she stands and nothing is on the floor")
Mock.Snapshot("phase-3-landing", DontWipeFrame)
Mock.ClickPage(1)
Mock.Advance(1.5)
Text("Fear and lava")
Mock.Expect(#Abilities() == 6 and Selected() == 1, "all six abilities are listed, the roar picked")
Mock.Expect(actor.animation == 55 and #Zones() == 0, "she roars, and no zone offers a way out of the fear")
Mock.Snapshot("phase-3-fear", DontWipeFrame)
-- the end of an animation reported after the viewer has left the page still returns her to rest
Mock.Click("Raids")
actor:OnAnimFinished()
Mock.Expect(actor.animation == 0, "the roar's end, reported on the home screen, should leave her standing")
Mock.ClickHolding("Onyxia")
Mock.ClickPage(1)
Mock.Advance(1.5)
Text("Whelps again")
Mock.Expect(#Models(397) == 8, "both packs are gathered on the free off-tank")
Mock.Expect(Mock.PageArrow(1).enabled == false, "the guide's last step has nowhere further to go")
Mock.Snapshot("phase-3-whelps", DontWipeFrame)

-- the viewer's role: what is for it stays bright, the rest is faded, on the board and in the lines
local function RoleButton(role)
    for _, button in ipairs(Mock.Widgets("Button")) do
        if button.role == role and Mock.Visible(button) then return button end
    end
    Mock.Expect(false, "no role button " .. role)
    return { scripts = {}, badge = {} }
end
local function PickRole(role)
    local button = RoleButton(role)
    button.scripts.OnClick(button, "LeftButton")
end
local function Faded(widget)
    return Near(widget.alpha or 1, 0.4)
end
Mock.Expect(DontWipeDB.role == nil and not Faded(RoleButton("healer")), "no role is picked at first")
Mock.Expect(
    not Faded(Exactly("Free off-tank: gather the new whelps in the middle.")),
    "with no role every line is bright"
)
local tankButton = RoleButton("tank")
tankButton.scripts.OnEnter(tankButton)
Mock.Expect(Mock.tooltip == "Tank", "a role's badge says its name when pointed at")
tankButton.scripts.OnLeave(tankButton)
local clicks = Mock.sounds[SOUNDKIT.IG_CHARACTER_INFO_TAB] or 0
PickRole("tank")
Mock.Expect(Mock.sounds[SOUNDKIT.IG_CHARACTER_INFO_TAB] == clicks + 1, "a pick clicks as a tab does")
Mock.ExpectLine("роль: tank")
Mock.Expect(DontWipeDB.role == "tank", "the role picked is kept in the saved variables")
Mock.Expect(not Faded(RoleButton("tank")) and not RoleButton("tank").badge.desaturated, "the tank sign stays as it is")
Mock.Expect(Faded(RoleButton("healer")) and RoleButton("healer").badge.desaturated, "the other badges are faded grey")
Mock.Expect(not Faded(Exactly("Free off-tank: gather the new whelps in the middle.")), "the tank's line is bright")
Mock.Expect(Faded(Exactly("Damage: AoE them once they are gathered.")), "a line for the damage dealers is faded")
Mock.Expect(not Faded(Exactly("Do not let whelps reach the healers.")), "a line for tanks among others is bright")
Mock.Expect(not Faded(Tokens("Tank")[1]), "the tank's token stays bright")
Mock.Expect(Faded(Tokens("Healers")[1]), "another role's token is faded")
Mock.Snapshot("role-tank", DontWipeFrame)
-- a move keeps the role: the step before is drawn with it
Mock.ClickPage(-1)
Mock.Advance(1.5)
Mock.Expect(Faded(Tokens("Healers")[1]), "a step moved to is drawn for the role")
PickRole("healer")
Mock.Expect(Faded(Tokens("Tank")[1]) and not Faded(Tokens("Healers")[1]), "another pick moves the mark")
-- the role picked again is put down
PickRole("healer")
Mock.ExpectLine("роль: нет")
Mock.Expect(DontWipeDB.role == nil and not Faded(Tokens("Tank")[1]), "put down, the role leaves everything bright")
Mock.Expect(not Faded(RoleButton("healer")) and not RoleButton("healer").badge.desaturated, "and every badge as it is")
Mock.ClickPage(1)
Mock.Advance(1.5)

-- the slash command and the compartment button hide and show the same window
Mock.Slash("/tac")
Mock.Expect(not DontWipeFrame:IsShown(), "/tac should hide the window")
DontWipe_Toggle()
Mock.Expect(DontWipeFrame:IsShown(), "the compartment button should show it again")

Mock.ExpectNoFailures()
Mock.Note(Mock.Journal())
