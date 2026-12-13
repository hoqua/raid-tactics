-- TacticsProbe: a test bench for what the tactics player will stand on. It answers whether Onyxia's
-- model loads and which animations it has, whether a camera can look straight down at it, and whether
-- the client has the lair's map. It reads nothing from combat and sends nothing. Open with /tprobe.
local ADDON, ns = ...

local Bench = ns.use("probe-feature-bench")
local AutoTest = ns.use("probe-feature-auto-test")

local ONYXIA = {
    displayID = 8570, -- from private-server data; confirmed on WoW Forever build 71346
    npcID = 10184,
    maxAnimID = 1700,
    legacyFolder = "OnyxiasLair",
    room = { x = 0.67, y = 0.42, zoom = 3 }, -- the boss room on the lair map, as fractions of the map
}

local loader = CreateFrame("Frame")
loader:RegisterEvent("ADDON_LOADED")
loader:SetScript("OnEvent", function(self, _, name)
    if name ~= ADDON then return end
    self:UnregisterEvent("ADDON_LOADED")
    TacticsProbeDB = TacticsProbeDB or {}
    Bench.Setup(ONYXIA, TacticsProbeDB)
    Bench.AddButton("Автотест (снимки)", 150, AutoTest.Run)
    print("|cff66ccffTacticsProbe|r загружен: набери /tprobe")
end)

SLASH_TACTICSPROBE1 = "/tprobe"
SlashCmdList["TACTICSPROBE"] = Bench.Toggle
