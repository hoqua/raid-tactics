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
-- The Lair Guards come in from the entrance: each off-tank takes one to its own side of the room,
-- 76 yd from the other, all melee are on the west guard, the one killed first, outside its Blast
-- Nova's 12 yd, the main tank waits under her for stray whelps.
local AT_GUARDS = {}
for id, place in pairs(SPREAD) do
    AT_GUARDS[id] = place
end
AT_GUARDS.tank = { x = 0, y = -14 }
AT_GUARDS.adds = { x = -38, y = -50 }
AT_GUARDS.backup = { x = 38, y = -50 }
AT_GUARDS["melee-w"] = { x = -54, y = -66 }
AT_GUARDS["melee-e"] = { x = -22, y = -66 }
-- The whelps are held at the cave mouths: melee of each side stand on their pack.
local ON_WHELPS = {}
for id, place in pairs(SPREAD) do
    ON_WHELPS[id] = place
end
ON_WHELPS["melee-w"] = { x = -24, y = -24 }
ON_WHELPS["melee-e"] = { x = 24, y = -24 }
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

-- a DO or DON'T line for the roles named; a line that is plain text is for everybody
local function For(text, ...)
    return { text = text, roles = { ... } }
end

local NORTH_WALL = { id = "wall", text = "North wall", tone = "note", x = 0, y = 60 }
-- hers on the ground, in Phase 1 and again in Phase 3
local FLAME_BREATH = {
    spell = 18435,
    note = "Fire in a cone in front of her. Only the tank stands there.",
    cast = 2,
    zone = "breath",
    animation = 182, -- DragonSpit
    effect = 4450,
}
local WING_BUFFET = {
    spell = 18500,
    note = "Knocks back everyone in front of her.",
    cast = 1,
    zone = "buffet",
    animation = 181, -- DragonStomp (unseen)
    effect = 2189,
}
local TAIL_SWEEP = {
    spell = 15847,
    note = "Hits behind her and throws players away, often into the eggs.",
    cast = 0,
    zone = "tail",
    animation = 180, -- DragonTail
    effect = 3509,
}

-- the egg caves open on the west and east flanks; a caption sits under the eggs, clear of the models
local function Eggs(text)
    return { id = "eggs-w", text = text, tone = "danger", x = -70, y = -44 }, {
        id = "eggs-e",
        text = text,
        tone = "danger",
        x = 70,
        y = -44,
    }
end
local EGGS_W, EGGS_E = Eggs("Whelp eggs")
-- a pack's caption sits under it where it comes out of the cave
local WHELPS_W = { id = "whelps-w", text = "Whelps", tone = "danger", x = -52, y = -38 }
local WHELPS_E = { id = "whelps-e", text = "Whelps", tone = "danger", x = 52, y = -38 }
-- from straight above nothing tells her flying from her standing: it is said beside her
local IN_THE_AIR = { id = "air", text = "In the air", tone = "note", x = 0, y = 34 }
-- from the client's spell data: 120° cones measured from her centre
local BREATH = { id = "breath", shape = "cone", x = AT_WALL.x, y = AT_WALL.y, radius = 45, facing = 0, arc = 120 }
local BUFFET = { id = "buffet", shape = "cone", x = AT_WALL.x, y = AT_WALL.y, radius = 20, facing = 0, arc = 120 }
local TAIL = { id = "tail", shape = "cone", x = AT_WALL.x, y = AT_WALL.y, radius = 30, facing = 180, arc = 120 }

-- A pack of whelps: four stand for the many, far enough apart that their wings do not cross (a
-- whelp is about 10 yd long and 17 across the wings here), each with its head to `facing`. The same
-- ids stand in every pack of a side, so between two steps the pack runs from one place to the other.
local function Pack(side, x, y, facing)
    local spots = { { 0, 9 }, { 0, -9 }, { 10, 0 }, { -10, 0 } }
    local pack = {}
    for index, spot in ipairs(spots) do
        pack[index] =
            { id = "whelp-" .. side .. index, creature = "whelp", x = x + spot[1], y = y + spot[2], facing = facing }
    end
    return pack
end

