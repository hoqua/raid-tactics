-- Scenario for the mock client: run 2 on a client whose animations report their end, each one twice,
-- as a looping animation would. Which client the real one is, is what run 2 finds out.
local function Journal()
    return table.concat(TacticsProbeDB.log or {}, "\n")
end

local function ExpectLine(text)
    Mock.Expect(Journal():find(text, 1, true) ~= nil, "journal has no line with: " .. text .. "\n" .. Journal())
end

Mock.Slash("/tprobe")
Mock.Advance(6) -- the scene and its actor exist only after the bench has run its checks
for _, actor in ipairs(Mock.Widgets("ModelSceneActor")) do
    -- every animation ends 1.5 s after it starts and again 1.5 s later; then the model goes back to Stand.
    -- The client calls the template's script, which calls the actor's own OnAnimFinished.
    local plays = 0
    actor.SetAnimation = function(self, id)
        self.animation = id
        plays = plays + 1
        local play = plays
        -- an animation that was replaced no longer reports anything
        local function IfStillPlaying(effect)
            return function()
                if plays == play then effect() end
            end
        end
        for _, after in ipairs({ 1.5, 3 }) do
            C_Timer.After(
                after,
                IfStillPlaying(function()
                    self:OnAnimFinished()
                end)
            )
        end
        C_Timer.After(
            3,
            IfStillPlaying(function()
                self.animation = 0
            end)
        )
    end
end
Mock.Click("Проверки 2 (снимки)")
Mock.Advance(60)

ExpectLine("анимация 182 за 8 с: OnAnimFinished пришёл 2 раз (на секундах: 1.50, 3.00)")
ExpectLine(" с: 182; 3.00 с: 0")
ExpectLine("анимация 180 за 8 с: OnAnimFinished пришёл 2 раз")
ExpectLine("Проверки 2 закончен: снимков сохранено 7 из 7")
