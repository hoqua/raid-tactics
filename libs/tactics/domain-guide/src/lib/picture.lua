-- A picture is everything the board shows at one moment:
--   { boss = { x, y, facing },
--     tokens = { { id, role, label, order, x, y, alpha }, ... },   in drawing order
--     zones = { { id, shape, x, y, radius, facing, arc, width, depth, alpha }, ... },   radius: circles
--       and cones; facing and arc: cones; width and depth: boxes
--     labels = { { id, text, tone, x, y, alpha }, ... },
--     creatures = { { id, creature, x, y, facing, animation, alpha }, ... } }   creature: an id of
--       guide.creatures; animation: nil for Stand
-- A step of a guide is one picture, or one per ability when it is shown with an ability picked out;
-- the player shows the blend of two while it moves from one to another.
local _, ns = ...
local Guide = ns.lib("tactics-domain-guide")

-- The picture of one step of a loaded guide. With `abilityIndex`, the zone of that ability of the
-- step is the only one in the picture, so the floor shows one danger at a time; an ability without
-- a zone leaves the floor clear.
function Guide.Picture(guide, sceneIndex, stepIndex, abilityIndex)
    local scene = guide.scenes[sceneIndex]
    local step = scene and scene.steps[stepIndex]
    if not step then
        error(("no step %s in scene %s of guide %s"):format(tostring(stepIndex), tostring(sceneIndex), guide.id), 2)
    end
    local ability = step.abilities[abilityIndex]
    if abilityIndex and not ability then
        error(("no ability %s in step %s of scene %s"):format(tostring(abilityIndex), stepIndex, sceneIndex), 2)
    end
    local picture = {
        boss = { x = step.boss.x, y = step.boss.y, facing = step.boss.facing },
        tokens = {},
        zones = {},
        labels = {},
        creatures = {},
    }
    for _, creature in ipairs(step.creatures or {}) do
        table.insert(picture.creatures, {
            id = creature.id,
            creature = creature.creature,
            x = creature.x,
            y = creature.y,
            facing = creature.facing,
            animation = creature.animation,
            alpha = 1,
        })
    end
    for order, token in ipairs(guide.tokens) do
        local place = step.tokens[token.id]
        if place then
            table.insert(picture.tokens, {
                id = token.id,
                role = token.role,
                label = token.label,
                order = order,
                x = place.x,
                y = place.y,
                alpha = 1,
            })
        end
    end
    for _, zone in ipairs(step.zones) do
        if not ability or ability.zone == zone.id then
            table.insert(picture.zones, {
                id = zone.id,
                shape = zone.shape,
                x = zone.x,
                y = zone.y,
                radius = zone.radius,
                facing = zone.facing,
                arc = zone.arc,
                width = zone.width,
                depth = zone.depth,
                alpha = 1,
            })
        end
    end
    for _, label in ipairs(step.labels) do
        table.insert(picture.labels, {
            id = label.id,
            text = label.text,
            tone = label.tone,
            x = label.x,
            y = label.y,
            alpha = 1,
        })
    end
    return picture
end

-- The room before the fight: the first step's picture with the floor clear. Whoever stands in the
-- room in that step stands in it here.
function Guide.Room(guide)
    local picture = Guide.Picture(guide, 1, 1)
    picture.zones = {}
    return picture
end

local function Mix(from, to, share)
    return from + (to - from) * share
end

-- Where the boss is `seconds` into an ability's sweep from her place of the step: x and y. She
-- flies from `from` to `sweep` in sweep.seconds and starts again from `from`.
function Guide.Sweep(from, sweep, seconds)
    local share = (seconds % sweep.seconds) / sweep.seconds
    return Mix(from.x, sweep.x, share), Mix(from.y, sweep.y, share)
end

-- Turns the short way round: 350 to 10 passes through 0. The ends are exact.
local function MixFacing(from, to, share)
    if share <= 0 then return from end
    if share >= 1 then return to end
    local turn = (to - from + 180) % 360 - 180
    return (from + turn * share) % 360
end

local function Copy(entry, alpha)
    local copy = {}
    for key, value in pairs(entry) do
        copy[key] = value
    end
    copy.alpha = alpha
    return copy
end

-- Anything with a place: it keeps what the new one says and moves from the old place.
local function MoveMark(old, new, share)
    local mark = Copy(new, Mix(old.alpha, new.alpha, share))
    mark.x, mark.y = Mix(old.x, new.x, share), Mix(old.y, new.y, share)
    return mark
end

local function MoveZone(old, new, share)
    local zone = MoveMark(old, new, share)
    if new.shape == "box" then
        zone.width = Mix(old.width, new.width, share)
        zone.depth = Mix(old.depth, new.depth, share)
        return zone
    end
    zone.radius = Mix(old.radius, new.radius, share)
    if new.shape == "cone" then
        zone.facing = MixFacing(old.facing, new.facing, share)
        zone.arc = Mix(old.arc, new.arc, share)
    end
    return zone
end

local function MoveCreature(old, new, share)
    local creature = MoveMark(old, new, share)
    creature.facing = MixFacing(old.facing, new.facing, share)
    return creature
end

-- Two models are different things even under one id: one fades out as the other fades in.
local function CreatureKey(creature)
    return creature.creature .. ":" .. creature.id
end

local function MarkKey(mark)
    return mark.id
end

-- Two shapes are different things even under one id: one fades out as the other fades in.
local function ZoneKey(zone)
    return zone.shape .. ":" .. zone.id
end

local function ByOrder(first, second)
    return first.order < second.order
end

-- Pairs the entries of two lists by key. What is in both moves; what is only in `to` appears in
-- place; what is only in `from` fades in place. Nothing invisible is kept.
local function BlendList(from, to, share, key, move)
    local result, before = {}, {}
    for _, entry in ipairs(from) do
        before[key(entry)] = entry
    end
    local function Add(entry)
        if entry.alpha > 0 then table.insert(result, entry) end
    end
    for _, entry in ipairs(to) do
        local old = before[key(entry)]
        if old then
            before[key(entry)] = nil
            Add(move(old, entry, share))
        else
            Add(Copy(entry, entry.alpha * share))
        end
    end
    for _, entry in ipairs(from) do
        if before[key(entry)] then Add(Copy(entry, entry.alpha * (1 - share))) end
    end
    return result
end

-- The picture `progress` of the way from one picture to another: 0 gives `from` itself, 1 gives `to`.
-- Movement eases in and out. A blended picture can itself be the `from` of the next blend, which is
-- how a step change in the middle of a move continues from what is on screen.
function Guide.Blend(from, to, progress)
    local clamped = math.max(0, math.min(1, progress))
    -- a mark that changes its words takes the new ones as soon as it moves, not before
    if clamped == 0 then return from end
    if clamped == 1 then return to end
    local share = clamped * clamped * (3 - 2 * clamped)
    local picture = {
        boss = {
            x = Mix(from.boss.x, to.boss.x, share),
            y = Mix(from.boss.y, to.boss.y, share),
            facing = MixFacing(from.boss.facing, to.boss.facing, share),
        },
        tokens = BlendList(from.tokens, to.tokens, share, MarkKey, MoveMark),
        zones = BlendList(from.zones, to.zones, share, ZoneKey, MoveZone),
        labels = BlendList(from.labels, to.labels, share, MarkKey, MoveMark),
        creatures = BlendList(from.creatures, to.creatures, share, CreatureKey, MoveCreature),
    }
    table.sort(picture.tokens, ByOrder)
    return picture
end
