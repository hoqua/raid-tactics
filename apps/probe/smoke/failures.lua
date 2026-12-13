-- Scenario for the mock client: a client that refuses calls. A failure has to show up in the journal,
-- never pass for an empty answer or vanish.
Mock.Slash("/tprobe")

-- the scene's camera raises: an error under a timer, which the client would show to nobody
for _, scene in ipairs(Mock.Widgets("ModelScene")) do
    scene.SetCameraPosition = function()
        error("camera refused")
    end
end

Mock.Advance(6)
Mock.ExpectLine("! проверки стенда:")
Mock.ExpectLine("camera refused")

-- the scene never became ready, so the auto test must refuse to start and take no screenshots
Mock.Click("Автотест (снимки)")
Mock.Advance(5)
Mock.ExpectLine("! Автотест: модели ещё не загружены")
Mock.Expect(Mock.screenshots == 0, "no screenshots without loaded models, got " .. Mock.screenshots)
