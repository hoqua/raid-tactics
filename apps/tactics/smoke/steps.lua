-- Scenario for the mock client: a guide of its own, for what the shipped guide does not exercise:
-- the layout of the preparation list, an item and a spell the client lacks, a second phase, an
-- ability on a step whose idle is not Stand, a step with a single ability, steps with two, one and
-- no DO lines, and a fight that does not go by the boss's health.
local Guide = Mock.ns.use("tactics-domain-guide")
local Player = Mock.ns.use("tactics-feature-player")

local function Step(dos, donts, idle, abilities)
    return {
        title = "TITLE",
        dos = dos,
        donts = donts,
        boss = { x = 0, y = 0, facing = 0, idle = idle },
        tokens = { tank = { x = 0, y = 30 } },
        zones = {},
        labels = {},
        abilities = abilities,
    }
end

local guide, refusal = Guide.Load({
    id = "fixture",
    name = "Fixture",
    boss = { displayID = 8570, yardsPerUnit = 1.8 },
    arena = { art = "OnyxiasLair", x = 0.5, y = 0.5, mapWidth = 483, radius = 85 },
    prep = {
        {
            title = "TO ENTER",
            lines = {
                { item = 16309, text = "The amulet." },
                { item = 5, text = "An item the client lacks." },
                { text = "Forty players." },
            },
        },
        { title = "BRING", lines = { { spell = 19900, text = "The aura." }, { spell = 4, text = "A lost spell." } } },
        { title = "THIRD", lines = { { text = "Below the first." } } },
    },
    tokens = { { id = "tank", role = "tank", label = "TANK" } },
    scenes = {
        {
            title = "PHASE 1",
            steps = {
                Step(
                    { "First.", "Second." },
                    { "Never." },
                    100,
                    { { spell = 1, note = "Burns.", animation = 182 }, { spell = 2, note = "Bites." } }
                ),
                Step({}, { "No.", "Not this." }, nil, { { spell = 3, note = "Sweeps.", animation = 180 } }),
            },
        },
        {
            title = "PHASE 2",
            steps = {
                Step(
                    { "Later." },
                    {},
                    nil,
                    { { spell = 5, note = "Stings.", cast = 0 }, { spell = 6, note = "Roars." } }
                ),
            },
        },
    },
})
Mock.Expect(guide ~= nil, "the fixture guide should load: " .. tostring(refusal))
Player.Setup({ guide }, nil, function() end)

local function Label(text)
    for _, label in ipairs(Mock.Widgets("FontString")) do
        if label.text == text then return label end
    end
    Mock.Expect(false, "no label with exactly: " .. text)
    return {}
end

-- a part of the bar of the fight, by its title
local function Row(text)
    for _, button in ipairs(Mock.Widgets("Button")) do
        if button.text == text and button.surface then return button end
    end
    Mock.Expect(false, "no row " .. text)
    return {}
end

Mock.itemIcons[16309] = 133345
Mock.spells[4] = false
Mock.spells[5] = { name = "Spell 5", iconID = 1, maxRange = 0 }
Mock.Slash("/tactics")
Mock.ClickHolding("Fixture")
local actor = Mock.Widgets("ModelSceneActor")[1]

-- a guide with a preparation list opens on it: the list stands beside the arena, in the place of
-- the step's column, and the caption has no step buttons
local prepView, stepView
for _, frame in ipairs(Mock.Widgets("Frame")) do
    if frame.width == 300 and frame.height == 570 then
        if frame == Label("TO ENTER").parent.parent then
            prepView = frame
        else
            stepView = frame
        end
    end
end
Mock.Expect(stepView and prepView.shown and not stepView.shown, "the player should open on the preparation list")
Mock.Expect(Row("Prep").enabled == false and Row("PHASE 1").enabled == true, "Prep is the row on show")
Mock.Expect(Mock.Visible(Label("Preparation")), "the caption names the list")
Mock.Expect(Mock.PageArrow(1) == nil and Mock.PageArrow(-1) == nil, "the list has no steps to walk")
local amulet, aura, third = Label("The amulet."), Label("The aura."), Label("THIRD")
local function IconOf(label)
    return label.point and label.point[2] or {}
end
Mock.Expect(IconOf(amulet).texture == 133345, "an item's line shows the item's icon")
local second = IconOf(Label("An item the client lacks.")).point or {}
Mock.Expect(second[5] == -38 - 34, "a group's second line is a line's height under its first")
Mock.Expect(IconOf(aura).texture == 136243, "a spell's line shows the spell's icon")
Mock.Expect(IconOf(Label("Forty players.")).texture == nil, "a line without an item or spell has no icon")
-- a group is a panel with its heading inside; each hangs under the one before
local function PanelOf(heading)
    return heading.point and heading.point[2] or {}
end
local first, second, last = PanelOf(Label("TO ENTER")), PanelOf(Label("BRING")), PanelOf(third)
Mock.Expect(first.width == 300 and first.point[2] == prepView, "the first group is the column's width, at its top")
Mock.Expect(
    second.point[2] == first and second.point[3] == "BOTTOMLEFT" and last.point[2] == second,
    "each group hangs under the one before"
)
-- what the client lacks is said in the journal and costs only the icon
Mock.Expect(
    Mock.Journal():find("! у клиента нет предмета 5", 1, true),
    "a missing item is journalled"
)
Mock.Expect(
    Mock.Journal():find("! клиент не знает заклинания 4", 1, true),
    "a missing spell is journalled"
)
-- the arena beside the list shows the room before the pull: the first step is not announced and
-- none of its abilities plays
Mock.ExpectLine("подготовка показана")
Mock.Advance(1.5)
Mock.Expect(not Mock.Journal():find("шаг", 1, true), "the list is no step of the fight")
Mock.Expect(actor.animation == 100, "the boss idles beside the list")