local function Both(west, east)
    local all = {}
    for _, creature in ipairs(west) do
        all[#all + 1] = creature
    end
    for _, creature in ipairs(east) do
        all[#all + 1] = creature
    end
    return all
end

-- Four eggs deep in each cave; they lie there through the whole fight.
local EGGS = {}
for index, spot in ipairs({ { 70, -2 }, { 80, -12 }, { 70, -24 }, { 82, -28 } }) do
    EGGS[#EGGS + 1] = { id = "egg-w" .. index, creature = "egg", x = -spot[1], y = spot[2], facing = 0 }
    EGGS[#EGGS + 1] = { id = "egg-e" .. index, creature = "egg", x = spot[1], y = spot[2], facing = 0 }
end

-- Out of both egg caves (the mouths lie 46 yd either side, about 10 yd south of the middle), clear
-- of the eggs, and then gathered on the off-tank that waits at each mouth.
local WHELPS_HATCH = Both(EGGS, Both(Pack("w", -52, -12, 90), Pack("e", 52, -12, 270)))
local WHELPS_HELD = Both(EGGS, Both(Pack("w", -40, -14, 60), Pack("e", 40, -14, 300)))
-- in Phase 3 one off-tank has both packs between the caves
local WHELPS_GATHERED = Both(EGGS, Both(Pack("w", -18, -22, 60), Pack("e", 18, -22, 300)))

-- An ability's `cast` is given where client data or logs name it (docs/ONYXIA.md); the client's
-- own figure is the viewer's, shortened by haste.
-- An ability's `effect` is the spell visual kit the classic client's data gives the caster for the
-- cast of that spell (for the precast where the cast has none). Deep Breath is Forever's own
-- spell: its kit is that of the classic Deep Breath, 17086. None was seen on Forever yet.
Guide._shipped = Guide._shipped or {}
table.insert(Guide._shipped, {
    id = "onyxia",
    name = "Onyxia",
    place = "Level 60, 40 players",
    banner = "onyxia-banner",
    boss = { displayID = 8570, yardsPerUnit = 1.8 },
    -- Display IDs are those of Onyxian Whelp and Onyxian Lair Guard in open server data, where
    -- Onyxia's own is the 8570 seen in game. The whelp was seen on Forever, about 1.4 by 2.4 scene
    -- units, an egg 1.3 across; the guard not yet. The scales are a guess at what reads from above
    -- beside her: at scale 2 a whelp was a speck.
    creatures = {
        { id = "whelp", displayID = 397, scale = 4 },
        -- 12891, the display of the later Onyxian Lair Guard, was taken by the client and showed
        -- nothing; 8711 is the Onyxian Warder that stands in the classic lair
        { id = "guard", displayID = 8711, scale = 3 },
        -- world/goober/g_dragoneggblack.m2, which the Forever build is known to hold. The lair's
        -- own doodad, 201745, was taken by the client and showed nothing at scale 4
        { id = "egg", fileID = 200964, scale = 5 },
    },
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
            health = { from = 100, to = 65 },
            steps = {
                {
                    title = "The pull",
                    dos = { For("Tank runs in first, healers right behind.", "tank", "healer") },
                    donts = { For("Do not run past the tank.", "healer", "melee", "ranged") },
                    boss = { x = 2, y = 18, facing = 180, idle = 100 }, -- Sleep
                    tokens = AT_ENTRANCE,
                    creatures = EGGS,
                    zones = {},
                    labels = { { id = "first", text = "Tank runs in first", tone = "note", x = 4, y = -36 } },
                    abilities = {},
                },
                {
                    title = "Turn her to the wall",
                    dos = { For("Tank stands between her and the north wall, a few steps away from the wall.", "tank") },
                    donts = { For("Do not attack before she faces the wall.", "melee", "ranged") },
                    boss = { x = AT_WALL.x, y = AT_WALL.y, facing = 0 },
                    tokens = TANK_AT_WALL,
                    creatures = EGGS,
                    zones = {},
                    labels = { NORTH_WALL },
                    abilities = {},
                },
                {
                    title = "Stand at her sides",
                    dos = {
                        For("Tank alone in front of her.", "tank"),
                        For("Raid at her sides, between head and tail.", "healer", "melee", "ranged"),
                        For("One off-tank stays second on threat.", "tank"),
                    },
                    donts = {
                        For("Never stand in front: breath and cleave kill.", "healer", "melee", "ranged"),
                        "Stay off her tail: it throws you into the eggs.",
                    },
                    boss = { x = AT_WALL.x, y = AT_WALL.y, facing = 0 },
                    tokens = IN_PLACE,
                    creatures = EGGS,
                    zones = { BREATH, BUFFET, TAIL },
                    labels = { NORTH_WALL, EGGS_W, EGGS_E },
                    abilities = {
                        -- the four she uses before lift-off in Forever kill logs; Knock Away is seen
                        -- only after she lands at 40%
                        FLAME_BREATH,
                        WING_BUFFET,
                        TAIL_SWEEP,
                        { spell = 19983, note = "Hits the tank and whoever stands next to the tank.", animation = 16 }, -- Cleave, AttackUnarmed (unseen)
                    },
                },
            },
        },
        {
            title = "Phase 2",
            health = { from = 65, to = 40 },
            steps = {
                {
                    title = "She takes off",
                    dos = {
                        "Spread out, 10 yd apart: Fireball splashes 8 yd.",
                        For("Off-tanks and melee go to the egg caves.", "tank", "melee"),
                        For("Ranged keep hitting her in the air.", "ranged"),
                    },
                    donts = { "Do not stand in the eggs." },
                    boss = { x = 0, y = 4, facing = 180, idle = 229 }, -- FlyStand
                    tokens = SPREAD,
                    creatures = EGGS,
                    zones = { { id = "fireball", shape = "circle", x = 38, y = 30, radius = 8 } },
                    labels = { EGGS_W, EGGS_E, IN_THE_AIR },
                    abilities = {
                        {
                            spell = 18392,
                            note = "Hits one player and splashes those near. Stay spread.",
                            cast = 3,
                            zone = "fireball",
                            animation = 411,
                            effect = 4309,
                        },
                    }, -- Fireball, FlyDragonSpit (unseen)
                },
                {
                    title = "Whelps hatch",
                    dos = {
                        For("Off-tanks: wait at the cave mouths and pick the whelps up.", "tank"),
                        For("Healers: watch the off-tanks, many whelps hit at once.", "healer"),
                    },
                    donts = { For("Do not AoE before the tanks have them.", "melee", "ranged") },
                    boss = { x = 0, y = 4, facing = 180, idle = 229 },
                    tokens = SPREAD,
                    creatures = WHELPS_HATCH,
                    zones = {},
                    labels = { EGGS_W, EGGS_E, WHELPS_W, WHELPS_E, IN_THE_AIR },
                    abilities = {
                        { spell = 20172, note = "Whelps pour out of both egg caves. An off-tank picks each pack up." },
                    }, -- Summon Onyxian Whelp
                },
                {
                    title = "Kill the whelps",
                    dos = {
                        For("The pack is on the off-tank: AoE it down.", "melee", "ranged"),
                        For("Melee and ranged of each side kill their pack.", "melee", "ranged"),
                        "The first pack: everybody helps.",
                    },
                    donts = { For("Do not let a whelp reach the healers.", "tank", "melee", "ranged") },
                    boss = { x = 0, y = 4, facing = 180, idle = 229 },
                    tokens = ON_WHELPS,
                    creatures = WHELPS_HELD,
                    zones = {},
                    labels = {
                        { id = "aoe-w", text = "AoE here", tone = "note", x = -40, y = -38 },
                        { id = "aoe-e", text = "AoE here", tone = "note", x = 40, y = -38 },
                        IN_THE_AIR,
                    },
                    abilities = {},
                },
                {
                    title = "Lair Guards",
                    dos = {
                        For("Off-tanks: take one guard each.", "tank"),
                        For("West tank pulls his to the west wall, east to the east.", "tank"),
                        For("Damage: kill the west guard first, then the east.", "melee", "ranged"),
                    },
                    donts = {
                        "Do not stay within 12 yd of a guard casting Blast Nova.",
                        For("Do not stand within 5 yd of a guard's tank: Ignite Weapon.", "healer", "melee", "ranged"),
                    },
                    boss = { x = 0, y = 4, facing = 180, idle = 229 },
                    tokens = AT_GUARDS,
                    -- each faces the off-tank that holds it, its back to the room
                    creatures = Both(EGGS, {
                        { id = "guard-w", creature = "guard", x = -38, y = -66, facing = 0 },
                        { id = "guard-e", creature = "guard", x = 38, y = -66, facing = 0 },
                    }),
                    zones = {
                        { id = "nova", shape = "circle", x = -38, y = -66, radius = 12 },
                        { id = "ignite", shape = "circle", x = -38, y = -50, radius = 5 },
                    },
                    labels = {
                        { id = "guard-w", text = "Kill first", tone = "danger", x = -38, y = -84 },
                        { id = "guard-e", text = "Lair Guard", tone = "danger", x = 38, y = -84 },
                    },
                    abilities = {
                        {
                            spell = 1298428,
                            note = "Fire all around the guard after a long cast. Step 12 yd away.",
                            cast = 5,
                            zone = "nova",
                        }, -- Blast Nova
                        {
                            spell = 1298438,
                            note = "Fire around the guard's tank. Everyone else stays 5 yd away.",
                            zone = "ignite",
                        }, -- Ignite Weapon
                    },
                },
                {
                    title = "Deep Breath",
                    dos = {
                        "Watch which way she turns: she breathes fire along that line.",
                        "Step sideways out of her line.",
                    },
                    donts = { "Do not cross the line until the fire is gone." },
                    boss = { x = 0, y = 50, facing = 180, idle = 229 },
                    tokens = OFF_THE_LINE,
                    creatures = EGGS,
                    -- one of the four lines through the middle that Forever guides draw; its width is
                    -- not measured anywhere, 30 yd is a guess
                    zones = { { id = "line", shape = "box", x = 0, y = -20, width = 30, depth = 156 } },
                    -- which way to go stays on the picture after the fire has passed
                    labels = {
                        { id = "out-w", text = "< Step out", tone = "note", x = -34, y = 10 },
                        { id = "out-e", text = "Step out >", tone = "note", x = 34, y = 10 },
                    },
                    -- she flies the line from its north end to its south, breathing all the way
                    abilities = {
                        {
                            spell = 1297517,
                            note = "Fire along the whole line she flies. Step sideways out of it.",
                            cast = 5,
                            zone = "line",
                            animation = 411, -- FlyDragonSpit
                            effect = 4570,
                            sweep = { x = 0, y = -80, seconds = 5 },
                        },
                    },
                },
            },
        },
        {
            title = "Phase 3",
            health = { from = 40, to = 0 },
            steps = {
                {
                    title = "She lands",
                    dos = {
                        For("Stop damage until the main tank has her.", "melee", "ranged"),
                        For("Tank turns her to the north wall again.", "tank"),
                        For("Fear Ward and Tremor Totem on the tank.", "healer"),
                    },
                    donts = { For("Do not pull threat: she turns into the raid.", "melee", "ranged") },
                    boss = { x = 0, y = 4, facing = 180 },
                    tokens = AT_LANDING,
                    creatures = EGGS,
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
                        For("Never in front, never at the tail.", "healer", "melee", "ranged"),
                        For("Do not out-threat the tank after Knock Away.", "melee", "ranged"),
                    },
                    boss = { x = AT_WALL.x, y = AT_WALL.y, facing = 0 },
                    tokens = IN_PLACE,
                    creatures = EGGS,
                    -- the roar has no zone: it fears the whole raid, there is nowhere to step out to
                    zones = {
                        BREATH,
                        BUFFET,
                        TAIL,
                    },
                    labels = { NORTH_WALL, EGGS_W, EGGS_E },
                    abilities = {
                        {
                            spell = 22686,
                            note = "Fears the whole raid. Fear Ward and Tremor Totem keep the tank on her.",
                            cast = 1.5,
                            animation = 55,
                            effect = 4310,
                        }, -- Bellowing Roar, BattleRoar (unseen)
                        {
                            spell = 1297431,
                            note = "Lava bursts from the cracks in the floor during the fear. Stand between them.",
                        }, -- Lava Eruption: bursts from the cracks during the fear
                        {
                            spell = 19633,
                            note = "Throws the tank back and cuts the tank's threat. Second on threat, hold back.",
                            cast = 0,
                            animation = 118,
                            effect = 517,
                        }, -- Knock Away, SpecialUnarmed (unseen)
                        -- Cleave is hers here too; a step lists six
                        FLAME_BREATH,
                        WING_BUFFET,
                        TAIL_SWEEP,
                    },
                },
                {
                    title = "Whelps again",
                    dos = {
                        For("Free off-tank: gather the new whelps in the middle.", "tank"),
                        For("Damage: AoE them once they are gathered.", "melee", "ranged"),
                    },
                    donts = { For("Do not let whelps reach the healers.", "tank", "melee", "ranged") },
                    boss = { x = AT_WALL.x, y = AT_WALL.y, facing = 0 },
                    tokens = AT_WHELPS,
                    creatures = WHELPS_GATHERED,
                    zones = {},
                    labels = {
                        NORTH_WALL,
                        EGGS_W,
                        EGGS_E,
                        { id = "aoe", text = "AoE here", tone = "note", x = 0, y = -46 },
                    },
                    abilities = {
                        {
                            spell = 20172,
                            note = "About a minute after she lands, whelps come from both caves again.",
                        },
                    },
                },
            },
        },
    },
})
