-- A line journal. The app keeps `Log.Lines()` in its SavedVariables, so the journal can be read
-- from the WTF folder after /reload; a window shows the same lines through `Log.OnChange`.
local _, ns = ...
local Log = ns.lib("shared-utils-log")

local lines = {}
local listeners = {}
local reported = {}

local function Changed()
    for _, listener in ipairs(listeners) do
        listener(lines)
    end
end

-- tostring that never touches a secret value (reading one taints the addon).
function Log.Str(value)
    if type(issecretvalue) == "function" then
        local ok, secret = pcall(issecretvalue, value)
        if ok and secret then return "<secret>" end
    end
    return tostring(value)
end

-- Appends a formatted line. Numbers stay numbers so that %.2f works; anything else becomes a string;
-- a format that still fails is written raw instead of raising.
function Log.Write(format, ...)
    local count = select("#", ...)
    local args = {}
    for i = 1, count do
        local value = (select(i, ...))
        local text = Log.Str(value)
        if type(value) == "number" and text ~= "<secret>" then
            args[i] = value
        else
            args[i] = text
        end
    end
    local ok, line = pcall(string.format, format, unpack(args, 1, count))
    if not ok then
        for i = 1, count do
            args[i] = tostring(args[i])
        end
        line = tostring(format) .. " | " .. table.concat(args, ", ")
    end
    lines[#lines + 1] = line
    Changed()
end

-- The live table of lines: the same table before and after `Clear`.
function Log.Lines()
    return lines
end

function Log.Clear()
    wipe(lines)
    wipe(reported)
    Changed()
end

-- Wraps an entry point (a click, a timer, an event or frame script). The client shows Lua errors only
-- to players who turned that on, so an error raised under an entry point would otherwise vanish:
-- here it is written to the journal as "! <label>: <error>", once per distinct error.
-- The wrapped function returns nothing.
function Log.Guard(label, entryPoint)
    return function(...)
        local ok, err = pcall(entryPoint, ...)
        if ok then return end
        local line = ("! %s: %s"):format(label, tostring(err))
        if not reported[line] then
            reported[line] = true
            Log.Write("%s", line)
        end
    end
end

-- listener(lines) runs after every change.
function Log.OnChange(listener)
    listeners[#listeners + 1] = listener
end