-- a phase row puts the step's column back and starts the phase's first step
wipe(DontWipeDB.log)
Mock.Click("PHASE 1")
Mock.Expect(stepView.shown and not prepView.shown, "a phase row should show the step's column")
Mock.Expect(Row("Prep").enabled == true and Row("PHASE 1").enabled == false, "PHASE 1 is the row on show")
Mock.Expect(actor.animation == 100, "she should be in the step's idle animation while things move")
Mock.Advance(1.5)
Mock.Expect(Mock.Journal():find("шаг 1 из сцены 1 показан", 1, true), "the first step should arrive")

-- the card says what the guide says of the ability on show
Label("Burns.")
-- a fight that does not go by her health still has its bar: the phases share it alike
Mock.Expect(math.abs(Row("PHASE 1").width - Row("PHASE 2").width) < 0.001, "the phases' parts are alike")
-- every DO and DON'T is a line of its own, one under another, with its mark before it
local function Mark(text)
    local mark = Label(text).point[2]
    Mock.Expect(Mock.Visible(mark), "the mark of '" .. text .. "' should be on show")
    return mark
end
local first, second, never = Mark("First."), Mark("Second."), Mark("Never.")
Mock.Expect(
    first.atlas == "common-icon-checkmark" and never.atlas == "common-icon-redx",
    "a tick for DO, a cross for DON'T"
)
Mock.Expect(
    first.point[5] == -38 and second.point[5] == -38 - 24,
    "the second line is a line and a gap under the first"
)
Mock.Expect(never.point[5] == -38 - 48, "DON'T follows the last DO")

-- the first ability plays once and she returns to this step's idle, not to Stand
Mock.Expect(actor.animation == 182, "the ability's animation should play on arrival")
actor:OnAnimFinished()
Mock.Expect(actor.animation == 100, "she should return to the step's idle animation")
-- an ability without an animation leaves her in the idle one
local picks = {}
for _, button in ipairs(Mock.Widgets("Button")) do
    if button.selected and button.icon and Mock.Visible(button) then picks[#picks + 1] = button end
end
picks[2].scripts.OnClick(picks[2], "LeftButton")
Mock.Advance(0.5)
Mock.Expect(actor.animation == 100, "an ability without an animation should not start one")
actor:OnAnimFinished()
Mock.Expect(actor.animation == 100, "and the idle animation's end is not handled")
picks[1].scripts.OnClick(picks[1], "LeftButton")
Mock.Advance(0.5)
Mock.Expect(actor.animation == 182, "the first ability's animation should play again when it is picked again")

-- leaving in the middle of an animation: its end, arriving during the move, must change nothing
Mock.ClickPage(1)
Mock.Expect(actor.animation == 0, "she should stand while things move to a step without an idle of its own")
actor.animation = 7
actor:OnAnimFinished()
Mock.Expect(actor.animation == 7, "an end reported after leaving a step must not set that step's idle")
Mock.Advance(1.5)
Mock.Expect(actor.animation == 180, "the second step's ability should play")

-- a step without DO lines: both DON'T lines are there, from the top, and the third line is gone
Mock.Expect(Mark("No.").atlas == "common-icon-redx" and Mark("No.").point[5] == -38, "DON'T starts at the top")
Mark("Not this.")
Mock.Expect(not Mock.Visible(Label("Never.")), "a line the step does not have is hidden")
-- a single ability stays on show: nothing restarts its animation
actor:OnAnimFinished()
Mock.Expect(actor.animation == 0, "without an idle of its own a step returns to Stand")
Mock.Advance(10)
Mock.Expect(actor.animation == 0, "a step's only ability is not shown again and again")

-- hidden and shown again, a pending end still returns her to the idle animation
Mock.ClickPage(-1)
Mock.Advance(1.5)
Mock.Expect(actor.animation == 182, "the first step's ability should play again on arrival")
Mock.Slash("/tactics")
Mock.Slash("/tactics")
actor:OnAnimFinished()
Mock.Expect(actor.animation == 100, "the end reported after hiding and showing still counts")

-- another phase's row shows that phase's first step and first ability
wipe(DontWipeDB.log)
Mock.Click("PHASE 2")
Mock.Advance(1.5)
Mock.Expect(
    Mock.Journal():find("шаг 1 из сцены 2 показан", 1, true),
    "the second scene's step should arrive"
)
Mock.Expect(Row("PHASE 2").enabled == false and Row("PHASE 1").enabled == true, "PHASE 2 is the row on show")
Label("Later.")
Label("Spell 5")
-- a melee spell has no range to speak of, and the cast time is the guide's, not the client's
Label("Instant")

-- and back to the list, beside the first picture again: every phase row can be clicked again
wipe(DontWipeDB.log)
Mock.Click("Prep")
Mock.Advance(1.5)
Mock.Expect(prepView.shown and not stepView.shown, "Prep should show the list again")
Mock.ExpectLine("подготовка показана")
Mock.Expect(actor.animation == 100, "the list brings the room before the pull back")
Mock.Expect(
    Row("Prep").enabled == false and Row("PHASE 1").enabled == true and Row("PHASE 2").enabled == true,
    "Prep is the row on show again"
)

Mock.ExpectNoFailures()
