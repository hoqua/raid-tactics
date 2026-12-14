-- A stand-in for the WoW client, enough to run an addon's code paths outside the game.
-- Widgets expose the methods listed in the client dump and remember only what scenarios need.
-- An API the mock does not know is nil, exactly as a misspelt one is in the client, so the call fails loudly.
Mock = {
    frames = {},
    timers = {},
    now = 0,
    errors = {},
    printed = {},
    notes = {},
    screenshots = 0,
    templates = {},
    snapshots = {},
}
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
function Methods:GetName()
    return self.name
end
function Methods:IsShown()
    return self.shown
end
-- sizeWidth and sizeHeight are what the addon set; width and height also hold the default a
-- widget starts with
function Methods:SetSize(width, height)
    self.width, self.height = width, height
    self.sizeWidth, self.sizeHeight = width, height
end
function Methods:SetWidth(width)
    self.width, self.sizeWidth = width, width
end
function Methods:SetHeight(height)
    self.height, self.sizeHeight = height, height
end
function Methods:GetSize()
    return self.width, self.height
end
function Methods:GetWidth()
    return self.width
end
function Methods:SetAllPoints(other)
    self.allPoints = other or self.parent
    if type(other) == "table" and other.width then
        self.width, self.height = other.width, other.height
    end
end
function Methods:GetEffectiveScale()
    return 0.64
end
function Methods:GetFrameLevel()
    return self.level or 1
end
function Methods:SetFrameLevel(level)
    self.level = level
end
function Methods:SetClipsChildren(clips)
    self.clips = clips
end
function Methods:SetFont(_, size, flags)
    self.fontSize, self.fontFlags = size, flags
end
function Methods:SetJustifyH(side)
    self.justifyH = side
end
function Methods:SetJustifyV(side)
    self.justifyV = side
end
function Methods:SetSpacing(spacing)
    self.spacing = spacing
end
function Methods:SetWordWrap(wraps)
    self.wraps = wraps
end
function Methods:SetMaxLines(lines)
    self.maxLines = lines
end
function Methods:SetColorTexture(red, green, blue, alpha)
    self.fill = { red, green, blue, alpha or 1 }
end
function Methods:SetText(text)
    self.text = text
end
function Methods:GetNumber()
    return tonumber(self.text) or 0
end
function Methods:CreateTexture(_, layer)
    local texture = NewWidget("Texture")
    texture.parent, texture.layer = self, layer
    return texture
end
-- A button's caption as a widget of its own; the words stay on the button, where scenarios look.
function Methods:GetFontString()
    -- as in the client, a button has no caption until it is given words
    if self.text == nil then return nil end
    self.caption = self.caption or self:CreateFontString()
    return self.caption
end
-- sixteen units a line, none for an empty label: enough for layouts that follow the text
function Methods:GetStringHeight()
    if (self.text or "") == "" then return 0 end
    return 16 * (1 + select(2, self.text:gsub("\n", "")))
end

function Methods:CreateFontString(_, layer)
    local fontString = NewWidget("FontString")
    fontString.parent, fontString.layer = self, layer
    return fontString
end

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
function Methods:SetSpellVisualKit(kitID)
    self.effect = kitID
end
function Methods:SetScale(scale)
    self.scale = scale
end

function Methods:SetDisplayInfo(displayID)
    self.displayID = displayID
end
function Methods:GetDisplayInfo()
    return self.displayID
end
function Methods:GetModelFileID()
    return self.fileID or (self.displayID and 123465) or nil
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
    actor.scene = self
    actor.template = template
    return actor
end
function Methods:SetAnimation(id)
    self.animation = id
end
function Methods:SetYaw(yaw)
    self.yaw = yaw
end
function Methods:SetCameraOrientationByYawPitchRoll(yaw, pitch)
    self.cameraYaw, self.cameraPitch = yaw, pitch
end

function Methods:SetAtlas(atlas)
    self.atlas = atlas
end
function Methods:SetDesaturated(desaturated)
    self.desaturated = desaturated
end
function Methods:SetRadialProgressBarPercent(percent)
    self.radialPercent = percent
end
function Methods:SetTextColor(red, green, blue)
    self.textColour = { red, green, blue }
end
function Methods:SetVertexColor(red, green, blue, alpha)
    self.colour = { red, green, blue, alpha }
