-- From a guide's yards to what the screen and the 3D scene are measured in.
local _, ns = ...
local Guide = ns.lib("tactics-domain-guide")

-- For a view of viewWidth x viewHeight pixels showing the arena: pixels per yard, and how many
-- times the whole map must be magnified so that its width matches (the map view's zoom).
function Guide.Scale(arena, viewWidth, viewHeight)
    local pixelsPerYard = math.min(viewWidth, viewHeight) / (2 * arena.radius)
    return pixelsPerYard, arena.mapWidth * pixelsPerYard / viewWidth
end

-- A place and facing of the guide in the scene's own terms: scene x, scene y and yaw in radians.
-- With the camera looking straight down at yaw 0 the scene's x runs north and its y west, as world
-- coordinates do, and a model at yaw 0 faces north.
function Guide.ToStage(x, y, facing, yardsPerUnit)
    return y / yardsPerUnit, -x / yardsPerUnit, -math.rad(facing)
end
