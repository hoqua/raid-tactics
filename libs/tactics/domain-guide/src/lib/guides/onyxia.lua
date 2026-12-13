-- Onyxia, WoW Forever. Ability shapes are from the client's spell data; positions follow guides
-- written for Forever and are to be checked on a pull (docs/PLAYER-STEP-1.md).
local _, ns = ...
local Guide = ns.lib("tactics-domain-guide")

-- She is tanked near the north wall with her head to the wall. The wall is 78 yd north of the arena's
-- centre and her nose is 18 yd ahead of her own centre (seen in game), so this leaves the tank 15 yd.
local AT_WALL = { x = 0, y = 45 }

-- Tokens are kept a label's width apart: about 24 yd side by side, 18 yd one above the other.
local AT_ENTRANCE = {
    tank = { x = 4, y = -30 },
    ["healers-w"] = { x = -12, y = -50 },
    ["healers-e"] = { x = 12, y = -50 },
    backup = { x = -38, y = -50 },
    ["melee-e"] = { x = 38, y = -50 },
    ["ranged-w"] = { x = -36, y = -70 },
    ["melee-w"] = { x = -12, y = -70 },
    ["ranged-e"] = { x = 12, y = -70 },
}
-- The tank stands between her nose and the wall. Her wings reach 20 yd to each side, so the others
-- stand just outside them, and no further forward or back than 0.58 of their distance to her side:
-- that keeps them out of both 120° cones. Both sides are safe, so every role is shown on both.
local IN_PLACE = {
    tank = { x = 0, y = 70 },
    backup = { x = 24, y = 52 },
    ["melee-w"] = { x = -24, y = 43 },
    ["melee-e"] = { x = 24, y = 34 },
    ["ranged-w"] = { x = -44, y = 64 },
    ["ranged-e"] = { x = 44, y = 64 },
    ["healers-w"] = { x = -44, y = 22 },
    ["healers-e"] = { x = 44, y = 22 },
}
local TANK_AT_WALL = {}
for id, place in pairs(AT_ENTRANCE) do
    TANK_AT_WALL[id] = place
end
TANK_AT_WALL.tank = IN_PLACE.tank

local NORTH_WALL = { id = "wall", text = "NORTH WALL", tone = "note", x = 0, y = 80 }

Guide._shipped = Guide._shipped or {}
table.insert(Guide._shipped, {
    id = "onyxia",
    name = "Onyxia",
    boss = { displayID = 8570, yardsPerUnit = 1.8 },
    arena = { art = "OnyxiasLair", x = 0.676, y = 0.439, mapWidth = 483.118, radius = 85 },
    -- entry rules are Blizzard's own for Forever; the rest is what Forever kills were seen to use
    prep = {
        {
            title = "TO ENTER",
            lines = {
                {
                    item = 16309,
                    text = "Drakefire Amulet: every raider needs their own. Carrying it in your bags is enough.",
                },
                { text = "Up to 40 players at level 60. One kill a week." },
            },
        },
        {
            title = "BRING",
            lines = {
                { item = 13457, text = "Greater Fire Protection Potion: drink it before she flies up." },
                { text = "Fire resistance gear helps. There is no known minimum." },
            },
        },
        {
            title = "FIRE RESISTANCE",
            lines = {
                { spell = 19900, text = "Fire Resistance Aura: +60 for the paladin's party within 30 yd." },
                { spell = 10538, text = "Fire Resistance Totem: +60 for the shaman's party within 30 yd of it." },
            },
        },
        {
            title = "FEAR IN PHASE 3",
            lines = {
                { spell = 6346, text = "Fear Ward on the main tank before she lands." },
                { spell = 8143, text = "Tremor Totem in the tank's group, within 30 yd of the tank." },
                { spell = 18499, text = "Berserker Rage: the warrior tank's own answer to the fear." },
            },
        },
    },
    tokens = {
        { id = "tank", role = "tank", label = "TANK" },
        { id = "backup", role = "tank", label = "BACKUP TANK" },
        { id = "melee-w", role = "melee", label = "MELEE" },
        { id = "melee-e", role = "melee", label = "MELEE" },
        { id = "ranged-w", role = "ranged", label = "RANGED" },
        { id = "ranged-e", role = "ranged", label = "RANGED" },
        { id = "healers-w", role = "healer", label = "HEALERS" },
        { id = "healers-e", role = "healer", label = "HEALERS" },
    },
    scenes = {
        {
            id = "p1",
            title = "PHASE 1",
            health = "100% to 65%",
            steps = {
                {
                    title = "THE PULL",
                    dos = { "Tank runs in first, healers right behind." },
                    donts = { "Do not run past the tank." },
                    boss = { x = 2, y = 38, facing = 180, idle = 100 }, -- Sleep
                    tokens = AT_ENTRANCE,
                    zones = {},
                    labels = { { id = "first", text = "TANK RUNS IN FIRST", tone = "note", x = 4, y = -16 } },
                    abilities = {},
                },
                {
                    title = "TURN HER TO THE WALL",
                    dos = { "Tank: stand between her and the north wall, a few steps away from the wall." },
                    donts = { "Do not attack before she faces the wall." },
                    boss = { x = AT_WALL.x, y = AT_WALL.y, facing = 0 },
                    tokens = TANK_AT_WALL,
                    zones = {},
                    labels = { NORTH_WALL },
                    abilities = {},
                },
                {
                    title = "STAND AT HER SIDES",
                    dos = {
                        "Only the tank stands in front of her.",
                        "Everyone else beside her, outside her wings.",
                    },
                    donts = { "Everyone but the tank: never in front of her or behind her." },
                    boss = { x = AT_WALL.x, y = AT_WALL.y, facing = 0 },
                    tokens = IN_PLACE,
                    -- from the client's spell data: 120° cones measured from her centre
                    zones = {
                        {
                            id = "breath",
                            shape = "cone",
                            x = AT_WALL.x,
                            y = AT_WALL.y,
                            radius = 45,
                            facing = 0,
                            arc = 120,
                        },
                        {
                            id = "buffet",
                            shape = "cone",
                            x = AT_WALL.x,
                            y = AT_WALL.y,
                            radius = 20,
                            facing = 0,
                            arc = 120,
                        },
                        {
                            id = "tail",
                            shape = "cone",
                            x = AT_WALL.x,
                            y = AT_WALL.y,
                            radius = 30,
                            facing = 180,
                            arc = 120,
                        },
                    },
                    labels = {
                        NORTH_WALL,
                        { id = "tail", text = "TAIL SWEEP", tone = "danger", x = 0, y = 25 },
                    },
                    abilities = {
                        -- the four she uses before lift-off in Forever kill logs; Knock Away is seen
                        -- only after she lands at 40%
                        { spell = 18435, zone = "breath", animation = 182 }, -- Flame Breath, DragonSpit
                        { spell = 18500, zone = "buffet", animation = 181 }, -- Wing Buffet, DragonStomp (unseen)
                        { spell = 15847, zone = "tail", animation = 180 }, -- Tail Sweep, DragonTail
                        { spell = 19983, animation = 16 }, -- Cleave, AttackUnarmed (unseen)
                    },
                },
            },
        },
    },
})
