-- DontWipe: boss tactics shown in the game, step by step. Local only: it reads nothing from
-- combat and sends nothing. Open with /tactics or /tac.
local ADDON, ns = ...

local Log = ns.use("shared-utils-log")
local Guide = ns.use("tactics-domain-guide")
local Player = ns.use("tactics-feature-player")

local Toggle = Log.Guard("плеер", Player.Toggle)

local loader = CreateFrame("Frame")
loader:RegisterEvent("ADDON_LOADED")
loader:SetScript(
    "OnEvent",
    Log.Guard("загрузка аддона", function(self, _, name)
        if name ~= ADDON then return end
        self:UnregisterEvent("ADDON_LOADED")
        -- the journal of the last session is what a run in the game is judged by
        DontWipeDB = { log = Log.Lines() }
        local guides = {}
        for _, raw in ipairs(Guide.Shipped()) do
            local guide, refusal = Guide.Load(raw)
            if guide then
                guides[#guides + 1] = guide
            else
                Log.Write("! гайд не прошёл проверку формата: %s", refusal)
            end
        end
        Player.Setup(guides)
    end)
)

SLASH_DONTWIPE1 = "/tactics"
SLASH_DONTWIPE2 = "/tac"
SlashCmdList["DONTWIPE"] = Toggle
-- the addon compartment button, named in the .toc
DontWipe_Toggle = Toggle
