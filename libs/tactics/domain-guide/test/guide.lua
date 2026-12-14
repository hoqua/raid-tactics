local _, ns = ...
local Guide = ns.use("tactics-domain-guide")

-- A small guide that uses every field of the format; tests copy it and break one thing.
local function Valid()
    return {
        id = "boss",
        name = "Boss",
        boss = { displayID = 1, yardsPerUnit = 2 },
        arena = { art = "Room", x = 0.5, y = 0.5, mapWidth = 400, radius = 80 },
        prep = {
            {
                title = "TO ENTER",
                lines = {
                    { item = 16309, text = "Everyone wears the amulet." },
                    { spell = 19900, text = "One aura per group." },
                    { text = "Forty players." },
                },
            },
        },
        tokens = {
            { id = "tank", role = "tank", label = "TANK" },
            { id = "melee", role = "melee", label = "MELEE" },
        },
        scenes = {
            {
                title = "PHASE 1",
                health = "100% to 65%",
                steps = {
                    {
                        title = "FIRST",
                        dos = { "Do." },
                        donts = {},
                        boss = { x = 0, y = 0, facing = 350, idle = 100 },
                        tokens = { tank = { x = 0, y = 10 } },
                        zones = { { id = "front", shape = "cone", x = 0, y = 0, radius = 20, facing = 350, arc = 120 } },
                        labels = { { id = "wall", text = "WALL", tone = "note", x = 0, y = 40 } },
                        abilities = {},
                    },
                    {
                        title = "SECOND",
                        dos = {},
                        donts = { "Do not." },
                        boss = { x = 10, y = 20, facing = 10 },
                        tokens = { tank = { x = 10, y = 30 }, melee = { x = 20, y = 0 } },
                        zones = {
                            { id = "front", shape = "cone", x = 10, y = 20, radius = 40, facing = 10, arc = 60 },
                            { id = "pool", shape = "circle", x = -30, y = 0, radius = 12 },
                        },
                        labels = {
                            { id = "wall", text = "WALL", tone = "note", x = 10, y = 60 },
                            { id = "fire", text = "FIRE", tone = "danger", x = -30, y = 0 },
                        },
                        abilities = {
                            { spell = 101, zone = "front", animation = 182 },
                            { spell = 102, zone = "pool" },
                            { spell = 103 },
                        },
                    },
                },
            },
        },
    }
end

local function Refused(change, message)
    local raw = Valid()
    change(raw)
    local guide, refusal = Guide.Load(raw)
    Test.Equal(guide, nil)
    Test.Equal(refusal, message)
end

Test.Case("a valid guide loads and is returned as it is", function()
    local raw = Valid()
    Test.Equal(Guide.Load(raw) == raw, true)
    Test.Equal(raw, Valid())
end)

