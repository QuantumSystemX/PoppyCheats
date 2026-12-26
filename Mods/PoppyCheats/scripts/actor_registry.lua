local M = {}

local actors = {}
local classCache = {}
local newActorListeners = {}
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
    local key = actorKey(actor)
    local isNew = actors[key] == nil
    actors[key] = actor
    if isNew then
        for _, callback in ipairs(newActorListeners) do
            local callbackOk, callbackErr = pcall(callback, actor)
            if not callbackOk then
                print("[PoppyCheats] Actor registry listener failed: " .. tostring(callbackErr) .. "\n")
            end
        end
    end
    return true
end

local function getClass(className)
    if type(className) ~= "string" or className == "" then return nil end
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

-- Register first so actors spawned while the initial snapshot is collected are not missed.
if type(NotifyOnNewObject) == "function" and type(ExecuteInGameThread) == "function" then
    local notifyOk, notifyErr = pcall(function()
        NotifyOnNewObject("/Script/Engine.Actor", function(actor)
            -- NotifyOnNewObject does not guarantee callback thread affinity. Marshal
            -- all UObject access back onto the game thread before touching the actor.
            local queueOk, queueErr = pcall(function()
                ExecuteInGameThread(function()
                    local addOk, addErr = pcall(addActor, actor)
                    if not addOk then
                        print("[PoppyCheats] Actor registry notification failed: " .. tostring(addErr) .. "\n")
                    end
                end)
            end)
            if not queueOk then
                notificationsAvailable = false
                print("[PoppyCheats] Could not queue actor registry update; live tracking disabled: " .. tostring(queueErr) .. "\n")
            end
        end)
    end)
    if notifyOk then notificationsAvailable = true
    else print("[PoppyCheats] Actor registry notification failed: " .. tostring(notifyErr) .. "\n") end
else
    print("[PoppyCheats] Live actor tracking unavailable; use Refresh Actor Registry to update the snapshot.\n")
end

local snapshotReady = false
local function takeInitialSnapshot()
    local scanOk, initialActors = pcall(function() return FindAllOf("Actor") end)
    if scanOk and type(initialActors) == "table" then
        for _, actor in pairs(initialActors) do addActor(actor) end
        snapshotReady = true
    elseif scanOk then
        snapshotReady = true -- nil means no non-default Actor instances were found.
    else
        print("[PoppyCheats] Initial actor registry snapshot failed: " .. tostring(initialActors) .. "\n")
    end
end

-- FindAllOf scans the global UObject array and is documented as very slow.
-- Defer the initial snapshot so requiring the mod does not block the load path.
if type(ExecuteInGameThread) == "function" then
    local queued, queueErr = pcall(function() ExecuteInGameThread(takeInitialSnapshot) end)
    if not queued then
        print("[PoppyCheats] Could not queue initial actor snapshot; use Refresh Actor Registry: " .. tostring(queueErr) .. "\n")
    end
else
    print("[PoppyCheats] Initial actor snapshot deferred; ExecuteInGameThread unavailable. Use Refresh Actor Registry.\n")
end

function M.GetAll()
    -- FindAllOf walks the complete global UObject array and is documented as very
    -- slow. Never run it implicitly for every diagnostic when notifications work
    -- or when the user has chosen the manual-refresh fallback.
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
    if type(current) == "table" then
        for _, actor in pairs(current) do addActor(actor) end
    end
    snapshotReady = true
    return true
end

function M.OnNewActor(callback)
    if type(callback) ~= "function" then return false end
    local existing = {}
    for key, actor in pairs(actors) do existing[key] = actor end
    newActorListeners[#newActorListeners + 1] = callback
    if type(ExecuteInGameThread) == "function" and next(existing) ~= nil then
        local queued, queueErr = pcall(function()
            ExecuteInGameThread(function()
                for _, actor in pairs(existing) do
                    local callbackOk, callbackErr = pcall(callback, actor)
                    if not callbackOk then
                        print("[PoppyCheats] Actor registry replay listener failed: " .. tostring(callbackErr) .. "\n")
                    end
                end
            end)
        end)
        if not queued then print("[PoppyCheats] Could not queue actor registry listener replay: " .. tostring(queueErr) .. "\n") end
    end
    return true
end

function M.IsLiveTrackingAvailable()
    return notificationsAvailable
end

function M.IsSnapshotReady()
    return snapshotReady
end

return M
