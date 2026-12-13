-- Module registry: the first file of every built addon.
-- Libs find each other through it and never through globals, so the build can order them
-- and lint can check who uses whom.
local _, ns = ...

local libs = {}

-- The lib's own table. Every file of a lib calls this with the lib's project name.
function ns.lib(name)
    local lib = libs[name]
    if not lib then
        lib = {}
        libs[name] = lib
    end
    return lib
end

-- Another lib's table. The build finds these calls and loads the named lib first.
function ns.use(name)
    local lib = libs[name]
    if not lib then
        error(("lib '%s' is not loaded: no such lib, or it is used at file scope before its turn"):format(name), 2)
    end
    return lib
end
