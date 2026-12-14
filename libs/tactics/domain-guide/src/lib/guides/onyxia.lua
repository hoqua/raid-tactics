-- Onyxia, WoW Forever. Ability shapes are from the client's spell data; positions follow guides
-- written for Forever and are to be checked on a pull (docs/ONYXIA.md).
local _, ns = ...
local Guide = ns.lib("tactics-domain-guide")

-- Places are yards from the middle of the view, which lies 20 yd north of the room's own middle.
-- She is tanked near the north wall with her head to the wall. The wall is 58 yd north of the view's
-- middle and her nose is 18 yd ahead of her own centre (seen in game), so this leaves the tank 10 yd.
local AT_WALL = { x = 0, y = 30 }

-- At the entrance tokens are kept a label's width apart: 24 yd side by side, 20 yd one above the
-- other. A tank's name stands beside its badge, so a tank ends its row.
local AT_ENTRANCE = {
    adds = { x = -36, y = -50 },
    tank = { x = 4, y = -50 },
    ["melee-w"] = { x = -38, y = -70 },
    ["healers-w"] = { x = -12, y = -70 },
    ["healers-e"] = { x = 12, y = -70 },
    backup = { x = 38, y = -70 },
    ["ranged-w"] = { x = -24, y = -90 },
    ["melee-e"] = { x = 0, y = -90 },
    ["ranged-e"] = { x = 24, y = -90 },
}
-- The tank stands at her nose, 19 yd from her centre: inside Wing Buffet's 20 yd, as on a pull. Her
-- wings reach 20 yd to each side, so the others stand just outside them, and no further forward or
-- back than 0.58 of their distance to her side: that keeps them out of both 120° cones. Both sides
-- are safe, so melee, ranged and healers are shown on both; the room is 88 yd wide there. The third
-- tank waits further back for whelps hatched by mistake.
local IN_PLACE = {
    tank = { x = 0, y = 49 },
    backup = { x = 24, y = 33 },
    ["melee-w"] = { x = -24, y = 28 },
    ["melee-e"] = { x = 24, y = 19 },
    ["ranged-w"] = { x = -41, y = 52 },
    ["ranged-e"] = { x = 41, y = 52 },
    ["healers-w"] = { x = -41, y = 16 },
    ["healers-e"] = { x = 41, y = 16 },
    adds = { x = -14, y = -22 },
}
-- While she is in the air: an off-tank at the mouth of each egg cave (the mouths lie about 10 yd
-- south of the view's middle, 46 yd to each side) with melee behind it, everybody 10 yd or more
-- apart for Fireball, the main tank in the middle of the room, ready to take her when she lands.
local SPREAD = {
    tank = { x = 0, y = -44 },
    backup = { x = 36, y = -10 },
    adds = { x = -36, y = -10 },
    ["melee-w"] = { x = -28, y = -30 },
    ["melee-e"] = { x = 28, y = -30 },
    ["ranged-w"] = { x = -38, y = 30 },
    ["ranged-e"] = { x = 38, y = 30 },
    ["healers-w"] = { x = -22, y = 6 },
    ["healers-e"] = { x = 22, y = 6 },
}
-- The Lair Guards come in from the entrance: each off-tank takes one and holds it apart from the
-- other, melee stand outside Blast Nova's 12 yd, the main tank waits under her for stray whelps.
local AT_GUARDS = {}
for id, place in pairs(SPREAD) do
    AT_GUARDS[id] = place
end
AT_GUARDS.tank = { x = 0, y = -14 }
AT_GUARDS.adds = { x = -24, y = -64 }
AT_GUARDS.backup = { x = 24, y = -64 }
AT_GUARDS["melee-w"] = { x = -38, y = -82 }
AT_GUARDS["melee-e"] = { x = 38, y = -82 }
-- Out of the line she breathes along: here the one from north to south through the middle.
local OFF_THE_LINE = {}
for id, place in pairs(SPREAD) do
    OFF_THE_LINE[id] = place
end
OFF_THE_LINE.tank = { x = -24, y = -50 }
-- Where she comes down and which way she looks is not established: she is drawn in the middle,
-- facing the entrance, with the main tank alone in front of her and melee beyond her breath's 45 yd.
local AT_LANDING = {}
for id, place in pairs(SPREAD) do
    AT_LANDING[id] = place
end
AT_LANDING.tank = { x = 0, y = -16 }
AT_LANDING["melee-w"] = { x = -42, y = -34 }
AT_LANDING["melee-e"] = { x = 42, y = -34 }
-- The off-tank without a job on her meets the whelps between the caves.
local AT_WHELPS = {}
for id, place in pairs(IN_PLACE) do
    AT_WHELPS[id] = place
end
AT_WHELPS.adds = { x = 0, y = -14 }
local TANK_AT_WALL = {}
for id, place in pairs(AT_ENTRANCE) do
    TANK_AT_WALL[id] = place
end
TANK_AT_WALL.tank = IN_PLACE.tank

local NORTH_WALL = { id = "wall", text = "North wall", tone = "note", x = 0, y = 60 }
-- the egg caves open on the west and east flanks
local function Eggs(text, y)
    return { id = "eggs-w", text = text, tone = "danger", x = -62, y = y }, {
        id = "eggs-e",
        text = text,
        tone = "danger",
        x = 62,
        y = y,
    }
end
local EGGS_W, EGGS_E = Eggs("Whelp eggs", -22)
local WHELPS_W, WHELPS_E = Eggs("Whelps", -22)
-- from the client's spell data: 120° cones measured from her centre
local BREATH = { id = "breath", shape = "cone", x = AT_WALL.x, y = AT_WALL.y, radius = 45, facing = 0, arc = 120 }
local BUFFET = { id = "buffet", shape = "cone", x = AT_WALL.x, y = AT_WALL.y, radius = 20, facing = 0, arc = 120 }
local TAIL = { id = "tail", shape = "cone", x = AT_WALL.x, y = AT_WALL.y, radius = 30, facing = 180, arc = 120 }

Guide._shipped = Guide._shipped or {}
table.insert(Guide._shipped, {
    id = "onyxia",
    name = "Onyxia",
    place = "Level 60, 40 players",
    banner = "onyxia-banner",
    boss = { displayID = 8570, yardsPerUnit = 1.8 },
    -- the view is centred 20 yd north of the room's middle and takes in the way from the entrance
    arena = { art = "OnyxiasLair", x = 0.676, y = 0.377, mapWidth = 483.118, radius = 105 },
    -- entry rules are Blizzard's own for Forever; the rest, three tanks included, is what Forever
    -- raids were seen to use
    prep = {
        {
            title = "The raid",
            lines = {
                { item = 16309, text = "Drakefire Amulet: each raider carries their own in their bags." },
                { text = "Up to 40 players at level 60. One kill a week." },
                { text = "Most raids bring three tanks: one on her, two for the adds." },
            },
        },
        {
            title = "Bring",
            lines = {
                { item = 13457, text = "Greater Fire Protection Potion: drink before she flies up." },
                { text = "Fire resistance gear helps. No known minimum." },
            },
        },
        {
            title = "Fire resistance",
            lines = {
                { spell = 19900, text = "Fire Resistance Aura: +60 for the paladin's party in 30 yd." },
                { spell = 10538, text = "Fire Resistance Totem: +60 for the shaman's party in 30 yd." },
            },
        },
        {
            title = "Fear in phase 3",
            lines = {
                { spell = 6346, text = "Fear Ward on the tank before she lands." },
                { spell = 8143, text = "Tremor Totem in the tank's group, within 30 yd of the tank." },
                { spell = 18499, text = "Berserker Rage: the warrior tank's answer to the fear." },
            },
        },
    },
    tokens = {
        { id = "tank", role = "tank", label = "Tank" },
        { id = "backup", role = "tank", label = "Off-tank" },
        { id = "adds", role = "tank", label = "Off-tank" },
        { id = "melee-w", role = "melee", label = "Melee" },
        { id = "melee-e", role = "melee", label = "Melee" },
        { id = "ranged-w", role = "ranged", label = "Ranged" },
        { id = "ranged-e", role = "ranged", label = "Ranged" },
        { id = "healers-w", role = "healer", label = "Healers" },
        { id = "healers-e", role = "healer", label = "Healers" },
    },
    scenes = {
        {
            title = "Phase 1",
            health = "100% to 65%",
            steps = {
                {
                    title = "The pull",
                    dos = { "Tank runs in first, healers right behind." },
                    donts = { "Do not run past the tank." },
                    boss = { x = 2, y = 18, facing = 180, idle = 100 }, -- Sleep
                    tokens = AT_ENTRANCE,
                    zones = {},
                    labels = { { id = "first", text = "Tank runs in first", tone = "note", x = 4, y = -36 } },
                    abilities = {},
                },
                {
                    title = "Turn her to the wall",
                    dos = { "Tank stands between her and the north wall, a few steps away from the wall." },
                    donts = { "Do not attack before she faces the wall." },
                    boss = { x = AT_WALL.x, y = AT_WALL.y, facing = 0 },
                    tokens = TANK_AT_WALL,
                    zones = {},
                    labels = { NORTH_WALL },
                    abilities = {},
                },
                {
                    title = "Stand at her sides",
                    dos = {
                        "Tank alone in front of her.",
                        "Raid at her sides, between head and tail.",
                        "One off-tank stays second on threat.",
                    },
                    donts = {
                        "Never stand in front: breath and cleave kill.",
                        "Stay off her tail: it throws you into the eggs.",
                    },
                    boss = { x = AT_WALL.x, y = AT_WALL.y, facing = 0 },
                    tokens = IN_PLACE,
                    zones = { BREATH, BUFFET, TAIL },
                    labels = { NORTH_WALL, EGGS_W, EGGS_E },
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
        {
            title = "Phase 2",
            health = "65% to 40%",
            steps = {
                {
                    title = "She takes off",
                    dos = {
                        "Spread out, 10 yd apart: Fireball splashes 8 yd.",
                        "Off-tanks and melee go to the egg caves.",
                        "Ranged keep hitting her in the air.",
                    },
                    donts = { "Do not stand in the eggs." },
                    boss = { x = 0, y = 4, facing = 180, idle = 229 }, -- FlyStand
                    tokens = SPREAD,
                    zones = { { id = "fireball", shape = "circle", x = 38, y = 30, radius = 8 } },
                    labels = { EGGS_W, EGGS_E },
                    abilities = { { spell = 18392, zone = "fireball", animation = 411 } }, -- Fireball, FlyDragonSpit (unseen)
                },
                {
                    title = "Whelps",
                    dos = {
                        "Off-tanks gather the whelps at each cave.",
                        "Give them a moment, then AoE the pack.",
                        "The first pack: everybody helps.",
                    },
                    donts = { "Do not AoE before the tanks have them." },
                    boss = { x = 0, y = 4, facing = 180, idle = 229 },
                    tokens = SPREAD,
                    zones = {},
                    labels = { WHELPS_W, WHELPS_E },
                    abilities = { { spell = 20172 } }, -- Summon Onyxian Whelp
                },
                {
                    title = "Lair Guards",
                    dos = {
                        "One off-tank on each guard, apart from the raid.",
                        "Melee kill the guards.",
                    },
                    donts = {
                        "Do not stay within 12 yd of a guard casting Blast Nova.",
                        "Do not stand within 5 yd of a guard's tank: Ignite Weapon.",
                    },
                    boss = { x = 0, y = 4, facing = 180, idle = 229 },
                    tokens = AT_GUARDS,
                    zones = {
                        { id = "nova", shape = "circle", x = 24, y = -72, radius = 12 },
                        { id = "ignite", shape = "circle", x = -24, y = -64, radius = 5 },
                    },
                    labels = { { id = "guards", text = "Lair Guards", tone = "danger", x = 0, y = -92 } },
                    abilities = {
                        { spell = 1298428, zone = "nova" }, -- Blast Nova
                        { spell = 1298438, zone = "ignite" }, -- Ignite Weapon
                    },
                },
                {
                    title = "Deep Breath",
                    dos = {
                        "Find her head: the fire runs straight across the room.",
                        "Step sideways out of her line.",
                    },
                    donts = { "Do not cross the line until the fire is gone." },
                    boss = { x = 0, y = 20, facing = 180, idle = 229 },
                    tokens = OFF_THE_LINE,
                    -- one of the four lines through the middle that Forever guides draw; its width is
                    -- not measured anywhere, 30 yd is a guess
                    zones = { { id = "line", shape = "box", x = 0, y = -20, width = 30, depth = 156 } },
                    labels = {},
                    abilities = { { spell = 1297517, zone = "line", animation = 411 } }, -- Breath
                },
            },
        },
        {
            title = "Phase 3",
            health = "40% to the kill",
            steps = {
                {
                    title = "She lands",
                    dos = {
                        "Stop damage until the main tank has her.",
                        "Tank turns her to the north wall again.",
                        "Fear Ward and Tremor Totem on the tank.",
                    },
                    donts = { "Do not pull threat: she turns into the raid." },
                    boss = { x = 0, y = 4, facing = 180 },
                    tokens = AT_LANDING,
                    zones = {},
                    labels = {},
                    abilities = {},
                },
                {
                    title = "Fear and lava",
                    dos = {
                        "Same places as in phase 1.",
                        "Stand on solid floor between the cracks.",
                        "Leave room between you and the eggs: fear makes you run.",
                    },
                    donts = {
                        "Never in front, never at the tail.",
                        "Do not out-threat the tank after Knock Away.",
                    },
                    boss = { x = AT_WALL.x, y = AT_WALL.y, facing = 0 },
                    tokens = IN_PLACE,
                    zones = {
                        { id = "roar", shape = "circle", x = AT_WALL.x, y = AT_WALL.y, radius = 35 },
                        BREATH,
                        BUFFET,
                        TAIL,
                    },
                    labels = { NORTH_WALL, EGGS_W, EGGS_E },
                    abilities = {
                        { spell = 22686, zone = "roar", animation = 55 }, -- Bellowing Roar, BattleRoar (unseen)
                        { spell = 1297431 }, -- Lava Eruption: bursts from the cracks during the fear
                        { spell = 19633, animation = 118 }, -- Knock Away, SpecialUnarmed (unseen)
                        -- Cleave is hers here too; a step lists six
                        { spell = 18435, zone = "breath", animation = 182 },
                        { spell = 18500, zone = "buffet", animation = 181 },
                        { spell = 15847, zone = "tail", animation = 180 },
                    },
                },
                {
                    title = "Whelps again",
                    dos = {
                        "About a minute after she lands, whelps come again.",
                        "The free off-tank gathers them in the middle, then AoE.",
                    },
                    donts = { "Do not let whelps reach the healers." },
                    boss = { x = AT_WALL.x, y = AT_WALL.y, facing = 0 },
                    tokens = AT_WHELPS,
                    zones = {},
                    labels = { NORTH_WALL, WHELPS_W, WHELPS_E },
                    abilities = { { spell = 20172 } },
                },
            },
        },
    },
})
