-- The PlayerModel panel: loading the creature and stepping through its animations.
local _, ns = ...
local Bench = ns.lib("probe-feature-bench")

local Log = ns.use("shared-utils-log")

-- e.g. 182 -> "DragonSpit"; "?" for an ID the catalogue does not know
local function AnimationName(id)
    return Bench._animationNames[id] or "?"
end

-- Plays an animation by ID on the PlayerModel and on every actor of the scene, whether or not the
-- model reported having it, and remembers it as the one on show.
function Bench.PickAnimation(id)
    local state, ui = Bench._state, Bench._ui
    state.animation = id
    local position = "нет в списке модели"
    for index, known in ipairs(state.anims) do
        if known == id then position = ("%d из %d"):format(index, #state.anims) end
    end
    ui.modelView:SetAnimation(id)
    for _, actor in ipairs(ui.stage.actors) do
        actor:SetAnimation(id, 0, 1, 0)
    end
    ui.animLabel:SetText(("анимация %d: %s  (%s)"):format(id, AnimationName(id), position))
end

-- Moves `delta` places along the model's own list of animations, from the one on show.
function Bench._StepAnimation(delta)
    local state = Bench._state
    local count = #state.anims
    if count == 0 then return end
    local current = 1
    for index, known in ipairs(state.anims) do
        if known == state.animation then current = index end
    end
    Bench.PickAnimation(state.anims[((current - 1 + delta) % count) + 1])
end

local function ListAnimations()
    local state, maxID = Bench._state, Bench._config.maxAnimID
    local list = Bench._ui.modelView:ListAnimations(maxID)
    Log.Write("== Анимации модели (PlayerModel:HasAnimation, id 0..%s) ==", maxID)
    local row = {}
    for _, id in ipairs(list) do
        row[#row + 1] = id .. ":" .. AnimationName(id)
        if #row == 8 then
            Log.Write("  %s", table.concat(row, "  "))
            row = {}
        end
    end
    if #row > 0 then Log.Write("  %s", table.concat(row, "  ")) end
    Log.Write("  всего анимаций: %s", #list)
    state.anims = list
    Bench._store.anims = list
    if #list > 0 then Bench.PickAnimation(list[1]) end
end

function Bench._LoadModel()
    local config = Bench._config
    Log.Write("== PlayerModel ==")
    Bench._ui.modelView:Load({ { "SetDisplayInfo", config.displayID }, { "SetCreature", config.npcID } }, {
        onAttempt = function(method, argument, ok, err)
            Log.Write(
                "  PlayerModel:%s(%s): вызов %s %s",
                method,
                argument,
                ok and "прошёл" or "упал",
                ok and "" or err
            )
        end,
        onTimeout = function(method)
            Log.Write("  %s: за 4 с модель не появилась", method)
        end,
        onDone = Log.Guard("загрузка PlayerModel", function(result)
            if not result then
                Log.Write(
                    "  ИТОГ PlayerModel: модель НЕ загрузилась ни по номеру модели, ни по NPC"
                )
                return
            end
            Log.Write(
                "  ИТОГ PlayerModel: загружено через %s за %.2f с, файл модели %s, номер модели %s, событие загрузки %s",
                result.method,
                result.waited,
                result.fileID,
                result.displayID,
                result.loadedEvent
            )
            if result.method == "SetCreature" and result.displayID ~= config.displayID then
                Log.Write(
                    "  ! номер модели не %s: возможно, клиент подставил чужую модель",
                    config.displayID
                )
            end
            ListAnimations()
        end),
    })
end
