-- Scenario for the mock client: a guide without a preparation list. There is no PREP tab, the
-- player opens on the first step, and the phase tabs work.
local Guide = Mock.ns.use("tactics-domain-guide")
local Player = Mock.ns.use("tactics-feature-player")

local function Scene(id, title)
    return {
        id = id,
        title = title,
        steps = {
            {
                title = title .. " STEP",
                dos = {},
                donts = {},
                boss = { x = 0, y = 0, facing = 0 },
                tokens = { tank = { x = 0, y = 30 } },
                zones = {},
                labels = {},
                abilities = {},
            },
        },
    }
end

local guide, refusal = Guide.Load({
    id = "fixture",
    name = "Fixture",
    boss = { displayID = 8570, yardsPerUnit = 1.8 },
    arena = { art = "OnyxiasLair", x = 0.5, y = 0.5, mapWidth = 483, radius = 85 },
    prep = {},
    tokens = { { id = "tank", role = "tank", label = "TANK" } },
    scenes = { Scene("p1", "PHASE 1"), Scene("p2", "PHASE 2") },
})
Mock.Expect(guide ~= nil, "the fixture guide should load: " .. tostring(refusal))
Player.Setup(guide)

local function Shown(text)
    for _, label in ipairs(Mock.Widgets("FontString")) do
        if label.text == text and Mock.Visible(label) then return true end
    end
    return false
end

Mock.Slash("/tactics")
for _, button in ipairs(Mock.Widgets("Button")) do
    Mock.Expect(button.text ~= "PREP", "a guide without preparation has no PREP tab")
end
Mock.Advance(1.5)
Mock.Expect(Shown("PHASE 1 STEP"), "the player should open on the first step")
Mock.Click("PHASE 2")
Mock.Advance(1.5)
Mock.Expect(Shown("PHASE 2 STEP"), "a phase tab should show that phase")

for _, line in ipairs(DontWipeDB.log) do
    Mock.Expect(not line:find("!", 1, true), "journal reports a failure: " .. line)
end
