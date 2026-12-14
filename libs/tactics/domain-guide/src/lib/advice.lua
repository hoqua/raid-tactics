-- The DO and DON'T lines of a step, and whom they are for. A line of a guide is plain text, for
-- everybody, or { text = ..., roles = { role, ... } } for the roles it names.
local _, ns = ...
local Guide = ns.lib("tactics-domain-guide")

-- The roles a viewer can be, in the order they are offered.
Guide.ROLES = { "tank", "healer", "melee", "ranged" }

-- Whether `value` is one of Guide.ROLES.
function Guide.IsRole(value)
    for _, role in ipairs(Guide.ROLES) do
        if value == role then return true end
    end
    return false
end

-- A step's lines as { { text, mine }, ... }, in order. `mine` is false for a line that names roles
-- and not `role`; for a viewer who has picked no role (nil) every line is theirs.
function Guide.Advice(lines, role)
    local advice = {}
    for index, line in ipairs(lines) do
        local mine = true
        if role and type(line) == "table" then
            mine = false
            for _, named in ipairs(line.roles) do
                mine = mine or named == role
            end
        end
        advice[index] = { text = type(line) == "table" and line.text or line, mine = mine }
    end
    return advice
end
