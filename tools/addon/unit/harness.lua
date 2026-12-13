-- The unit-test harness. A test file gets the same two values as addon code (a name and the shared
-- table) and these globals:
--   Test.Case(name, body)         one test; an error or a failed expectation inside it fails it
--   Test.Equal(actual, expected)  deep equality of values and tables
--   Test.Near(actual, expected)   numbers equal within 1e-9
--   Test.Raises(body, fragment)   body must raise an error whose text contains fragment
unpack = table.unpack -- the game's Lua 5.1 name

local failures, cases = {}, 0

local function Show(value)
    if type(value) ~= "table" then return tostring(value) end
    local keys = {}
    for key in pairs(value) do
        keys[#keys + 1] = key
    end
    table.sort(keys, function(first, second)
        return tostring(first) < tostring(second)
    end)
    local parts = {}
    for _, key in ipairs(keys) do
        parts[#parts + 1] = tostring(key) .. "=" .. Show(value[key])
    end
    return "{" .. table.concat(parts, ", ") .. "}"
end

local function Same(first, second)
    if type(first) ~= "table" or type(second) ~= "table" then return first == second end
    for key, value in pairs(first) do
        if not Same(value, second[key]) then return false end
    end
    for key in pairs(second) do
        if first[key] == nil then return false end
    end
    return true
end

Test = {}

function Test.Case(name, body)
    cases = cases + 1
    local ok, failure = xpcall(body, debug.traceback)
    if not ok then failures[#failures + 1] = name .. ": " .. tostring(failure) end
end

function Test.Equal(actual, expected)
    if not Same(actual, expected) then error("expected " .. Show(expected) .. ", got " .. Show(actual), 2) end
end

function Test.Near(actual, expected)
    if type(actual) ~= "number" or math.abs(actual - expected) > 1e-9 then
        error("expected " .. tostring(expected) .. ", got " .. tostring(actual), 2)
    end
end

function Test.Raises(body, fragment)
    local ok, failure = pcall(body)
    if ok then error("expected an error containing '" .. fragment .. "', and nothing was raised", 2) end
    if not tostring(failure):find(fragment, 1, true) then
        error("expected an error containing '" .. fragment .. "', got " .. tostring(failure), 2)
    end
end

local ns = {}
local function Run(file)
    local chunk, problem = load(__read(file), "@" .. file)
    if not chunk then error(problem, 0) end
    chunk("Test", ns)
end

for file in __sources:gmatch("[^\n]+") do
    Run(file)
end
local ok, failure = xpcall(Run, debug.traceback, __test)
if not ok then failures[#failures + 1] = "the test file did not run: " .. tostring(failure) end
if cases == 0 then failures[#failures + 1] = "the test file defines no case" end

return cases .. " cases" .. (#failures > 0 and ("\n---\n" .. table.concat(failures, "\n---\n")) or "")