Test.Case("every shipped guide loads", function()
    Test.Equal(#Guide.Shipped() >= 1, true)
    for _, raw in ipairs(Guide.Shipped()) do
        local guide, refusal = Guide.Load(raw)
        Test.Equal(refusal, nil)
        Test.Equal(guide, raw)
    end
end)

Test.Case("Onyxia's tank stands inside the Wing Buffet that is drawn", function()
    local step = Guide.Shipped()[1].scenes[1].steps[3]
    local tank, buffet = step.tokens.tank, step.zones[2]
    Test.Equal(buffet.id, "buffet")
    local distance = math.sqrt((tank.x - step.boss.x) ^ 2 + (tank.y - step.boss.y) ^ 2)
    Test.Equal(distance <= buffet.radius, true)
end)

Test.Case("unknown fields are refused at every level", function()
    Refused(function(raw)
        raw.version = 2
    end, "guide.version is not a field of the format")
    Refused(function(raw)
        raw.scenes[1].steps[1].dont = {}
    end, "guide.scenes[1].steps[1].dont is not a field of the format")
    Refused(function(raw)
        raw.scenes[1].steps[2].zones[2].facing = 0
    end, "guide.scenes[1].steps[2].zones[2].facing is not a field of the format")
end)

Test.Case("missing and mistyped fields are refused", function()
    Refused(function(raw)
        raw.scenes = nil
    end, "guide.scenes must be a list")
    Refused(function(raw)
        raw.tokens = {}
    end, "guide.tokens must hold 1 to 20 entries, got 0")
    Refused(function(raw)
        raw.scenes[1].steps.extra = true
    end, "guide.scenes[1].steps must be a list without gaps or named keys")
    Refused(function(raw)
        raw.name = ""
    end, "guide.name must be text of 1 to 40 bytes, got 0 bytes")
    Refused(function(raw)
        raw.boss.displayID = 1.5
    end, "guide.boss.displayID must be a whole number from 1 to 10000000, got 1.5")
    Refused(function(raw)
        raw.scenes[1].steps[1].zones[1].arc = nil
    end, "guide.scenes[1].steps[1].zones[1].arc must be a number from 1 to 359")
end)

Test.Case("ids, roles and shapes are refused when wrong", function()
    Refused(function(raw)
        raw.tokens[2].id = "tank"
    end, "guide.tokens[2].id 'tank' is already used")
    Refused(function(raw)
        raw.tokens[1].id = "Main Tank"
    end, "guide.tokens[1].id must be an id of a-z, 0-9 and '-', at most 32 long, got Main Tank")
    Refused(function(raw)
        raw.tokens[2].role = "dps"
    end, "guide.tokens[2].role must be tank, melee, ranged or healer, got dps")
    Refused(function(raw)
        raw.scenes[1].steps[2].zones[2].shape = "square"
    end, "guide.scenes[1].steps[2].zones[2].shape must be circle, cone or box, got square")
    Refused(function(raw)
        raw.scenes[1].steps[2].tokens.tnak = { x = 0, y = 0 }
    end, "guide.scenes[1].steps[2].tokens.tnak names no token of guide.tokens")
end)

Test.Case("places must lie inside the arena and facings inside a turn", function()
    Refused(function(raw)
        raw.scenes[1].steps[2].tokens.tank.y = 95
    end, "guide.scenes[1].steps[2].tokens.tank.y must be a number from -80 to 80, got 95")
    Refused(function(raw)
        raw.scenes[1].steps[1].boss.facing = 360
    end, "guide.scenes[1].steps[1].boss.facing must be a number from 0 up to, not including, 360, got 360")
    Refused(function(raw)
        raw.scenes[1].steps[1].boss.x = 0 / 0
    end, "guide.scenes[1].steps[1].boss.x must be a number from -80 to 80, got " .. tostring(0 / 0))
end)

Test.Case("a picture lists the step's tokens in the guide's order and its zones", function()
    local guide = Guide.Load(Valid())
    Test.Equal(Guide.Picture(guide, 1, 1), {
        boss = { x = 0, y = 0, facing = 350 },
        tokens = { { id = "tank", role = "tank", label = "TANK", order = 1, x = 0, y = 10, alpha = 1 } },
        zones = { { id = "front", shape = "cone", x = 0, y = 0, radius = 20, facing = 350, arc = 120, alpha = 1 } },
        labels = { { id = "wall", text = "WALL", tone = "note", x = 0, y = 40, alpha = 1 } },
    })
    local second = Guide.Picture(guide, 1, 2)
    Test.Equal({ second.tokens[1].id, second.tokens[2].id }, { "tank", "melee" })
    Test.Equal(second.zones[2], { id = "pool", shape = "circle", x = -30, y = 0, radius = 12, alpha = 1 })
end)

Test.Case("a step that does not exist raises", function()
    local guide = Guide.Load(Valid())
    Test.Raises(function()
        Guide.Picture(guide, 1, 3)
    end, "no step 3 in scene 1 of guide boss")
    Test.Raises(function()
        Guide.Picture(guide, 2, 1)
    end, "no step 1 in scene 2")
end)

Test.Case("halfway everything is halfway, and facings turn the short way", function()
    local guide = Guide.Load(Valid())
    local half = Guide.Blend(Guide.Picture(guide, 1, 1), Guide.Picture(guide, 1, 2), 0.5)
    Test.Near(half.boss.x, 5)
    Test.Near(half.boss.y, 10)
    Test.Near(half.boss.facing, 0) -- 350 -> 10 through 0, not through 180
    Test.Near(half.tokens[1].y, 20)
    local front = half.zones[1]
    Test.Near(front.radius, 30)
    Test.Near(front.arc, 90)
    Test.Near(front.facing, 0)
    Test.Near(front.alpha, 1)
end)

Test.Case("what enters fades in at its place and what leaves fades out at its place", function()
    local guide = Guide.Load(Valid())
    local first, second = Guide.Picture(guide, 1, 1), Guide.Picture(guide, 1, 2)
    local forward = Guide.Blend(first, second, 0.5)
    Test.Equal({ forward.tokens[2].id, forward.tokens[2].x, forward.tokens[2].alpha }, { "melee", 20, 0.5 })
    Test.Equal({ forward.zones[2].id, forward.zones[2].alpha }, { "pool", 0.5 })
    local back = Guide.Blend(second, first, 0.5)
    Test.Equal({ back.tokens[1].id, back.tokens[2].id }, { "tank", "melee" })
    Test.Equal({ back.tokens[2].x, back.tokens[2].alpha }, { 20, 0.5 })
    Test.Equal({ back.zones[2].id, back.zones[2].x, back.zones[2].alpha }, { "pool", -30, 0.5 })
end)

Test.Case("movement eases: a quarter of the time is less than a quarter of the way", function()
    local guide = Guide.Load(Valid())
    local early = Guide.Blend(Guide.Picture(guide, 1, 1), Guide.Picture(guide, 1, 2), 0.25)
    Test.Near(early.boss.x, 10 * (0.25 * 0.25 * (3 - 0.5)))
end)

Test.Case("a blended picture can be the start of the next blend", function()
    local guide = Guide.Load(Valid())
    local first, second = Guide.Picture(guide, 1, 1), Guide.Picture(guide, 1, 2)
    local midway = Guide.Blend(first, second, 0.5)
    local returned = Guide.Blend(midway, first, 1)
    Test.Equal(returned.boss, first.boss)
    Test.Equal(returned.tokens[1], first.tokens[1])
    -- the half-shown token and zone go on fading from where they were
    local fading = Guide.Blend(midway, first, 0.5)
    Test.Equal({ fading.tokens[2].id, fading.tokens[2].alpha }, { "melee", 0.25 })
    Test.Equal({ fading.zones[2].id, fading.zones[2].alpha }, { "pool", 0.25 })
end)

Test.Case("scale follows the shorter side of the view, wide or tall", function()
    local arena = { mapWidth = 483, radius = 80 }
    local square, squareZoom = Guide.Scale(arena, 310, 310)
    Test.Near(square, 1.9375)
    Test.Near(squareZoom, 483 * 1.9375 / 310)
    local wide, wideZoom = Guide.Scale(arena, 620, 310)
    Test.Near(wide, 1.9375)
    Test.Near(wideZoom, 483 * 1.9375 / 620)
    local tall, tallZoom = Guide.Scale(arena, 310, 620)
    Test.Near(tall, 1.9375)
    Test.Near(tallZoom, 483 * 1.9375 / 310)
end)

Test.Case("the stage has north along x and west along y", function()
    local sceneX, sceneY, yaw = Guide.ToStage(0, 36, 0, 1.8)
    Test.Near(sceneX, 20)
    Test.Near(sceneY, 0)
    Test.Near(yaw, 0)
    sceneX, sceneY, yaw = Guide.ToStage(18, 0, 90, 1.8)
    Test.Near(sceneX, 0)
    Test.Near(sceneY, -10) -- east is the scene's negative y
    Test.Near(yaw, -math.pi / 2) -- turning clockwise is a negative yaw
end)

Test.Case("zones that share an id but not a shape cross-fade, as between two steps", function()
    local guide = Guide.Load(Valid())
    local cone = Guide.Picture(guide, 1, 1)
    local circle = Guide.Picture(guide, 1, 1)
    circle.zones[1] = { id = "front", shape = "circle", x = 50, y = 50, radius = 5, alpha = 1 }
    local half = Guide.Blend(cone, circle, 0.5)
    Test.Equal(#half.zones, 2)
    Test.Equal({ half.zones[1].shape, half.zones[1].x, half.zones[1].alpha }, { "circle", 50, 0.5 })
    Test.Equal({ half.zones[2].shape, half.zones[2].x, half.zones[2].alpha }, { "cone", 0, 0.5 })
end)

Test.Case("lists with holes, fractional keys or too many entries are refused", function()
    Refused(function(raw)
        raw.scenes[1].steps[2].zones[4] = 42
    end, "guide.scenes[1].steps[2].zones must be a list without gaps or named keys")
    Refused(function(raw)
        raw.scenes[1].steps[4] = "x"
    end, "guide.scenes[1].steps must be a list without gaps or named keys")
    Refused(function(raw)
        raw.tokens[1.5] = raw.tokens[1]
    end, "guide.tokens must be a list without gaps or named keys")
    Refused(function(raw)
        for index = 2, 7 do
            raw.scenes[index] = { title = "T", steps = raw.scenes[1].steps }
        end
    end, "guide.scenes must hold 1 to 6 entries, got 7")
    Refused(function(raw)
        for index = 3, 10 do
            raw.scenes[1].steps[index] = raw.scenes[1].steps[1]
        end
    end, "guide.scenes[1].steps must hold 1 to 9 entries, got 10")
    Refused(function(raw)
        local zones = raw.scenes[1].steps[1].zones
        for index = 2, 13 do
            zones[index] = { id = "z" .. index, shape = "circle", x = 0, y = 0, radius = 1 }
        end
    end, "guide.scenes[1].steps[1].zones must hold 0 to 12 entries, got 13")
    Refused(function(raw)
        raw.scenes[1].steps[1].dos = { "a", "b", "c", "d" }
    end, "guide.scenes[1].steps[1].dos must hold 0 to 3 entries, got 4")
end)

Test.Case("every number has both of its bounds", function()
    local bounds = {
        {
            "guide.boss.displayID",
            function(raw, value)
                raw.boss.displayID = value
            end,
            0,
            10000001,
            "a whole number from 1 to 10000000",
        },
        {
            "guide.boss.yardsPerUnit",
            function(raw, value)
                raw.boss.yardsPerUnit = value
            end,
            0,
            101,
            "a number from 0.01 to 100",
        },
        {
            "guide.arena.x",
            function(raw, value)
                raw.arena.x = value
            end,
            -0.1,
            1.1,
            "a number from 0 to 1",
        },
        {
            "guide.arena.y",
            function(raw, value)
                raw.arena.y = value
            end,
            -0.1,
            1.1,
            "a number from 0 to 1",
        },
        {
            "guide.arena.mapWidth",
            function(raw, value)
                raw.arena.mapWidth = value
            end,
            0,
            100001,
            "a number from 1 to 100000",
        },
        {
            "guide.arena.radius",
            function(raw, value)
                raw.arena.radius = value
            end,
            0,
            1001,
            "a number from 1 to 1000",
        },
        {
            "guide.scenes[1].steps[2].abilities[1].animation",
            function(raw, value)
                raw.scenes[1].steps[2].abilities[1].animation = value
            end,
            -1,
            10001,
            "a whole number from 0 to 10000",
        },
        {
            "guide.scenes[1].steps[1].boss.idle",
            function(raw, value)
                raw.scenes[1].steps[1].boss.idle = value
            end,
            -1,
            10001,
            "a whole number from 0 to 10000",
        },
        {
            "guide.scenes[1].steps[1].zones[1].radius",
            function(raw, value)
                raw.scenes[1].steps[1].zones[1].radius = value
            end,
            0,
            1001,
            "a number from 0.1 to 1000",
        },
        {
            "guide.scenes[1].steps[1].zones[1].arc",
            function(raw, value)
                raw.scenes[1].steps[1].zones[1].arc = value
            end,
            0,
            360,
            "a number from 1 to 359",
        },
        {
            "guide.scenes[1].steps[1].boss.x",
            function(raw, value)
                raw.scenes[1].steps[1].boss.x = value
            end,
            -81,
            81,
            "a number from -80 to 80",
        },
    }
    for _, bound in ipairs(bounds) do
        for _, value in ipairs({ bound[3], bound[4] }) do
            Refused(function(raw)
                bound[2](raw, value)
            end, ("%s must be %s, got %s"):format(bound[1], bound[5], value))
        end
    end
    Refused(function(raw)
        raw.scenes[1].steps[1].boss.facing = -1
    end, "guide.scenes[1].steps[1].boss.facing must be a number from 0 up to, not including, 360, got -1")
    -- just under a full turn is a facing like any other
    local raw = Valid()
    raw.scenes[1].steps[1].boss.facing = 359.9995
    Test.Equal(Guide.Load(raw), raw)
end)

Test.Case("the arena is round: a corner of its square is outside", function()
    Refused(function(raw)
        raw.scenes[1].steps[2].tokens.tank = { x = 60, y = 60 }
    end, "guide.scenes[1].steps[2].tokens.tank lies more than 80 yd from the arena centre")
    Refused(function(raw)
        raw.scenes[1].steps[1].boss.x, raw.scenes[1].steps[1].boss.y = -70, 40
    end, "guide.scenes[1].steps[1].boss lies more than 80 yd from the arena centre")
    Refused(function(raw)
        raw.scenes[1].steps[2].zones[2].x, raw.scenes[1].steps[2].zones[2].y = 57, 57
    end, "guide.scenes[1].steps[2].zones[2] lies more than 80 yd from the arena centre")
end)

Test.Case("texts and ids have maximum lengths, and ids are checked to their end", function()
    Refused(function(raw)
        raw.name = ("n"):rep(41)
    end, "guide.name must be text of 1 to 40 bytes, got 41 bytes")
    Refused(function(raw)
        raw.tokens[1].label = ("l"):rep(25)
    end, "guide.tokens[1].label must be text of 1 to 24 bytes, got 25 bytes")
    Refused(function(raw)
        raw.scenes[1].title = ("t"):rep(13)
    end, "guide.scenes[1].title must be text of 1 to 12 bytes, got 13 bytes")
    Refused(function(raw)
        raw.scenes[1].steps[1].dos[1] = "Two\nlines."
    end, "guide.scenes[1].steps[1].dos[1] must hold no control characters and no '|'")
    Refused(function(raw)
        raw.prep[1].lines[1].text = "A |cffff0000red|r word."
    end, "guide.prep[1].lines[1].text must hold no control characters and no '|'")
    Refused(function(raw)
        raw.scenes[1].steps[1].title = ("c"):rep(33)
    end, "guide.scenes[1].steps[1].title must be text of 1 to 32 bytes, got 33 bytes")
    Refused(function(raw)
        raw.scenes[1].health = ("h"):rep(25)
    end, "guide.scenes[1].health must be text of 1 to 24 bytes, got 25 bytes")
    Refused(function(raw)
        raw.scenes[1].steps[1].labels[1].text = ("l"):rep(25)
    end, "guide.scenes[1].steps[1].labels[1].text must be text of 1 to 24 bytes, got 25 bytes")
    Refused(function(raw)
        raw.scenes[1].steps[1].dos[1] = ("d"):rep(81)
    end, "guide.scenes[1].steps[1].dos[1] must be text of 1 to 80 bytes, got 81 bytes")
    Refused(function(raw)
        raw.id = ("i"):rep(33)
    end, "guide.id must be an id of a-z, 0-9 and '-', at most 32 long, got " .. ("i"):rep(33))
    Refused(function(raw)
        raw.id = "boss!"
    end, "guide.id must be an id of a-z, 0-9 and '-', at most 32 long, got boss!")
end)

Test.Case("zone ids are unique within a step", function()
    Refused(function(raw)
        raw.scenes[1].steps[2].zones[2].id = "front"
    end, "guide.scenes[1].steps[2].zones[2].id 'front' is already used")
    -- the same zone id may change shape from one step to the next
    local raw = Valid()
    raw.scenes[1].steps[2].zones[1] = { id = "front", shape = "circle", x = 0, y = 0, radius = 5 }
    Test.Equal(Guide.Load(raw), raw)
end)

Test.Case("a defect in the checks is not mistaken for a refusal", function()
    local raw = Valid()
    setmetatable(raw.arena, {
        __index = function()
            error("broken check")
        end,
    })
    raw.arena.radius = nil
    Test.Raises(function()
        Guide.Load(raw)
    end, "broken check")
end)

Test.Case("the ends of a blend are exact and hold nothing invisible", function()
    local guide = Guide.Load(Valid())
    local first, second = Guide.Picture(guide, 1, 1), Guide.Picture(guide, 1, 2)
    Test.Equal(Guide.Blend(second, first, 1), first)
    Test.Equal(Guide.Blend(first, second, 1), second)
    Test.Equal(Guide.Blend(first, second, 0), first)
    -- beyond the ends it stays at the ends
    Test.Equal(Guide.Blend(first, second, -1), first)
    Test.Equal(Guide.Blend(first, second, 7), second)
    -- a fraction far from where she started is not lost on the way
    first.boss.x, second.boss.x = 80, 0.1
    Test.Equal(Guide.Blend(first, second, 1).boss.x, 0.1)
    first.boss.x, second.boss.x = 0, 0
    -- a facing ends on the value asked for, never on 360
    first.boss.facing, second.boss.facing = 1.4, 0
    Test.Equal(Guide.Blend(first, second, 1).boss.facing, 0)
end)

Test.Case("reversing a cross-fade of shapes continues from what is shown", function()
    local guide = Guide.Load(Valid())
    local cone = Guide.Picture(guide, 1, 1)
    local circle = Guide.Picture(guide, 1, 1)
    circle.zones[1] = { id = "front", shape = "circle", x = 50, y = 50, radius = 5, alpha = 1 }
    local midway = Guide.Blend(cone, circle, 0.5)
    local back = Guide.Blend(midway, cone, 0.5)
    Test.Equal(#back.zones, 2)
    Test.Equal({ back.zones[1].shape, back.zones[1].alpha }, { "cone", 0.75 })
    Test.Equal({ back.zones[2].shape, back.zones[2].alpha }, { "circle", 0.25 })
end)

Test.Case("tokens keep the guide's order whichever way they blend, and alphas move with them", function()
    local guide = Guide.Load(Valid())
    local first, second = Guide.Picture(guide, 1, 1), Guide.Picture(guide, 1, 2)
    second.tokens[1], second.tokens[2] = second.tokens[2], second.tokens[1]
    local half = Guide.Blend(first, second, 0.5)
    Test.Equal({ half.tokens[1].id, half.tokens[2].id }, { "tank", "melee" })
    first.tokens[1].alpha, first.zones[1].alpha = 0.5, 0.2
    half = Guide.Blend(first, Guide.Picture(guide, 1, 2), 0.5)
    Test.Near(half.tokens[1].alpha, 0.75)
    Test.Near(half.zones[1].alpha, 0.6)
    -- what enters comes in towards its own alpha
    local dim = Guide.Picture(guide, 1, 2)
    dim.tokens[2].alpha = 0.4
    Test.Near(Guide.Blend(first, dim, 0.5).tokens[2].alpha, 0.2)
end)

Test.Case("a scene's health may be left out", function()
    local raw = Valid()
    raw.scenes[1].health = nil
    Test.Equal(Guide.Load(raw), raw)
end)

Test.Case("labels and abilities are checked like the rest", function()
    Refused(function(raw)
        raw.scenes[1].steps[1].labels = nil
    end, "guide.scenes[1].steps[1].labels must be a list")
    Refused(function(raw)
        raw.scenes[1].steps[1].abilities = nil
    end, "guide.scenes[1].steps[1].abilities must be a list")
    Refused(function(raw)
        raw.scenes[1].steps[2].labels[2].tone = "loud"
    end, "guide.scenes[1].steps[2].labels[2].tone must be note or danger, got loud")
    Refused(function(raw)
        raw.scenes[1].steps[2].labels[2].id = "wall"
    end, "guide.scenes[1].steps[2].labels[2].id 'wall' is already used")
    Refused(function(raw)
        raw.scenes[1].steps[2].labels[1].y = 79
        raw.scenes[1].steps[2].labels[1].x = 79
    end, "guide.scenes[1].steps[2].labels[1] lies more than 80 yd from the arena centre")
    Refused(function(raw)
        local labels = raw.scenes[1].steps[1].labels
        for index = 2, 9 do
            labels[index] = { id = "l" .. index, text = "T", tone = "note", x = 0, y = 0 }
        end
    end, "guide.scenes[1].steps[1].labels must hold 0 to 8 entries, got 9")
    Refused(function(raw)
        raw.scenes[1].steps[2].abilities[2].zone = "puddle"
    end, "guide.scenes[1].steps[2].abilities[2].zone names no zone of the step, got puddle")
    Refused(function(raw)
        raw.scenes[1].steps[2].abilities[3].spell = 101
    end, "guide.scenes[1].steps[2].abilities[3].spell '101' is already used")
    Refused(function(raw)
        raw.scenes[1].steps[2].abilities[1].spell = 0
    end, "guide.scenes[1].steps[2].abilities[1].spell must be a whole number from 1 to 10000000, got 0")
    Refused(function(raw)
        raw.scenes[1].steps[2].abilities[1].cast = 2
    end, "guide.scenes[1].steps[2].abilities[1].cast is not a field of the format")
    Refused(function(raw)
        local abilities = raw.scenes[1].steps[2].abilities
        for index = 4, 7 do
            abilities[index] = { spell = 200 + index }
        end
    end, "guide.scenes[1].steps[2].abilities must hold 0 to 6 entries, got 7")
end)

Test.Case("picking an ability out leaves its zone alone on the floor and changes nothing else", function()
    local guide = Guide.Load(Valid())
    local plain = Guide.Picture(guide, 1, 2)
    Test.Equal(#plain.zones, 2)
    local front = Guide.Picture(guide, 1, 2, 1)
    Test.Equal(front.zones, { plain.zones[1] })
    local pool = Guide.Picture(guide, 1, 2, 2)
    Test.Equal(pool.zones, { plain.zones[2] })
    -- an ability without a zone of its own leaves the floor clear
    local none = Guide.Picture(guide, 1, 2, 3)
    Test.Equal(none.zones, {})
    front.zones, plain.zones = nil, nil
    Test.Equal(front, plain)
    Test.Raises(function()
        Guide.Picture(guide, 1, 2, 4)
    end, "no ability 4 in step 2 of scene 1")
    -- from one ability to the next one zone fades out as the other fades in
    local half = Guide.Blend(Guide.Picture(guide, 1, 2, 1), pool, 0.5)
    Test.Near(half.zones[1].alpha, 0.5)
    Test.Near(half.zones[2].alpha, 0.5)
end)

Test.Case("labels move, enter and leave as tokens do", function()
    local guide = Guide.Load(Valid())
    local first, second = Guide.Picture(guide, 1, 1), Guide.Picture(guide, 1, 2)
    local half = Guide.Blend(first, second, 0.5)
    Test.Equal({ half.labels[1].id, half.labels[1].x, half.labels[1].y, half.labels[1].alpha }, { "wall", 5, 50, 1 })
    Test.Equal({ half.labels[2].id, half.labels[2].tone, half.labels[2].alpha }, { "fire", "danger", 0.5 })
    local back = Guide.Blend(second, first, 0.5)
    Test.Equal({ back.labels[2].id, back.labels[2].x, back.labels[2].alpha }, { "fire", -30, 0.5 })
end)

Test.Case("the preparation list is checked: groups, lines, one icon a line", function()
    local raw = Valid()
    raw.prep = {}
    Test.Equal(Guide.Load(raw), raw)
    Refused(function(broken)
        broken.prep = nil
    end, "guide.prep must be a list")
    Refused(function(broken)
        broken.prep[1].lines = {}
    end, "guide.prep[1].lines must hold 1 to 6 entries, got 0")
    Refused(function(broken)
        broken.prep[1].lines[1].spell = 19900
    end, "guide.prep[1].lines[1] may name an item or a spell, not both")
    Refused(function(broken)
        broken.prep[1].lines[2].spell = 0
    end, "guide.prep[1].lines[2].spell must be a whole number from 1 to 10000000, got 0")
    Refused(function(broken)
        broken.prep[1].lines[3].text = ("t"):rep(65)
    end, "guide.prep[1].lines[3].text must be text of 1 to 64 bytes, got 65 bytes")
    Refused(function(broken)
        broken.prep[1].title = nil
    end, "guide.prep[1].title must be text of 1 to 32 bytes")
    Refused(function(broken)
        broken.prep[1].lines[1].icon = 5
    end, "guide.prep[1].lines[1].icon is not a field of the format")
    Refused(function(broken)
        for index = 2, 5 do
            broken.prep[index] = broken.prep[1]
        end
    end, "guide.prep must hold 0 to 4 entries, got 5")
    -- twelve lines of the longest text are the most the list may hold
    local lines = {}
    for index = 1, 6 do
        lines[index] = { text = ("t"):rep(64) }
    end
    raw.prep = { { title = "a", lines = lines }, { title = "b", lines = lines } }
    Test.Equal(Guide.Load(raw), raw)
    Refused(function(broken)
        broken.prep =
            { { title = "a", lines = lines }, { title = "b", lines = lines }, { title = "c", lines = { lines[1] } } }
    end, "guide.prep must hold 12 lines at most in all, got 13")
end)

Test.Case("a label that changes its words keeps the old ones until it moves", function()
    local guide = Guide.Load(Valid())
    local first, second = Guide.Picture(guide, 1, 1), Guide.Picture(guide, 1, 2)
    second.labels[1].text, second.labels[1].tone = "GATE", "danger"
    local start = Guide.Blend(first, second, 0)
    Test.Equal({ start.labels[1].text, start.labels[1].tone }, { "WALL", "note" })
    local moving = Guide.Blend(first, second, 0.5)
    Test.Equal({ moving.labels[1].text, moving.labels[1].tone }, { "GATE", "danger" })
end)

Test.Case("a box has a width and a depth, no radius, and grows from one size to another", function()
    local raw = Valid()
    raw.scenes[1].steps[1].zones[1] = { id = "front", shape = "box", x = 0, y = 10, width = 20, depth = 100 }
    raw.scenes[1].steps[2].zones[1] = { id = "front", shape = "box", x = 10, y = 10, width = 40, depth = 50 }
    local guide = Guide.Load(raw)
    local first, second = Guide.Picture(guide, 1, 1), Guide.Picture(guide, 1, 2)
    Test.Equal(first.zones[1], { id = "front", shape = "box", x = 0, y = 10, width = 20, depth = 100, alpha = 1 })
    local half = Guide.Blend(first, second, 0.5).zones[1]
    Test.Equal({ half.x, half.width, half.depth, half.alpha }, { 5, 30, 75, 1 })
    Refused(function(broken)
        broken.scenes[1].steps[1].zones[1] = { id = "front", shape = "box", x = 0, y = 0, width = 20, radius = 5 }
    end, "guide.scenes[1].steps[1].zones[1].radius is not a field of the format")
    Refused(function(broken)
        broken.scenes[1].steps[1].zones[1] = { id = "front", shape = "box", x = 0, y = 0, width = 20 }
    end, "guide.scenes[1].steps[1].zones[1].depth must be a number from 0.1 to 1000")
end)

Test.Case("the room before the fight is the first picture with the floor clear", function()
    local guide = Guide.Load(Valid())
    local first, room = Guide.Picture(guide, 1, 1), Guide.Room(guide)
    Test.Equal(#first.zones, 1)
    Test.Equal(room.zones, {})
    Test.Equal({ room.boss, room.tokens, room.labels }, { first.boss, first.tokens, first.labels })
end)
