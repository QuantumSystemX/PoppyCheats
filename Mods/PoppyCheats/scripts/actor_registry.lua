local M = {}

local actors = {}
local classCache = {}
local notificationsAvailable = false

local function valid(obj)
    if obj == nil then return false end
    local ok, result = pcall(function() return obj:IsValid() end)
    return ok and result == true
end

local function actorKey(actor)
    local ok, address = pcall(function() return actor:GetAddress() end)
    if ok and address ~= nil then return tostring(address) end
    return tostring(actor)
end

local function addActor(actor)
    if not valid(actor) then return false end
    actors[actorKey(actor)] = actor
    return true
end

local function getClass(className)
    if classCache[className] ~= nil and valid(classCache[className]) then
        return classCache[className]
    end
    local ok, class = pcall(function()
        return StaticFindObject("/Script/Engine." .. className)
    end)
    if ok and valid(class) then
        classCache[className] = class
        return class
    end
    classCache[className] = nil
    return nil
end

-- Register first so actors spawned while the initial snapshot is being collected are not missed.
if type(NotifyOnNewObject) == "function" then
    local notifyOk, notifyErr = pcall(function()
        NotifyOnNewObject("/Script/Engine.Actor", function(actor)
            -- UE4SS object-construction callbacks are not assumed to be on the game thread.
            pcall(function()
                ExecuteInGameThread(function() addActor(actor) end)
            end)
        end)
    end)
    if notifyOk then notificationsAvailable = true
    else print("[PoppyCheats] Actor registry notification failed: " .. tostring(notifyErr) .. "\n") end
else
    print("[PoppyCheats] NotifyOnNewObject unavailable; actor registry will use its initial snapshot only.\n")
end

local scanOk, initialActors = pcall(function() return FindAllOf("Actor") end)
if scanOk and type(initialActors) == "table" then
    for _, actor in pairs(initialActors) do addActor(actor) end
elseif not scanOk then
    print("[PoppyCheats] Initial actor registry snapshot failed: " .. tostring(initialActors) .. "\n")
end

function M.GetAll()
    if not notificationsAvailable then M.Refresh() end
    local result = {}
    for key, actor in pairs(actors) do
        if valid(actor) then
            result[#result + 1] = actor
        else
            actors[key] = nil
        end
    end
    return result
end

function M.GetOfClass(className)
    local class = getClass(className)
    if not valid(class) then
        print("[PoppyCheats] Actor registry class unavailable: " .. tostring(className) .. "\n")
        return {}, false
    end
    local result = {}
    for _, actor in ipairs(M.GetAll()) do
        local ok, matches = pcall(function() return actor:IsA(class) end)
        if ok and matches == true then result[#result + 1] = actor end
    end
    return result, true
end

function M.Refresh()
    local ok, current = pcall(function() return FindAllOf("Actor") end)
    if not ok then
        print("[PoppyCheats] Actor registry refresh failed: " .. tostring(current) .. "\n")
        return false
    end
    if current then
        for _, actor in pairs(current) do addActor(actor) end
    end
    return true
end

return M
