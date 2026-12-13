-- What a run starts with: which client this is, and whether it has the lair's map.
local _, ns = ...
local Bench = ns.lib("probe-feature-bench")

local Log = ns.use("shared-utils-log")
local MapArt = ns.use("shared-data-access-map-art")

function Bench._ReportClient()
    local version, build, _, toc = GetBuildInfo()
    local inInstance, instanceType = IsInInstance()
    local instanceName, _, _, _, _, _, _, instanceID = GetInstanceInfo()
    Log.Write("== Клиент ==")
    Log.Write(
        "версия %s, билд %s, интерфейс %s, WOW_PROJECT_ID %s, CAMELOT %s, язык %s",
        version,
        build,
        toc,
        WOW_PROJECT_ID,
        WOW_PROJECT_CAMELOT,
        GetLocale()
    )
    Log.Write(
        "инстанс: внутри=%s тип=%s имя=%s id=%s",
        inInstance,
        instanceType,
        instanceName,
        instanceID
    )
    -- nil inside instances on WoW Forever
    Log.Write("карта игрока (uiMapID): %s", C_Map.GetBestMapForUnit("player") or "нет")
    Log.Write(
        "масштаб интерфейса %s, экран %sx%s",
        UIParent:GetEffectiveScale(),
        GetScreenWidth(),
        GetScreenHeight()
    )
end

-- Looks for the lair's map among the client's classic tiles. Returns the map source, or nil if a tile is missing.
function Bench._ReportMap()
    local folder = Bench._config.legacyFolder
    local source, found, fileIDs = MapArt.FromLegacyFolder(folder)
    Log.Write("== Карта логова ==")
    Log.Write(
        "  Interface\\WorldMap\\%s: найдено тайлов %s из %s (файлы: %s)",
        folder,
        found,
        #fileIDs,
        table.concat(fileIDs, " ")
    )
    Log.Write(
        "  ИТОГ карта: %s",
        source and "тайлы клиента"
            or "в клиенте НЕ найдена, нужна своя картинка"
    )
    return source
end
