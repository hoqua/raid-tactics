-- Checks a raw guide table against the format. Everything a guide may contain is listed here;
-- anything else is refused, so that a guide written for a later format fails loudly on older code.
--
-- A guide is one boss. Distances are yards from the arena centre, x to the east (screen right),
-- y to the north (screen up). Angles are degrees clockwise from north, 0 <= angle < 360.
-- Ids are lower-case letters, digits and "-". Text lengths are in bytes.
local _, ns = ...
local Guide = ns.lib("tactics-domain-guide")

local SHAPES = { circle = true, cone = true, box = true }
local TONES = { note = true, danger = true }

-- 80 and 80.0 print alike in the game's Lua 5.1 and in the tests' 5.4
local function Show(value)
    if type(value) == "number" and value == value and value % 1 == 0 and math.abs(value) < 1e15 then
        return ("%d"):format(value)
    end
    return tostring(value)
end

-- A broken rule leaves through error() with this table and is turned into a message by Guide.Load.
local function Refuse(path, rule, value)
    local got = value == nil and "" or (", got " .. Show(value))
    error({ refusal = path .. " " .. rule .. got }, 0)
end

local function Number(path, value, least, most)
    -- value ~= value is true only for NaN
    if type(value) ~= "number" or value ~= value or value < least or value > most then
        Refuse(path, ("must be a number from %s to %s"):format(Show(least), Show(most)), value)
    end
end

local function Whole(path, value, least, most)
    if type(value) ~= "number" or value ~= value or value < least or value > most or value % 1 ~= 0 then
        Refuse(path, ("must be a whole number from %s to %s"):format(Show(least), Show(most)), value)
    end
end

local function Facing(path, value)
    if type(value) ~= "number" or value ~= value or value < 0 or value >= 360 then
        Refuse(path, "must be a number from 0 up to, not including, 360", value)
    end
end

