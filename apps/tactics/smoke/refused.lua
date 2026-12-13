-- Scenario for the mock client: a client that refuses the uncertain calls. The player must say so in
-- the journal and keep working with what it has.
local function Journal()
    return table.concat(DontWipeDB.log or {}, "\n")
end

local function ExpectLine(text)
    Mock.Expect(Journal():find(text, 1, true) ~= nil, "journal has no line with: " .. text .. "\n" .. Journal())
end

Mock.missingTiles = true
-- a spell of the guide that this client does not have
Mock.spells[18500] = false
-- and the item call, never yet seen in the game, raises
C_Item.GetItemIconByID = function()
    error("GetItemIconByID refused", 0)
end

Mock.Slash("/tactics")
Mock.Click("PHASE 1")
ExpectLine("! карты OnyxiasLair в клиенте нет (тайлов 0), арена без пола")
Mock.Click(">")
Mock.Click(">")
Mock.Advance(3)
ExpectLine("шаг 3 из сцены 1 показан")

ExpectLine("! клиент не знает заклинания 18500")
ExpectLine("! иконки предмета 16309 клиент не дал: GetItemIconByID refused")
local abilities = {}
for _, button in ipairs(Mock.Widgets("Button")) do
    if button.selected and button.shown then abilities[#abilities + 1] = button end
end
Mock.Expect(
    #abilities == 4 and abilities[2].icon.texture == "Interface\\Icons\\INV_Misc_QuestionMark",
    "an unknown spell keeps its place, under a question mark"
)
-- its turn comes without a card and without an error
Mock.Advance(2)
Mock.Expect(abilities[2].selected.shown, "the unknown spell should take its turn")
local told = select(2, Journal():gsub("клиент не знает заклинания 18500", ""))
Mock.Expect(told == 1, "an unknown spell is journalled once, was " .. told .. " times")
local card
for _, frame in ipairs(Mock.Widgets("Frame")) do
    if frame.width == 300 and frame.height == 160 then card = frame end
end
Mock.Expect(card ~= nil and card.shown == false, "there is no card for a spell the client does not know")
for _, line in ipairs(DontWipeDB.log) do
    Mock.Expect(not line:find("кадр плеера", 1, true), "the unknown spell broke a frame: " .. line)
end

-- an error under the frame script reaches the journal, once
Mock.Widgets("ModelSceneActor")[1].SetYaw = function()
    error("yaw refused")
end
Mock.Click("<")
Mock.Advance(1)
ExpectLine("! кадр плеера: ")
local count = select(2, Journal():gsub("yaw refused", ""))
Mock.Expect(count == 1, "the same error should be written once, was written " .. count .. " times")
