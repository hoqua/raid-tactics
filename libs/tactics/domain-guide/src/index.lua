-- The guide format: what a boss guide may contain (Guide.Load), what a step looks like and how one
-- step becomes the next (Guide.Picture, Guide.Room, Guide.Blend, Guide.Sweep), whom its lines are
-- for (Guide.ROLES, Guide.Advice), and the arithmetic between a guide's yards and the screen
-- (Guide.Scale, Guide.ToStage). Plain Lua: no client API, tested outside the game.
local _, ns = ...
local Guide = ns.lib("tactics-domain-guide")

-- The client's animation that a guide means where it gives none: Stand.
Guide.STAND = 0

-- The guides the addon ships, raw: pass each through Guide.Load.
function Guide.Shipped()
    return Guide._shipped
end
