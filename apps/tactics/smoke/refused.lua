-- Scenario for the mock client: a client that refuses the uncertain calls. The player must say so in
-- the journal and keep working with what it has.
Mock.missingTiles = true
-- a spell and an item of the guide that this client does not have
Mock.spells[18500] = false
Mock.itemIcons[16309] = nil

-- an opening that the client breaks half way is written down, and the next one works
local read = C_Spell.GetSpellInfo
C_Spell.GetSpellInfo = function()
    error("request refused", 0)
end
Mock.Slash("/tactics")
Mock.ClickHolding("Onyxia")
Mock.ExpectLine("! плитка Onyxia: request refused")
C_Spell.GetSpellInfo = read

Mock.ClickHolding("Onyxia")
-- the boss's actor, the first made, refuses spell visual kits: a call never yet seen in the game
Mock.Widgets("ModelSceneActor")[1].SetSpellVisualKit = function()
    error("kit refused", 0)
end
Mock.Click("Phase 1")
Mock.ExpectLine("! карты OnyxiasLair в клиенте нет (тайлов 0), арена без пола")
Mock.ClickPage(1)
Mock.ClickPage(1)
Mock.Advance(3)
Mock.ExpectLine("шаг 3 из сцены 1 показан")

Mock.ExpectLine("! клиент не знает заклинания 18500")
Mock.ExpectLine("! у клиента нет предмета 16309")
-- the step opens on Flame Breath, whose effect the client refused: said, and the page goes on
Mock.ExpectLine("! эффект 4450 клиент не показал: kit refused")
local abilities = {}
for _, button in ipairs(Mock.Widgets("Button")) do
    if button.selected and button.icon and Mock.Visible(button) then abilities[#abilities + 1] = button end
end
Mock.Expect(
    #abilities == 4 and abilities[2].icon.texture == "Interface\\Icons\\INV_Misc_QuestionMark",
    "an unknown spell keeps its place, under a question mark"
)
-- picked, it is on show without a card and without an error
abilities[2].scripts.OnClick(abilities[2], "LeftButton")
Mock.Advance(0.5)
Mock.Expect(abilities[2].selected.shown, "the unknown spell should be the one picked out")
local told = select(2, Mock.Journal():gsub("клиент не знает заклинания 18500", ""))
Mock.Expect(told == 1, "an unknown spell is journalled once, was " .. told .. " times")
local card
for _, frame in ipairs(Mock.Widgets("Frame")) do
    if frame.width == 268 and frame.height == 96 then card = frame end
end
Mock.Expect(card ~= nil and card.shown, "a spell the client does not know still has the guide's note")
for _, line in ipairs(DontWipeDB.log) do
    Mock.Expect(not line:find("кадр плеера", 1, true), "the unknown spell broke a frame: " .. line)
end

-- an error under the frame script reaches the journal, once
-- the last actor made, one of the open page's eggs: a move sets its yaw every frame
local actors = Mock.Widgets("ModelSceneActor")
actors[#actors].SetYaw = function()
    error("yaw refused")
end
Mock.ClickPage(-1)
Mock.Advance(1)
Mock.ExpectLine("! кадр плеера: ")
local count = select(2, Mock.Journal():gsub("yaw refused", ""))
Mock.Expect(count == 1, "the same error should be written once, was written " .. count .. " times")
