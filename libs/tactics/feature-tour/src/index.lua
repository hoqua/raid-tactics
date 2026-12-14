-- The tour: walks the player through every picture it can show and takes a screenshot of each.
-- After it and one /reload, which saves the journal (the client refuses a reload asked for by a
-- timer), the Screenshots folder and the saved journal hold all that is needed to judge the guides.
-- The window is the tour's while it runs: a click in it puts the next screenshot out of step with
-- its line in the journal.
local _, ns = ...
local Tour = ns.lib("tactics-feature-tour")

local Log = ns.use("shared-utils-log")
local Player = ns.use("tactics-feature-player")

-- the screenshot is taken at the end of the frame and the client says how it went; the pause also
-- keeps file names a second apart
local SHOT_SECONDS = 1.1
-- a stop is shown twice: first so that its models load, then again to be shot this long after it
-- arrives, early in its ability's cast (the shortest seen ends about a second after it starts)
local CAST_SECONDS = 0.3

local running = false
-- the screenshots the client saved in this run, and the stop whose screenshot is awaited
local saved, shooting = 0, nil
local watcher
local Visit

local function Finish(count)
    running = false
    Log.Write("== тур закончен: картинок %s, снимков сохранено %s ==", count, saved)
    print("DontWipe: тур закончен. Набери /reload, чтобы журнал сохранился.")
end

local function Shoot(stops, index)
    Log.Write("снимок %s: %s", index, stops[index].name)
    shooting = stops[index].name
    running = false
    Screenshot()
    running = true
    C_Timer.After(
        SHOT_SECONDS,
        Log.Guard("тур", function()
            Visit(stops, index + 1)
        end)
    )
end

-- Shows a stop again and shoots it once it has arrived, while its ability is cast.
local function Replay(stops, index)
    running = false
    Player.Show(stops[index])
    running = true
    C_Timer.After(
        Player.ARRIVE_SECONDS + CAST_SECONDS,
        Log.Guard("тур", function()
            Shoot(stops, index)
        end)
    )
end

Visit = function(stops, index)
    if not stops[index] then return Finish(index - 1) end
    -- a stop that raises ends the chain here, and the tour may then be run again: `running` is
    -- true only while a timer of the tour is pending
    running = false
    Player.Show(stops[index])
    running = true
    C_Timer.After(
        Player.SETTLE_SECONDS,
        Log.Guard("тур", function()
            Replay(stops, index)
        end)
    )
end

-- Counts what the client says it saved, and names in the journal a stop whose screenshot it did not.
local function Watch()
    watcher = CreateFrame("Frame")
    watcher:RegisterEvent("SCREENSHOT_SUCCEEDED")
    watcher:RegisterEvent("SCREENSHOT_FAILED")
    watcher:SetScript(
        "OnEvent",
        Log.Guard("снимок экрана", function(_, event)
            if not shooting then return end
            if event == "SCREENSHOT_SUCCEEDED" then
                saved = saved + 1
            else
                Log.Write("! снимок не сохранился: %s", shooting)
            end
            shooting = nil
        end)
    )
end

-- Starts the tour; does nothing while one is going. It ends by asking for a /reload in the chat.
function Tour.Run()
    if running then return end
    if not watcher then Watch() end
    running, saved, shooting = true, 0, nil
    local stops = Player.Stops()
    Log.Write("== тур: картинок %s, на каждой снимок экрана ==", #stops)
    Visit(stops, 1)
end