end
-- `point` is the last anchor of a region, enough to check where a mark was put; `points` is all of
-- them since the last ClearAllPoints, for a picture of the layout
function Methods:SetPoint(point, relativeTo, relativePoint, x, y)
    self.point = { point, relativeTo, relativePoint, x, y }
    self.points = self.points or {}
    -- as in the client, a point set again replaces the earlier one
    for index, earlier in ipairs(self.points) do
        if earlier[1] == point then
            self.points[index] = self.point
            return
        end
    end
    self.points[#self.points + 1] = self.point
end
function Methods:ClearAllPoints()
    self.point, self.points, self.allPoints = nil, nil, nil
end
function Methods:SetRadialProgressBarStartOffset(offset)
    self.radialStart = offset
end
function Methods:SetModelByCreatureDisplayID(displayID)
    self.displayID = displayID
    return true
end
function Methods:SetModelByFileID(fileID)
    self.fileID = fileID
    return true
end
function Methods:IsLoaded()
    return self.displayID ~= nil or self.fileID ~= nil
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
    frame.parent, frame.template = parent, template
    if template and template:find("BasicFrameTemplate", 1, true) then frame.TitleText = NewWidget("FontString") end
    -- the client's framed window: a title on its bar and a portrait in its corner
    if template == "PortraitFrameTemplate" then
        frame.TitleContainer = { TitleText = NewWidget("FontString") }
        frame.PortraitContainer = { portrait = NewWidget("Texture") }
        frame.TitleContainer.TitleText.parent, frame.PortraitContainer.portrait.parent = frame, frame
    end
    -- the backdrop calls come with the template, not with the widget type
    if template == "BackdropTemplate" then
        function frame:SetBackdrop() end
        function frame:SetBackdropColor(red, green, blue, alpha)
            self.fill = { red, green, blue, alpha or 1 }
        end
        function frame:SetBackdropBorderColor(red, green, blue)
            self.border = { red, green, blue }
        end
    end
    frame.name = name
    if name then _G[name] = frame end
    return frame
end

function CreateFont(name)
    local font = NewWidget("Font")
    _G[name] = font
    return font
end

function SetPortraitTextureFromCreatureDisplayID(texture, displayID)
    texture.portraitOf = displayID
end
-- Sounds are counted by kit, for a scenario to ask what was played.
SOUNDKIT = {
    IG_SPELLBOOK_OPEN = 829,
    IG_SPELLBOOK_CLOSE = 830,
    IG_ABILITY_PAGE_TURN = 836,
    IG_CHARACTER_INFO_TAB = 841,
    IG_QUEST_LIST_SELECT = 877,
}
Mock.sounds = {}
function PlaySound(kit)
    Mock.sounds[kit] = (Mock.sounds[kit] or 0) + 1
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
-- The game's tooltip: scenarios read which spell it shows from Mock.tooltip.
GameTooltip = {
    SetOwner = function() end,
    SetSpellByID = function(_, spellID)
        Mock.tooltip = spellID
    end,
    SetText = function(_, text)
        Mock.tooltip = text
    end,
    Show = function() end,
    Hide = function()
        Mock.tooltip = nil
    end,
}
function GetFramerate()
    return 60
end
function issecretvalue()
    return false
end
-- the client says at the end of the frame whether it saved the file; Mock.screenshotsFail makes
-- it say no
function Screenshot()
    Mock.screenshots = Mock.screenshots + 1
    C_Timer.After(0, function()
        Mock.Fire(Mock.screenshotsFail and "SCREENSHOT_FAILED" or "SCREENSHOT_SUCCEEDED")
    end)
end

-- Item icons by item ID; an item the scenario did not name has none.
C_Item = {
    GetItemIconByID = function(itemID)
        return Mock.itemIcons[itemID]
    end,
}

-- Spell data as the client holds it.
C_Spell = {
    GetSpellInfo = function(spellID)
        local known = Mock.spells[spellID]
        if known ~= nil then return known or nil end
        return { name = "Spell " .. spellID, iconID = 136243, maxRange = 45 }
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

-- The client's page arrow on show: the next page's for 1, the previous page's for -1.
function Mock.PageArrow(delta)
    local template = delta > 0 and "PagingControlsNextPageButtonTemplate" or "PagingControlsPrevPageButtonTemplate"
    for _, frame in ipairs(Mock.frames) do
        if frame.template == template and Mock.Visible(frame) then return frame end
    end
end

-- Clicks the button on show with this text; fails if there is none.
function Mock.Click(text)
    for _, frame in ipairs(Mock.frames) do
        if frame.kind == "Button" and frame.text == text and frame.scripts.OnClick and Mock.Visible(frame) then
            -- as in the client, a disabled button does not click
            if frame.enabled == false then
                Mock.errors[#Mock.errors + 1] = 'button "' .. text .. '" is disabled'
                return
            end
            Protected("click " .. text, frame.scripts.OnClick, frame, "LeftButton")
            return
        end
    end
    Mock.errors[#Mock.errors + 1] = 'no button "' .. text .. '" on show'
end

-- Clicks the client's page arrow on show: the next page's for 1, the previous page's for -1.
function Mock.ClickPage(delta)
    local arrow = Mock.PageArrow(delta)
    local name = "page arrow " .. delta
    if not arrow then
        Mock.errors[#Mock.errors + 1] = "no " .. name .. " on show"
    elseif arrow.enabled == false then
        Mock.errors[#Mock.errors + 1] = name .. " is disabled"
    else
        Protected("click " .. name, arrow.scripts.OnClick, arrow, "LeftButton")
    end
end

-- A picture of the layout, for a person to look at: every widget under `root` as plain data, kept
-- under `name`. The runner turns each into a page (tools/addon/smoke/picture.html); what the client
-- draws itself (its textures, the map, the 3D model) is only marked there.
local SNAPSHOT_FIELDS = {
    "kind",
    "shown",
    "template",
    "sizeWidth",
    "sizeHeight",
    "level",
    "layer",
    "clips",
    "alpha",
    "text",
    "fontSize",
    "fontFlags",
    "justifyH",
    "justifyV",
    "spacing",
    "wraps",
    "maxLines",
    "textColour",
    "fill",
    "border",
    "texture",
    "atlas",
    "colour",
    "radialPercent",
    "radialStart",
    "enabled",
    "cameraPosition",
}

-- Plain data as JSON: a table with a first element is a list, any other table an object.
local function Encode(value)
    local kind = type(value)
    if kind == "table" then
        local parts = {}
        if value[1] ~= nil then
            for index, item in ipairs(value) do
                parts[index] = Encode(item)
            end
            return "[" .. table.concat(parts, ",") .. "]"
        end
        for key, item in pairs(value) do
            parts[#parts + 1] = Encode(tostring(key)) .. ":" .. Encode(item)
        end
        table.sort(parts)
        return "{" .. table.concat(parts, ",") .. "}"
    elseif kind == "string" then
        local escaped = value:gsub('[%c"\\]', function(character)
            return ("\\u%04x"):format(character:byte())
        end)
        return '"' .. escaped .. '"'
    elseif kind == "number" or kind == "boolean" then
        return tostring(value)
    end
    return "null"
end
function Mock.Snapshot(name, root)
    local ids, widgets = {}, {}
    for index, widget in ipairs(Mock.frames) do
        ids[widget] = index
    end
    local function Anchor(point)
        -- SetPoint(point), SetPoint(point, x, y) and the full form
        local relativeTo, relativePoint, x, y = point[2], point[3], point[4], point[5]
        if type(relativeTo) == "number" then
            relativeTo, relativePoint, x, y = nil, nil, point[2], point[3]
        end
        return { point[1], relativeTo and ids[relativeTo] or false, relativePoint or point[1], x or 0, y or 0 }
    end
    for index, widget in ipairs(Mock.frames) do
        local entry = { id = index, parent = widget.parent and ids[widget.parent] or false }
        for _, field in ipairs(SNAPSHOT_FIELDS) do
            entry[field] = widget[field]
        end
        entry.allPoints = widget.allPoints and ids[widget.allPoints] or nil
        if widget.points then
            entry.points = {}
            for _, point in ipairs(widget.points) do
                entry.points[#entry.points + 1] = Anchor(point)
            end
        end
        if widget.caption then entry.caption = ids[widget.caption] end
        if widget.kind == "ModelScene" then entry.actors = {} end
        widgets[index] = entry
    end
    -- an actor is no child of its scene, so it is listed with it here
    for _, widget in ipairs(Mock.frames) do
        local scene = widget.kind == "ModelSceneActor" and ids[widget.scene] and widgets[ids[widget.scene]]
        if scene then
            scene.actors[#scene.actors + 1] = {
                position = widget.position,
                yaw = widget.yaw,
                animation = widget.animation,
                displayID = widget.displayID,
                scale = widget.scale,
                alpha = widget.alpha,
                shown = widget.shown,
            }
        end
    end
    Mock.snapshots[#Mock.snapshots + 1] = Encode({ name = name, root = ids[root], widgets = widgets })
end

-- Clicks the button on show that holds a label with this text (a tile, a row); fails if there is none.
function Mock.ClickHolding(text)
    for _, label in ipairs(Mock.Widgets("FontString")) do
        local button = label.parent
        if label.text == text and button and button.kind == "Button" and Mock.Visible(button) then
            if button.enabled == false then
                Mock.errors[#Mock.errors + 1] = 'button holding "' .. text .. '" is disabled'
                return
            end
            Protected("click " .. text, button.scripts.OnClick, button, "LeftButton")
            return
        end
    end
    Mock.errors[#Mock.errors + 1] = 'no button holding "' .. text .. '" on show'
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

-- The addon's journal as one text: what every app reports through shared-utils-log.
function Mock.Journal()
    return table.concat(Mock.ns.use("shared-utils-log").Lines(), "\n")
end

function Mock.ExpectLine(text)
    local journal = Mock.Journal()
    Mock.Expect(journal:find(text, 1, true) ~= nil, "journal has no line with: " .. text .. "\n" .. journal)
end

-- A line with "!" is how the addons report a failure.
function Mock.ExpectNoFailures()
    for _, line in ipairs(Mock.ns.use("shared-utils-log").Lines()) do
        Mock.Expect(not line:find("!", 1, true), "journal reports a failure: " .. line)
    end
end

-- Text for `--verbose` runs, e.g. the addon's own journal.
function Mock.Note(text)
    Mock.notes[#Mock.notes + 1] = text
end

function Mock.Expect(condition, message)
    if not condition then Mock.errors[#Mock.errors + 1] = "expectation failed: " .. message end
end
