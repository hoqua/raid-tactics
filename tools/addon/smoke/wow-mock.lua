-- A stand-in for the WoW client, enough to run an addon's code paths outside the game.
-- Widgets expose the methods listed in the client dump and remember only what scenarios need.
-- An API the mock does not know is nil, exactly as a misspelt one is in the client, so the call fails loudly.
Mock = { frames = {}, timers = {}, now = 0, errors = {}, printed = {}, notes = {}, screenshots = 0, templates = {} }
-- templates the addon declares in its XML files
for template in __templates:gmatch("[^\n]+") do
    Mock.templates[template] = true
end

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
    local texture = NewWidget("Texture")
    texture.parent = self
    return texture
end
function Methods:CreateFontString(_, _, inherits)
    local fontString = NewWidget("FontString")
    fontString.parent = self
    fontString.inherits = inherits
    return fontString
end
function Methods:CreateLine()
    return NewWidget("Line")
end

-- Texture
function Methods:SetTexture(file)
    self.texture = file
    return true
end
function Methods:GetTextureFileID()
    -- a scenario may say the client has no map tiles
    local missing = Mock.missingTiles and type(self.texture) == "string" and self.texture:find("WorldMap", 1, true)
    return self.texture and not missing and 448070 or nil
end
function Methods:SetEnabled(enabled)
    self.enabled = enabled
end
function Methods:SetAlpha(alpha)
    self.alpha = alpha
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
-- WidgetAPI lists the child returned by CreateActor as ModelSceneActor. As in the client, a template
-- has to be declared in XML that the addon ships.
function Methods:CreateActor(_, template)
    if template and not Mock.templates[template] then error("CreateActor: unknown template " .. template) end
    local actor = NewWidget("ModelSceneActor")
    actor.template = template
    return actor
end
function Methods:SetAnimation(id)
    self.animation = id
end
function Methods:GetAnimation()
    return self.animation
end
function Methods:SetYaw(yaw)
    self.yaw = yaw
end
function Methods:SetCameraOrientationByYawPitchRoll(yaw, pitch)
    self.cameraYaw, self.cameraPitch = yaw, pitch
end

-- Texture state that scenarios check
function Methods:SetAtlas(atlas)
    self.atlas = atlas
end
function Methods:SetRadialProgressBarPercent(percent)
    self.radialPercent = percent
end
function Methods:GetRadialProgressBarPercent()
    return self.radialPercent
end
function Methods:SetRadialProgressBarEndOffset(offset)
    self.radialEnd = offset
end
function Methods:GetRadialProgressBarEndOffset()
    return self.radialEnd
end
function Methods:SetRotation(radians)
    self.rotation = radians
end
function Methods:SetTextColor(red, green, blue)
    self.textColour = { red, green, blue }
end
function Methods:SetVertexColor(red, green, blue, alpha)
    self.colour = { red, green, blue, alpha }
end
-- the last anchor of a region: enough to check where a mark was put
function Methods:SetPoint(point, relativeTo, relativePoint, x, y)
    self.point = { point, relativeTo, relativePoint, x, y }
end
function Methods:SetRadialProgressBarStartOffset(offset)
    self.radialStart = offset
end
function Methods:GetRadialProgressBarStartOffset()
    return self.radialStart
end
function Methods:SetModelByCreatureDisplayID(displayID)
    self.displayID = displayID
    -- what the OnModelLoaded script of the addon's actor template does in the client
    if self.template then self.templateScripts = true end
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
function Methods:SetCameraPosition(x, y, z)
    self.cameraPosition = { x, y, z }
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

-- Makes one method of a widget type raise, for scenarios about a client that refuses a call.
function Mock.Refuse(kind, method)
    widgetMetas[kind].__index[method] = function()
        error(method .. " refused")
    end
end

function CreateFrame(kind, name, parent, template)
    if not widgetMetas[kind] then error("CreateFrame: unknown widget type: " .. tostring(kind)) end
    local frame = NewWidget(kind)
    frame.parent = parent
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
function CreateAtlasMarkup(atlas, width, height)
    return ("|A:%s:%s:%s|a"):format(atlas, height, width)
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
    -- no dungeon maps on WoW Forever, as far as its data tables show
    GetMapInfo = function() end,
    GetMapWorldSize = function() end,
}

-- Item icons by item ID; an item the scenario did not name has none.
C_Item = {
    GetItemIconByID = function(itemID)
        return Mock.itemIcons[itemID]
    end,
}

C_Texture = {
    GetAtlasInfo = function(atlas)
        if Mock.missingAtlases[atlas] then return nil end
        return { width = 64, height = 64 }
    end,
}

-- Spell data as the client holds it: names and icons at once, descriptions only after a request.
C_Spell = {
    GetSpellInfo = function(spellID)
        local known = Mock.spells[spellID]
        if known ~= nil then return known or nil end
        return { name = "Spell " .. spellID, iconID = 136243, castTime = 2000, minRange = 0, maxRange = 45 }
    end,
    RequestLoadSpellData = function(spellID)
        C_Timer.After(1, function()
            Mock.loadedSpells[spellID] = true
        end)
    end,
    IsSpellDataCached = function(spellID)
        return Mock.loadedSpells[spellID] == true
    end,
    GetSpellDescription = function(spellID)
        return Mock.loadedSpells[spellID] and "Deals damage." or ""
    end,
}

function GetTime()
    return Mock.now
end

GameTooltip = NewWidget("GameTooltip")
GameTooltip.shown = false
-- comes from a Blizzard Lua mixin in the real client, not from the widget type
function GameTooltip:SetSpellByID(spellID)
    self.spellID = spellID
end
function GameTooltip:NumLines()
    return self.spellID and 3 or 0
end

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
-- Atlases the client is to report as absent, by name, and spells whose data has arrived.
Mock.missingAtlases = {}
Mock.loadedSpells = {}
Mock.itemIcons = {}
-- What the client answers about a spell, by ID: a table, or false for a spell it does not know.
-- Any other spell is a 45 yd, 2 s cast named "Spell <ID>".
Mock.spells = {}
-- Animations a loaded model reports.
Mock.animations = { [0] = true, [4] = true, [100] = true, [180] = true, [182] = true, [229] = true }

-- Loads the addon's files in .toc order, each with the addon name and the shared table, as the client does.
function Mock.Load(addon, files, read)
    local ns = {}
    Mock.ns = ns -- for a scenario that must hand a library its own data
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
            -- as in the client, a frame that is hidden, or inside a hidden one, gets no OnUpdate
            if frame.scripts.OnUpdate and Mock.Visible(frame) then
                Protected("OnUpdate", frame.scripts.OnUpdate, frame, 0.05)
            end
        end
    end
end

-- Whether a widget and everything it sits in is shown.
function Mock.Visible(widget)
    while widget do
        if not widget.shown then return false end
        widget = widget.parent
    end
    return true
end

-- Clicks the button with this text; fails if there is none.
function Mock.Click(text)
    for _, frame in ipairs(Mock.frames) do
        if frame.kind == "Button" and frame.text == text and frame.scripts.OnClick then
            -- as in the client, a disabled button does not click
            if frame.enabled == false then
                Mock.errors[#Mock.errors + 1] = 'button "' .. text .. '" is disabled'
                return
            end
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
