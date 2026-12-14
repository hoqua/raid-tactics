-- Scenario for the mock client: the tour shows every picture of the shipped guide, takes a
-- screenshot of each and ends by asking for the /reload that saves the journal in the game.
local Player = Mock.ns.use("tactics-feature-player")

Mock.itemIcons[16309], Mock.itemIcons[13457] = 133345, 134787
Mock.Slash("/tactour")
local stops = Player.Stops()
Mock.Expect(#stops > 12 and stops[1].name == "Onyxia: Prep", "the tour starts at the preparation list")
Mock.ExpectLine(("== тур: картинок %d, на каждой снимок экрана =="):format(#stops))
-- a second run while one is going changes nothing
Mock.Slash("/tactour")
-- each stop settles, is shown again and shot early in its cast, then the tour moves on
local PER_STOP = Player.SETTLE_SECONDS + Player.ARRIVE_SECONDS + 0.3 + 1.1
Mock.Advance(#stops * PER_STOP + 3)
Mock.Expect(Mock.screenshots == #stops, "a screenshot for each picture: " .. Mock.screenshots .. " of " .. #stops)
Mock.ExpectLine(("снимок %d: %s"):format(#stops, stops[#stops].name))
Mock.ExpectLine(
    ("== тур закончен: картинок %d, снимков сохранено %d =="):format(#stops, #stops)
)
Mock.Expect(Mock.printed[#Mock.printed]:find("/reload", 1, true), "the tour ends by asking for a /reload")
Mock.ExpectLine("модель 8711 (guard): загружена true")
Mock.ExpectLine("модель 200964 (egg): загружена true, файл 200964")
Mock.ExpectNoFailures()

-- a client that saves no screenshot: the tour says which and counts none saved
Mock.screenshotsFail = true
Mock.Slash("/tactour")
Mock.Advance(#stops * PER_STOP + 3)
Mock.ExpectLine("! снимок не сохранился: " .. stops[1].name)
Mock.ExpectLine(
    ("== тур закончен: картинок %d, снимков сохранено 0 =="):format(#stops)
)
