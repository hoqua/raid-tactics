-- The guide format: what a boss guide may contain (Guide.Load), what a step looks like and how one
-- step becomes the next (Guide.Picture, Guide.Blend), and the arithmetic between a guide's yards and
-- the screen (Guide.Scale, Guide.ToStage). Plain Lua: no client API, tested outside the game.
local _, ns = ...
local Guide = ns.lib("tactics-domain-guide")

-- The guides the addon ships, raw: pass each through Guide.Load.
function Guide.Shipped()
    return Guide._shipped
end
