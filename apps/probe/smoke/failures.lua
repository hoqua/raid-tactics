-- Scenario for the mock client: a client that refuses calls. A failure has to show up in the journal,
-- never pass for an empty answer or vanish.
local function Journal()
    return table.concat(TacticsProbeDB.log or {}, "\n")
end

local function ExpectLine(text)
    Mock.Expect(Journal():find(text, 1, true) ~= nil, "journal has no line with: " .. text .. "\n" .. Journal())
end

-- inside an instance the client names no map for the player
C_Map.GetBestMapForUnit = function() end

Mock.Slash("/tprobe")

-- the scene's camera raises: an error under a timer, which the client would show to nobody
for _, scene in ipairs(Mock.Widgets("ModelScene")) do
    scene.SetCameraPosition = function()
        error("camera refused")
    end
end

Mock.Advance(6)
ExpectLine("карта игрока (uiMapID): нет")
ExpectLine("! проверки стенда:")
ExpectLine("camera refused")

-- the scene never became ready, so the auto test must refuse to start and take no screenshots
Mock.Click("Автотест (снимки)")
Mock.Advance(5)
ExpectLine("! Автотест: модели ещё не загружены")
Mock.Expect(Mock.screenshots == 0, "no screenshots without loaded models, got " .. Mock.screenshots)
