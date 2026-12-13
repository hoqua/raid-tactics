-- TacticsProbe: a test bench for what the tactics player will stand on. It answers whether Onyxia's
-- model loads and which animations it has, whether a camera can look straight down at it, and whether
-- the client has the lair's map. It reads nothing from combat and sends nothing. Open with /tprobe.
local ADDON, ns = ...

local Bench = ns.use("probe-feature-bench")
local AutoTest = ns.use("probe-feature-auto-test")
local Checks = ns.use("probe-feature-checks")

local ONYXIA = {
    displayID = 8570, -- from private-server data; confirmed on WoW Forever build 71346
    npcID = 10184,
    maxAnimID = 1700,
    legacyFolder = "OnyxiasLair",
    room = { x = 0.67, y = 0.42, zoom = 3 }, -- the boss room on the lair map, as fractions of the map
    -- World coordinates (X north, Y west), from sources outside the game: docs/PLAYER-STEP-1.md
    map = { north = 98.246, west = 111.383, widthYards = 483.118, heightYards = 322.079 },
    arena = { x = -43, y = -215, viewYards = 170 },
    rest = { x = -4.9, y = -217.2 },
    landmarks = { wall = { x = 35, y = -215 }, entrance = { x = -118, y = -232 } },
}

-- What run 2 asks the client about: the icons and spells the first scene would use.
local CHECKS = {
    atlases = {
        "UI-LFG-RoleIcon-Tank",
        "UI-LFG-RoleIcon-Healer",
        "UI-LFG-RoleIcon-DPS",
        "UI-LFG-RoleIcon-RangedDPS",
        "common-icon-checkmark",
        "common-icon-redx",
    },
    markerFile = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_8",
    spells = { 18435, 18500, 15847, 19633, 19983, 1298428 }, -- breath, buffet, tail, knock away, cleave, blast nova
    mapID = 248,
}

local loader = CreateFrame("Frame")
loader:RegisterEvent("ADDON_LOADED")
loader:SetScript("OnEvent", function(self, _, name)
    if name ~= ADDON then return end
    self:UnregisterEvent("ADDON_LOADED")
    TacticsProbeDB = TacticsProbeDB or {}
    Bench.Setup(ONYXIA, TacticsProbeDB)
    Bench.AddButton("Автотест (снимки)", 150, AutoTest.Run)
    Checks.Setup(CHECKS)
    Bench.AddButton("Проверки 2 (снимки)", 160, Checks.Run)
    print("|cff66ccffTacticsProbe|r загружен: набери /tprobe")
end)

SLASH_TACTICSPROBE1 = "/tprobe"
SlashCmdList["TACTICSPROBE"] = Bench.Toggle
