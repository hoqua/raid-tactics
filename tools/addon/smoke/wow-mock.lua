-- A stand-in for the WoW client, enough to run an addon's code paths outside the game.
-- Widgets expose the methods listed in the client dump and remember only what scenarios need.
-- An API the mock does not know is nil, exactly as a misspelt one is in the client, so the call fails loudly.
Mock = { frames = {}, timers = {}, now = 0, errors = {}, printed = {}, notes = {}, screenshots = 0 }

-- Lua 5.1 names the client has and the test VM (Lua 5.4) does not.
unpack = table.unpack
wipe = function(t)
    for key in pairs(t) do
        t[key] = nil
    end
    return t
end
tinsert = table.insert
date = os.date

function print(...)
    local parts = {}
    for i = 1, select("#", ...) do
        parts[i] = tostring((select(i, ...)))
    end
    Mock.printed[#Mock.printed + 1] = table.concat(parts, " ")
end

local function Protected(what, fn, ...)
    local ok, err = xpcall(fn, debug.traceback, ...)
    if not ok then Mock.errors[#Mock.errors + 1] = what .. ": " .. tostring(err) end
end

------------------------------------------------------------
-- Widgets
------------------------------------------------------------
local NewWidget

local Methods = {}

function Methods:SetScript(name, handler)
    self.scripts[name] = handler
end
function Methods:HookScript(name, handler)
    local previous = self.scripts[name]
    self.scripts[name] = previous and function(...)
        previous(...)
        handler(...)
    end or handler
end
function Methods:RegisterEvent(event)
    self.events[event] = true
end
function Methods:UnregisterEvent(event)
    self.events[event] = nil
end
function Methods:Show()
    self.shown = true
end
function Methods:Hide()
    self.shown = false
end
function Methods:SetShown(shown)
    self.shown = shown and true or false
end
function Methods:IsShown()
    return self.shown
end
function Methods:SetSize(width, height)
    self.width, self.height = width, height
end
function Methods:SetWidth(width)
    self.width = width
end
function Methods:GetSize()
    return self.width, self.height
end
function Methods:GetWidth()
    return self.width
end
function Methods:GetHeight()
    return self.height
end
function Methods:SetAllPoints(other)
    if type(other) == "table" and other.width then
        self.width, self.height = other.width, other.height
    end
end
function Methods:GetLeft()
    return 100
end
function Methods:GetBottom()
    return 100
end
function Methods:GetEffectiveScale()
    return 0.64
end
function Methods:GetFrameLevel()
    return 1
end
function Methods:GetVerticalScrollRange()
    return 0
end
function Methods:SetText(text)
    self.text = text
end
function Methods:GetNumber()
    return tonumber(self.text) or 0
end
function Methods:CreateTexture()
    return NewWidget("Texture")
end
function Methods:CreateFontString()
    return NewWidget("FontString")
end

-- Texture
function Methods:SetTexture(file)
    self.texture = file
    return true
end
function Methods:GetTextureFileID()
    return self.texture and 448070 or nil
end

-- PlayerModel
function Methods:SetDisplayInfo(displayID)
    self.displayID = displayID
end
function Methods:GetDisplayInfo()
    return self.displayID
end
function Methods:GetModelFileID()
    return self.displayID and 123465 or nil
end
function Methods:HasAnimation(id)
    return Mock.animations[id] == true
end

-- ModelScene and its actors
function Methods:CreateActor()
    -- WidgetAPI lists the child returned by CreateActor as ModelSceneActor.
    return NewWidget("ModelSceneActor")
end
function Methods:SetModelByCreatureDisplayID(displayID)
    self.displayID = displayID
    return true
end
function Methods:IsLoaded()
    return self.displayID ~= nil
end
-- six numbers, as the real client answered (docs/FINDINGS.md)
function Methods:GetActiveBoundingBox()
    return -8, -20, 0, 8, 20, 14
end
function Methods:SetPosition(x, y, z)
    self.position = { x, y, z }
end
function Methods:GetPosition()
    local position = self.position or { 0, 0, 0 }
    return position[1], position[2], position[3]
end
function Methods:GetCameraPosition()
    return 0, 0, 0
end
function Methods:Project3DPointTo2D(x, y)
    return 99 + x, 99 + y, 1
end

local function NoOp() end
local widgetMetas = {}
for kind, names in pairs(__widgetMethodsByType) do
    local methods = {}
    for _, name in ipairs(names) do
        methods[name] = Methods[name] or NoOp
    end
    widgetMetas[kind] = { __index = methods }
end

NewWidget = function(kind)
    local widget = { kind = kind, scripts = {}, events = {}, shown = true, width = 100, height = 100 }
    setmetatable(widget, widgetMetas[kind])
    Mock.frames[#Mock.frames + 1] = widget
    return widget
end

function CreateFrame(kind, name, parent, template)
    if not widgetMetas[kind] then error("CreateFrame: unknown widget type: " .. tostring(kind)) end
    local frame = NewWidget(kind)
    if template and template:find("BasicFrameTemplate", 1, true) then frame.TitleText = NewWidget("FontString") end
    if name then _G[name] = frame end
    return frame
end

function CreateFont(name)
    local font = NewWidget("Font")
    _G[name] = font
    return font
end

UIParent = NewWidget("Frame")
UISpecialFrames = {}
SlashCmdList = {}
Enum = { ModelLightType = { Directional = 0 } }
WOW_PROJECT_ID, WOW_PROJECT_CAMELOT = 18, 18

------------------------------------------------------------
-- Client functions
------------------------------------------------------------
function GetBuildInfo()
    return "1.60.1", "71346", "Dec 1 2026", 16001
end
function GetLocale()
    return "enUS"
end
function IsInInstance()
    return false, "none"
end
function GetInstanceInfo()
    return "Kalimdor", "none", 0, "", 0, 0, false, 1
end
function GetScreenWidth()
    return 2073.6
end
function GetScreenHeight()
    return 1200
end
function GetCursorPosition()
    return 0, 0
end
function IsShiftKeyDown()
    return false
end
function GetFramerate()
    return 60
end
function issecretvalue()
    return false
end
function Screenshot()
    Mock.screenshots = Mock.screenshots + 1
    C_Timer.After(0, function()
        Mock.Fire("SCREENSHOT_SUCCEEDED")
    end)
end

C_Map = {
    -- nil inside instances on WoW Forever, a number outdoors
    GetBestMapForUnit = function()
        return 1423
    end,
}

C_Timer = {}
function C_Timer.After(seconds, callback)
    Mock.timers[#Mock.timers + 1] = { at = Mock.now + seconds, callback = callback }
end
function C_Timer.NewTicker(seconds, callback)
    local ticker = { cancelled = false }
    function ticker:Cancel()
        self.cancelled = true
    end
    local function Again()
        if ticker.cancelled then return end
        callback(ticker)
        if not ticker.cancelled then C_Timer.After(seconds, Again) end
    end
    C_Timer.After(seconds, Again)
    return ticker
end

------------------------------------------------------------
-- What scenarios drive
------------------------------------------------------------
-- Animations a loaded model reports.
Mock.animations = { [0] = true, [4] = true, [100] = true, [180] = true, [182] = true, [229] = true }

-- Loads the addon's files in .toc order, each with the addon name and the shared table, as the client does.
function Mock.Load(addon, files, read)
    local ns = {}
    for _, file in ipairs(files) do
        local chunk, err = load(read(file), "@" .. file)
        if not chunk then
            Mock.errors[#Mock.errors + 1] = err
        else
            Protected("loading " .. file, chunk, addon, ns)
        end
    end
    Mock.Fire("ADDON_LOADED", addon)
end

function Mock.Fire(event, ...)
    for _, frame in ipairs(Mock.frames) do
        local handler = frame.events[event] and frame.scripts.OnEvent
        if handler then Protected("event " .. event, handler, frame, event, ...) end
    end
end

-- Runs a slash command the addon registered, e.g. Mock.Slash("/tprobe").
function Mock.Slash(command)
    for key, value in pairs(_G) do
        if type(key) == "string" and value == command then
            local name = key:match("^SLASH_(.-)%d+$")
            if name and SlashCmdList[name] then
                Protected("slash " .. command, SlashCmdList[name], "")
                return
            end
        end
    end
    Mock.errors[#Mock.errors + 1] = "no slash command " .. command
end

-- Lets `seconds` of game time pass in 50 ms frames: due timers fire, every frame with OnUpdate gets it.
function Mock.Advance(seconds)
    local finish = Mock.now + seconds
    while Mock.now < finish do
        Mock.now = Mock.now + 0.05
        local due = {}
        for index = #Mock.timers, 1, -1 do
            if Mock.timers[index].at <= Mock.now then table.insert(due, 1, table.remove(Mock.timers, index)) end
        end
        for _, timer in ipairs(due) do
            Protected("timer", timer.callback)
        end
        for index = 1, #Mock.frames do
            local frame = Mock.frames[index]
            if frame.scripts.OnUpdate then Protected("OnUpdate", frame.scripts.OnUpdate, frame, 0.05) end
        end
    end
end

-- Clicks the button with this text; fails if there is none.
function Mock.Click(text)
    for _, frame in ipairs(Mock.frames) do
        if frame.kind == "Button" and frame.text == text and frame.scripts.OnClick then
            Protected("click " .. text, frame.scripts.OnClick, frame, "LeftButton")
            return
        end
    end
    Mock.errors[#Mock.errors + 1] = 'no button "' .. text .. '"'
end

-- Clicks every button, scrolls every frame that listens to the wheel, and types into every edit box.
function Mock.PokeEverything()
    for index = 1, #Mock.frames do
        local frame = Mock.frames[index]
        if frame.kind == "Button" and frame.scripts.OnClick then
            Protected("click " .. tostring(frame.text), frame.scripts.OnClick, frame, "LeftButton")
        end
        if frame.scripts.OnMouseWheel then
            Protected("wheel", frame.scripts.OnMouseWheel, frame, 1)
            Protected("wheel", frame.scripts.OnMouseWheel, frame, -1)
        end
    end
    Mock.Type("182")
end

-- Types the text into every edit box that handles Enter, and presses Enter.
function Mock.Type(text)
    for index = 1, #Mock.frames do
        local frame = Mock.frames[index]
        if frame.scripts.OnEnterPressed then
            frame.text = text
            Protected("enter " .. text, frame.scripts.OnEnterPressed, frame)
        end
    end
end

-- Widgets of one type, e.g. Mock.Widgets("ModelScene"), for a scenario that makes a client call fail.
function Mock.Widgets(kind)
    local found = {}
    for _, frame in ipairs(Mock.frames) do
        if frame.kind == kind then found[#found + 1] = frame end
    end
    return found
end

-- Text for `--verbose` runs, e.g. the addon's own journal.
function Mock.Note(text)
    Mock.notes[#Mock.notes + 1] = text
end

function Mock.Expect(condition, message)
    if not condition then Mock.errors[#Mock.errors + 1] = "expectation failed: " .. message end
end
