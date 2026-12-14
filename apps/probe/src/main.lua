-- TacticsProbe: the test bench for a boss the tactics player is to show. It loads the boss's model,
-- lists its animations, measures its bounding box, shows it from the side and from above, and draws
-- the instance's map from the client's tiles. It reads nothing from combat and sends nothing.
-- Open with /tprobe.
local ADDON, ns = ...

local Log = ns.use("shared-utils-log")
local Bench = ns.use("probe-feature-bench")
local AutoTest = ns.use("probe-feature-auto-test")

local ONYXIA = {
    displayID = 8570, -- from private-server data; confirmed on WoW Forever build 71346
    maxAnimID = 1700,
    legacyFolder = "OnyxiasLair",
    room = { x = 0.67, y = 0.42, zoom = 3 }, -- the boss room on the lair map, as fractions of the map
}

local loader = CreateFrame("Frame")
loader:RegisterEvent("ADDON_LOADED")
loader:SetScript(
    "OnEvent",
    Log.Guard("загрузка аддона", function(self, _, name)
        if name ~= ADDON then return end
        self:UnregisterEvent("ADDON_LOADED")
        TacticsProbeDB = TacticsProbeDB or {}
        Bench.Setup(ONYXIA, TacticsProbeDB)
        Bench.AddButton("Автотест (снимки)", 150, AutoTest.Run)
        print("|cff66ccffTacticsProbe|r загружен: набери /tprobe")
    end)
)

SLASH_TACTICSPROBE1 = "/tprobe"
SlashCmdList["TACTICSPROBE"] = Log.Guard("стенд", Bench.Toggle)
