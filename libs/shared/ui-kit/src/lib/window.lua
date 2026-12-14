-- The window an addon opens: the client's own framed window with a portrait in its corner
-- (PortraitFrameTemplate, what its spellbook and world map are built on), dragged by any free part
-- of it, closed by its button or by Escape. It opens and closes with the spellbook's sounds.
local _, ns = ...
local Kit = ns.lib("shared-ui-kit")

local Log = ns.use("shared-utils-log")

-- each window's own portrait, the `icon` it was built with
local icons = {}

-- Builds the window, hidden and in the middle of the screen, and returns it. `name` becomes a
-- global of the client: closing on Escape goes by name. `title` is written on its bar and `icon`,
-- a texture, is its portrait until Kit.SetPortrait gives it another. What it holds starts
-- Kit.TITLE_BAR under its top; the portrait covers Kit.PORTRAIT of its top left corner.
function Kit.Window(name, width, height, title, icon)
    local window = CreateFrame("Frame", name, UIParent, "PortraitFrameTemplate")
    window:Hide()
    -- the template's own parts, by the names its XML gives them
    window.TitleContainer.TitleText:SetText(title)
    window.PortraitContainer.portrait:SetTexture(icon)
    icons[window] = icon
    window:SetSize(width, height)
    window:SetPoint("CENTER")
    window:SetFrameStrata("HIGH")
    -- Another window of the same strata would otherwise have its frames drawn between ours (seen in
    -- game): a top-level frame is raised over the rest of its strata, children and all, on a click,
    -- and here also each time it is shown.
    window:SetToplevel(true)
    window:SetScript(
        "OnShow",
        Log.Guard("показ окна", function()
            window:Raise()
            PlaySound(SOUNDKIT.IG_SPELLBOOK_OPEN)
        end)
    )
    window:SetScript(
        "OnHide",
        Log.Guard("скрытие окна", function()
            PlaySound(SOUNDKIT.IG_SPELLBOOK_CLOSE)
        end)
    )
    window:SetClampedToScreen(true)
    window:SetMovable(true)
    window:EnableMouse(true)
    window:RegisterForDrag("LeftButton")
    window:SetScript(
        "OnDragStart",
        Log.Guard("перетаскивание окна", function()
            window:StartMoving()
        end)
    )
    window:SetScript(
        "OnDragStop",
        Log.Guard("перетаскивание окна", function()
            window:StopMovingOrSizing()
        end)
    )
    tinsert(UISpecialFrames, name) -- closes on Escape; the close button comes with the template
    return window
end

-- Puts a creature's face in the portrait of a window of Kit.Window, or with nil its own icon back.
function Kit.SetPortrait(window, displayID)
    local portrait = window.PortraitContainer.portrait
    if displayID then
        SetPortraitTextureFromCreatureDisplayID(portrait, displayID)
    else
        portrait:SetTexture(icons[window])
    end
end
