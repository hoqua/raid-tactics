-- Scenario for the mock client: open the player, walk the Onyxia guide forwards and back, and check
-- what is on the board and beside it at each step. Passing means the wiring and the arithmetic hold,
-- not that it looks right in the game.
local DO = "|A:common-icon-checkmark:14:14|a "
local DONT = "|A:common-icon-redx:14:14|a "
local function Journal()
    return table.concat(DontWipeDB.log or {}, "\n")
end

local function ExpectLine(text)
    Mock.Expect(Journal():find(text, 1, true) ~= nil, "journal has no line with: " .. text .. "\n" .. Journal())
end

local function Near(value, expected)
    return type(value) == "number" and math.abs(value - expected) < 0.001
end

local function Text(fragment)
    for _, text in ipairs(Mock.Widgets("FontString")) do
        if text.shown and (text.text or ""):find(fragment, 1, true) then return text end
    end
    Mock.Expect(false, "no text on screen with: " .. fragment)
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

-- the red discs on the floor that are shown, widest first
local function Zones()
    local shown = {}
    for _, texture in ipairs(Mock.Widgets("Texture")) do
        if texture.colour and Near(texture.colour[1], 1) and Near(texture.colour[2], 0.2) and texture.shown then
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
        if button.selected and button.shown then buttons[#buttons + 1] = button end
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

local function Button(text)
    for _, button in ipairs(Mock.Widgets("Button")) do
        if button.text == text then return button end
    end
    return {}
end

local function Card()
    for _, frame in ipairs(Mock.Widgets("Frame")) do
        if frame.width == 300 and frame.height == 160 then return frame end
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

Mock.spells[18500] = { name = "Wing Buffet", iconID = 136002, castTime = 1500, minRange = 0, maxRange = 7.5 }
Mock.spells[15847] = { name = "Tail Sweep", iconID = 136000, castTime = 0, minRange = 0, maxRange = 30 }
Mock.spells[19983] = { name = "Cleave", iconID = 136001 }
Mock.itemIcons[16309], Mock.itemIcons[13457] = 133345, 134787

Mock.Slash("/tactics")
local scale = 480 / 170 -- pixels per yard: 480 px across an arena of radius 85
local actor = Mock.Widgets("ModelSceneActor")[1]
local scene = Mock.Widgets("ModelScene")[1]
ExpectLine("плеер открыт: Onyxia")
Mock.Expect(
    Near(scene.cameraPitch, math.pi / 2) and Near(scene.cameraYaw, 0),
    "the camera should look straight down, north up"
)
Mock.Expect(actor.displayID == 8570, "the boss should be Onyxia's model")
-- the camera covers 170 yd with 1.8 yd per scene unit; the map is laid out to the same scale
local span = 170 / 1.8
local height = span / (2 * math.tan(0.25) * (480 / math.sqrt(2 * 480 * 480)))
Mock.Expect(Near(scene.cameraPosition[3], height), "the camera should stand " .. height .. " above the arena")
local laidOut
for _, frame in ipairs(Mock.Widgets("Frame")) do
    if Near(frame.width, 483.118 * scale) then laidOut = frame end
end
Mock.Expect(laidOut ~= nil, "the map should be laid out at " .. scale .. " px per yard")
At(laidOut or {}, 240 - 0.676 * 483.118 * scale, -(240 - 0.439 * 483.118 * scale / 1.5), "the map's corner")

-- the Onyxia guide has a preparation list, so the player opens on it
Text("TO ENTER")
Text("Drakefire Amulet: every raider needs their own.")
Text("Fire Resistance Aura: +60 for the paladin's party within 30 yd.")
Text("FEAR IN PHASE 3")
Mock.Expect(Button("PREP").enabled == false, "PREP is the tab on show")
Mock.Click("PHASE 1")

-- step 1, the pull: she sleeps at her resting place, facing south; no zones, no abilities
Mock.Advance(1.5)
ExpectLine("шаг 1 из сцены 1 показан")
Text("STEP 1/3")
Text("PHASE 1  ·  100% to 65%")
Text("THE PULL")
Text(DO .. "Tank runs in first, healers right behind.")
Text(DONT .. "Do not run past the tank.")
Mock.Expect(actor.animation == 100, "she should sleep on step 1")
local north, west = actor:GetPosition()
Mock.Expect(Near(north, 38 / 1.8) and Near(west, -2 / 1.8), "she should lie 38 yd north and 2 yd east, in scene units")
Mock.Expect(Near(actor.yaw, -math.pi), "she should face south")
At(Tokens("TANK")[1], 4 * scale, -30 * scale, "the tank")
Mock.Expect(Tokens("TANK")[1].badge.atlas == "UI-LFG-RoleIcon-Tank", "the tank should wear the tank badge")
Mock.Expect(Tokens("RANGED")[1].badge.atlas == "UI-LFG-RoleIcon-RangedDPS", "ranged should wear the ranged badge")
Mock.Expect(Tokens("HEALERS")[1].badge.atlas == "UI-LFG-RoleIcon-Healer", "healers should wear the healer badge")
Mock.Expect(Tokens("MELEE")[1].badge.atlas == "UI-LFG-RoleIcon-DPS", "melee should wear the damage badge")
Mock.Expect(#Tokens("MELEE") == 2 and #Tokens("RANGED") == 2 and #Tokens("HEALERS") == 2, "two of each role")
At(Text("TANK RUNS IN FIRST"), 4 * scale, -16 * scale, "the pull's label")
Mock.Expect(#Zones() == 0, "step 1 has no zones")
Mock.Expect(#Abilities() == 0 and Card().shown == false, "step 1 has no abilities and no card")
for _, text in ipairs(Mock.Widgets("FontString")) do
    Mock.Expect(text.text ~= "ABILITIES", "a step without abilities has no heading for them")
end
-- nothing changes while the step is watched
Mock.Advance(10)
Mock.Expect(actor.animation == 100, "she should stay asleep")

-- step 3: everyone at her sides, her abilities shown in turn
Mock.Click(">")
Mock.Click(">")
Mock.Advance(0.45)
local moving = Tokens("MELEE")[1].point[5]
Mock.Expect(moving > -70 * scale and moving < 43 * scale, "melee should be on the way between two steps")
Mock.Expect(actor.animation == 0, "she should stand while things move")
Mock.Advance(0.5)
ExpectLine("шаг 3 из сцены 1 показан")
Text("STEP 3/3")
Text("STAND AT HER SIDES")
Text("ABILITIES")
Mock.Expect(Near(actor.yaw, 0), "she should face north at the wall")
At(Tokens("MELEE")[1], -24 * scale, 43 * scale, "melee on the west side")
At(Tokens("MELEE")[2], 24 * scale, 34 * scale, "melee on the east side")
At(Tokens("HEALERS")[2], 44 * scale, 22 * scale, "healers on the east side")
At(Text("NORTH WALL"), 0, 80 * scale, "the wall's label")
local tail, wall = Text("TAIL SWEEP").textColour or {}, Text("NORTH WALL").textColour or {}
Mock.Expect(Near(tail[2], 0.35) and Near(wall[2], 0.9), "a danger label is red and a note is pale")

local abilities = Abilities()
Mock.Expect(#abilities == 4, "step 3 has four abilities, shows " .. #abilities)
Mock.Expect(abilities[1].icon.texture == 136243 and abilities[3].icon.texture == 136000, "each shows its spell's icon")

-- the first ability: the breath is at full strength, the other zones are dimmed
Mock.Expect(Selected() == 1, "the breath should be the one picked out, is " .. Selected())
Mock.Expect(actor.animation == 182, "she should breathe fire")
local zones = Zones()
Mock.Expect(#zones == 3, "step 3 shows breath, tail and buffet")
At(zones[1] or {}, 0, 45 * scale, "the breath cone's apex")
Mock.Expect(Near((zones[1] or {}).width, 2 * 45 * scale), "the breath reaches 45 yd")
-- a 120° wedge pointing north: a third of the circle, starting a third of the way round from the bottom
Mock.Expect(
    Near((zones[1] or {}).radialPercent, 1 / 3) and Near((zones[1] or {}).radialStart, 1 / 3),
    "the breath should be cut to 120° north"
)
Mock.Expect(
    Near(zones[1].alpha, 0.4) and Near(zones[2].alpha, 0.12) and Near(zones[3].alpha, 0.12),
    "only the breath is lit"
)
OnCard("Spell 18435")
OnCard("45 yd range  ·  2 sec cast")
OnCard("Deals damage.")
-- the client reports the end once; she goes back to standing and a later report changes nothing
actor:OnAnimFinished()
Mock.Expect(actor.animation == 0, "she should stand once the breath has played")
actor.animation = 7
actor:OnAnimFinished()
Mock.Expect(actor.animation == 7, "the end of the idle animation must not be handled")

-- an ability is on show for 4 s from the click that brought it, the walk included (0.95 s so far)
Mock.Advance(2.9)
Mock.Expect(Selected() == 1, "the breath should still be on show after 3.85 s")
Mock.Advance(0.6)
Mock.Expect(Selected() == 2, "Wing Buffet should be next, is " .. Selected())
Mock.Expect(actor.animation == 181, "she should play the buffet's animation")
zones = Zones()
Mock.Expect(Near(zones[1].alpha, 0.12) and Near(zones[3].alpha, 0.4), "only the buffet is lit")
OnCard("Wing Buffet")
OnCard("7.5 yd range  ·  1.5 sec cast")
Mock.Advance(4)
Mock.Expect(Selected() == 3, "Tail Sweep should be next, is " .. Selected())
Mock.Expect(actor.animation == 180, "she should sweep her tail")
OnCard("30 yd range  ·  Instant")
Mock.Advance(4)
Mock.Expect(Selected() == 4, "Cleave should be next, is " .. Selected())
zones = Zones()
Mock.Expect(Near(zones[1].alpha, 0.12) and Near(zones[2].alpha, 0.12), "an ability without a zone lights none")
-- the client gave neither range nor cast time for this one: the line of facts is empty, not wrong
OnCard("Cleave")
OnCard("")
Mock.Advance(4)
Mock.Expect(Selected() == 1, "after the last ability the first comes again")

-- a click picks an ability and it stays
abilities[3].scripts.OnClick(abilities[3], "LeftButton")
Mock.Advance(0.4)
Mock.Expect(Selected() == 3 and actor.animation == 180, "the clicked ability should be on show")
Mock.Advance(12)
Mock.Expect(Selected() == 3, "a picked ability should stay")
-- nothing happens behind a hidden window: the pick is there when it is shown again
Mock.Slash("/tactics")
Mock.Advance(6)
Mock.Slash("/tactics")
Mock.Expect(Selected() == 3 and actor.animation == 180, "hiding and showing must not change what is on show")
OnCard("Tail Sweep")

-- a look at the preparation list and back to the same phase keeps the step and the pick
Mock.Click("PREP")
Mock.Advance(6)
Mock.Click("PHASE 1")
Text("STEP 3/3")
Mock.Expect(Selected() == 3 and actor.animation == 180, "back from PREP the viewer is where they were")
Mock.Expect(Button("PHASE 1").enabled == false and Button("PREP").enabled == true, "PHASE 1 is the tab on show again")

-- the last step has nowhere further to go
Mock.Expect(Button(">").enabled == false and Button("<").enabled == true, "on the last step only < works")
Mock.Expect(Button("PHASE 1").enabled == false, "the tab of the scene on show is the selected one")

-- a click in the middle of a move carries on from what is on screen
Mock.Click("<")
Mock.Advance(0.45)
local midway = Tokens("RANGED")[1].point[5]
Mock.Click(">")
Mock.Advance(0.05)
Mock.Expect(math.abs(Tokens("RANGED")[1].point[5] - midway) < 8, "a click during a move must not jump")
Mock.Advance(1.5)
Text("STEP 3/3")
-- back on the step the abilities go round again
Mock.Expect(Selected() == 1, "a step starts with its first ability")
Mock.Advance(3)
Mock.Expect(Selected() == 2, "the pick of an earlier visit is forgotten")

-- an ability picked while the raid is still walking in does not hurry the walk
Mock.Click("<")
Mock.Advance(1.5)
Mock.Click(">")
Mock.Advance(0.2)
abilities[2].scripts.OnClick(abilities[2], "LeftButton")
Mock.Advance(0.4)
Mock.Expect(Tokens("MELEE")[1].point[5] < 40 * scale, "a pick during a move must not cut the move short")
Mock.Advance(1)
At(Tokens("MELEE")[1], -24 * scale, 43 * scale, "melee, arrived")
Mock.Expect(Selected() == 2 and actor.animation == 181, "the pick made on the way should be on show")

-- back to step 1: zones and abilities leave and the raid returns to the entrance
Mock.Click("<")
Mock.Click("<")
Mock.Advance(1.5)
Text("STEP 1/3")
Mock.Expect(Button("<").enabled == false and Button(">").enabled == true, "on the first step only > works")
Mock.Expect(#Zones() == 0, "back on step 1 the zones are gone")
Mock.Expect(#Abilities() == 0, "back on step 1 the abilities are gone")
At(Tokens("TANK")[1], 4 * scale, -30 * scale, "the tank, back at the entrance")
for _, text in ipairs(Mock.Widgets("FontString")) do
    Mock.Expect(not (text.shown and text.text == "NORTH WALL"), "a label of another step is still shown")
end

-- the slash command and the compartment button hide and show the same window
Mock.Slash("/tac")
Mock.Expect(not DontWipeFrame:IsShown(), "/tac should hide the window")
DontWipe_Toggle()
Mock.Expect(DontWipeFrame:IsShown(), "the compartment button should show it again")

for _, line in ipairs(DontWipeDB.log) do
    Mock.Expect(not line:find("!", 1, true), "journal reports a failure: " .. line)
end
Mock.Note(Journal())