local function Text(path, value, most)
    if type(value) ~= "string" or #value < 1 or #value > most then
        local got = type(value) == "string" and (#value .. " bytes") or value
        Refuse(path, "must be text of 1 to " .. most .. " bytes", got)
    end
    -- a line break would break the window's line budget, and "|" starts an escape code of the client
    if value:find("[%c|]") then Refuse(path, "must hold no control characters and no '|'") end
end

local function Id(path, value)
    if type(value) ~= "string" or #value > 32 or not value:find("^[a-z0-9%-]+$") then
        Refuse(path, "must be an id of a-z, 0-9 and '-', at most 32 long", value)
    end
end

-- A table with exactly the keys of `fields`; each value is checked by its function.
local function Record(path, value, fields)
    if type(value) ~= "table" then Refuse(path, "must be a table", value) end
    for key in pairs(value) do
        if not fields[key] then Refuse(path .. "." .. tostring(key), "is not a field of the format") end
    end
    for key, check in pairs(fields) do
        check(path .. "." .. key, value[key])
    end
end

-- A list without gaps or named keys, of `least` to `most` items.
local function List(path, value, least, most, checkItem)
    if type(value) ~= "table" then Refuse(path, "must be a list", value) end
    -- `#` is not defined for a table with holes, so the keys are counted and each index asked for
    local count = 0
    for _ in pairs(value) do
        count = count + 1
    end
    for index = 1, count do
        if value[index] == nil then Refuse(path, "must be a list without gaps or named keys") end
    end
    if count < least or count > most then Refuse(path, ("must hold %s to %s entries"):format(least, most), count) end
    for index = 1, count do
        checkItem(path .. "[" .. index .. "]", value[index])
    end
end

-- One of Guide.ROLES (another file's: read when a guide is checked, not here at load).
local function Role(path, value)
    if not Guide.IsRole(value) then Refuse(path, "must be one of " .. table.concat(Guide.ROLES, ", "), value) end
end

local function Unique(path, seen, id)
    if seen[id] then Refuse(path, "'" .. Show(id) .. "' is already used") end
    seen[id] = true
end

-- Lines of advice: each is text, for everybody, or { text = ..., roles = { ... } } for one to three
-- roles (a line for all four is plain text).
local function Advice(most, length)
    return function(path, value)
        List(path, value, 0, most, function(itemPath, item)
            if type(item) ~= "table" then return Text(itemPath, item, length) end
            Record(itemPath, item, {
                text = function(textPath, text)
                    Text(textPath, text, length)
                end,
                roles = function(rolesPath, roles)
                    local named = {}
                    List(rolesPath, roles, 1, 3, function(rolePath, role)
                        Role(rolePath, role)
                        Unique(rolePath, named, role)
                    end)
                end,
            })
        end)
    end
end

local function Limited(check, ...)
    local limits = { ... }
    return function(path, value)
        check(path, value, unpack(limits))
    end
end

-- A field that may be left out; when present it is checked by `check`.
local function Optional(check)
    return function(path, value)
        if value ~= nil then check(path, value) end
    end
end

local function Nothing() end -- a field checked separately, after the record's own fields

local function CheckGuide(raw)
    Record("guide", raw, {
        id = Id,
        name = Limited(Text, 40),
        -- where and for whom, shown beside the name
        place = Optional(Limited(Text, 40)),
        -- art of the addon (a file of an art/ folder, without its extension) for the guide's tile:
        -- shown six times as wide as it is tall, with the boss's name painted on it
        banner = Optional(Id),
        boss = function(path, value)
            Record(path, value, {
                displayID = Limited(Whole, 1, 10000000),
                yardsPerUnit = Limited(Number, 0.01, 100),
            })
        end,
        arena = function(path, value)
            Record(path, value, {
                art = Limited(Text, 40),
                x = Limited(Number, 0, 1),
                y = Limited(Number, 0, 1),
                mapWidth = Limited(Number, 1, 100000),
                radius = Limited(Number, 1, 1000),
            })
        end,
        prep = Nothing,
        tokens = Nothing,
        creatures = Nothing,
        scenes = Nothing,
    })

    -- what to have before the pull, in groups; a line may show the icon of one item or one spell
    local ClientID = Optional(Limited(Whole, 1, 10000000))
    -- the list stands in a column beside the arena: its lines are short and there are few of them
    local prepLines = 0
    List("guide.prep", raw.prep, 0, 4, function(path, group)
        Record(path, group, { title = Limited(Text, 32), lines = Nothing })
        List(path .. ".lines", group.lines, 1, 6, function(linePath, line)
            Record(linePath, line, { text = Limited(Text, 64), item = ClientID, spell = ClientID })
            if line.item and line.spell then Refuse(linePath, "may name an item or a spell, not both") end
        end)
        prepLines = prepLines + #group.lines
    end)
    if prepLines > 11 then Refuse("guide.prep", "must hold 11 lines at most in all", prepLines) end

    -- no place may lie further from the arena centre than its radius
    local reach = raw.arena.radius
    local Coordinate = Limited(Number, -reach, reach)
    local function Place(path, value, fields)
        fields.x, fields.y = Coordinate, Coordinate
        Record(path, value, fields)
        if value.x * value.x + value.y * value.y > reach * reach then
            Refuse(path, ("lies more than %s yd from the arena centre"):format(Show(reach)))
        end
    end

    local tokenIDs = {}
    List("guide.tokens", raw.tokens, 1, 20, function(path, token)
        Record(path, token, {
            id = Id,
            role = Role,
            label = Limited(Text, 24),
        })
        Unique(path .. ".id", tokenIDs, token.id)
    end)

    -- What may stand in the room besides the boss, as 3D models: whelps, guards, eggs. May be left
    -- out. A creature has a display ID; what is no creature is named by the file ID of its model.
    -- The scale is that of the model beside the boss's; 1 when left out.
    local creatureIDs = {}
    if raw.creatures ~= nil then
        List("guide.creatures", raw.creatures, 0, 6, function(path, creature)
            Record(path, creature, {
                id = Id,
                displayID = Optional(Limited(Whole, 1, 10000000)),
                fileID = Optional(Limited(Whole, 1, 100000000)),
                scale = Optional(Limited(Number, 0.05, 20)),
            })
            if (creature.displayID == nil) == (creature.fileID == nil) then
                Refuse(path, "must have a displayID or a fileID, one of the two")
            end
            Unique(path .. ".id", creatureIDs, creature.id)
        end)
    end

    List("guide.scenes", raw.scenes, 1, 6, function(scenePath, scene)
        Record(scenePath, scene, {
            title = Limited(Text, 12),
            -- the boss's health while the scene runs, in percent, from the higher to the lower; left
            -- out for a scene that does not go by her health
            health = Optional(function(path, health)
                Record(path, health, { from = Limited(Whole, 1, 100), to = Limited(Whole, 0, 99) })
                if health.from <= health.to then Refuse(path, "must fall from the higher to the lower") end
            end),
            steps = Nothing,
        })
        List(scenePath .. ".steps", scene.steps, 1, 9, function(stepPath, step)
            Record(stepPath, step, {
                title = Limited(Text, 32),
                dos = Advice(3, 80),
                donts = Advice(3, 80),
                boss = function(path, value)
                    Place(path, value, {
                        facing = Facing,
                        -- the animation she is in while nothing else plays; Stand when left out
                        idle = Optional(Limited(Whole, 0, 10000)),
                    })
                end,
                tokens = function(path, value)
                    if type(value) ~= "table" then Refuse(path, "must be a table", value) end
                    for id, place in pairs(value) do
                        if not tokenIDs[id] then
                            Refuse(path .. "." .. tostring(id), "names no token of guide.tokens")
                        end
                        Place(path .. "." .. id, place, {})
                    end
                end,
                creatures = Nothing,
                zones = Nothing,
                labels = Nothing,
                abilities = Nothing,
            })

            -- the guide's creatures that stand in the room during the step; may be left out
            if step.creatures ~= nil then
                local standing = {}
                List(stepPath .. ".creatures", step.creatures, 0, 24, function(path, creature)
                    Place(path, creature, {
                        id = Id,
                        creature = function(fieldPath, field)
                            if not creatureIDs[field] then
                                Refuse(fieldPath, "names no creature of guide.creatures", field)
                            end
                        end,
                        facing = Facing,
                        -- the animation it is in; Stand when left out
                        animation = Optional(Limited(Whole, 0, 10000)),
                    })
                    Unique(path .. ".id", standing, creature.id)
                end)
            end

            local zoneIDs = {}
            List(stepPath .. ".zones", step.zones, 0, 12, function(path, zone)
                -- a circle and a cone have a radius, a cone also where it points and how wide it opens;
                -- a box, placed by its middle, has its width from west to east and its depth from
                -- south to north
                local shape = type(zone) == "table" and zone.shape
                local cone, box = shape == "cone", shape == "box"
                local Side = Limited(Number, 0.1, 1000)
                Place(path, zone, {
                    id = Id,
                    shape = function(fieldPath, field)
                        if not SHAPES[field] then Refuse(fieldPath, "must be circle, cone or box", field) end
                    end,
                    radius = not box and Limited(Number, 0.1, 1000) or nil,
                    facing = cone and Facing or nil,
                    arc = cone and Limited(Number, 1, 359) or nil,
                    width = box and Side or nil,
                    depth = box and Side or nil,
                })
                Unique(path .. ".id", zoneIDs, zone.id)
            end)

            -- words written on the floor
            local labelIDs = {}
            List(stepPath .. ".labels", step.labels, 0, 8, function(path, label)
                Place(path, label, {
                    id = Id,
                    text = Limited(Text, 24),
                    tone = function(fieldPath, field)
                        if not TONES[field] then Refuse(fieldPath, "must be note or danger", field) end
                    end,
                })
                Unique(path .. ".id", labelIDs, label.id)
            end)

            -- what the boss does during the step, shown one at a time
            local spells = {}
            List(stepPath .. ".abilities", step.abilities, 0, 6, function(path, ability)
                Record(path, ability, {
                    spell = Limited(Whole, 1, 10000000),
                    -- what it does to the raid, in the guide's own words: the client's description
                    -- carries numbers worked out for the viewer's character
                    note = Limited(Text, 110),
                    -- the zone of this step that the ability fills; may be left out
                    zone = Optional(function(fieldPath, field)
                        if not zoneIDs[field] then Refuse(fieldPath, "names no zone of the step", field) end
                    end),
                    -- played once when the ability is shown; may be left out
                    animation = Optional(Limited(Whole, 0, 10000)),
                    -- the client's spell visual kit shown on the boss with the animation: what
                    -- the cast looks like in the fight; may be left out
                    effect = Optional(Limited(Whole, 1, 10000000)),
                    -- how long the cast takes, in seconds, 0 for an instant; left out when it
                    -- is not known. The client's own figure is not used: it is worked out for
                    -- the viewer's character, haste and all
                    cast = Optional(Limited(Number, 0, 60)),
                    -- where the boss flies to from her place of the step, and in how many seconds,
                    -- again and again for as long as the ability is shown; may be left out
                    sweep = function(fieldPath, field)
                        if field ~= nil then Place(fieldPath, field, { seconds = Limited(Number, 0.5, 60) }) end
                    end,
                })
                -- the effect is taken away when the animation ends, and the animation she idles in
                -- is not played again: with that one, or none, the effect would stay on
                if ability.effect and (ability.animation or Guide.STAND) == (step.boss.idle or Guide.STAND) then
                    Refuse(path .. ".effect", "must come with an animation other than the one she idles in")
                end
                Unique(path .. ".spell", spells, ability.spell)
            end)
        end)
    end)

    -- the health bar is drawn from one phase into the next: either every scene goes by her health
    -- and each starts where the one before ended, or none does
    local scenes = raw.scenes
    for index = 2, #scenes do
        local before, health = scenes[index - 1].health, scenes[index].health
        local path = "guide.scenes[" .. index .. "].health"
        if (before == nil) ~= (health == nil) then
            Refuse(path, "must be given for every scene or for none")
        elseif health and health.from ~= before.to then
            Refuse(path .. ".from", "must be where the scene before ended, " .. before.to, health.from)
        end
    end
end

-- Returns the guide (the same table, unchanged) if it follows the format, or nil and the first rule
-- it breaks as "path rule, got value", e.g. "guide.tokens[3].role must be one of tank, healer, melee, ranged, got dps".
function Guide.Load(raw)
    local ok, failure = pcall(CheckGuide, raw)
    if ok then return raw end
    -- only a broken rule is an answer; anything else is a defect in the checks and must surface
    if type(failure) ~= "table" or not failure.refusal then error(failure, 0) end
    return nil, failure.refusal
end
