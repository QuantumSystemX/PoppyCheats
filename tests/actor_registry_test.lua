package.path = "Mods/PoppyCheats/scripts/?.lua;" .. package.path

local gameThread = false
local queue = {}
local actorCallback
local allActors = {}
local failFindAll = false
local failQueue = false
local function runOnGameThread(callback)
    local previous = gameThread
    gameThread = true
    local ok, err = pcall(callback)
    gameThread = previous
    if not ok then error(err) end
end

ExecuteInGameThread = function(callback)
    if failQueue then error("simulated game-thread queue failure") end
    queue[#queue + 1] = callback
end

local function flushQueue()
    while #queue > 0 do
        local callback = table.remove(queue, 1)
        runOnGameThread(callback)
    end
end

NotifyOnNewObject = function(className, callback)
    assert(className == "/Script/Engine.Actor")
    actorCallback = callback
end

FindAllOf = function(className)
    assert(gameThread, "FindAllOf must run on the game thread in this test")
    assert(className == "Actor")
    if failFindAll then error("simulated global scan failure") end
    return allActors
end

StaticFindObject = function(path)
    assert(gameThread, "StaticFindObject must run on the game thread in this test")
    return {
        IsValid = function() return true end,
        path = path,
    }
end

local assertions = 0
local function check(condition, message)
    assertions = assertions + 1
    if not condition then error("Assertion " .. assertions .. " failed: " .. message) end
end

local nextAddress = 900
local function makeActor(name)
    nextAddress = nextAddress + 1
    local actor = { valid = true, address = nextAddress, name = name }
    function actor:IsValid()
        assert(gameThread, "IsValid must run on the game thread")
        return self.valid
    end
    function actor:GetAddress()
        assert(gameThread, "GetAddress must run on the game thread")
        return self.address
    end
    function actor:IsA(class)
        assert(gameThread, "IsA must run on the game thread")
        return true
    end
    return actor
end

local Registry = require("actor_registry")
check(type(actorCallback) == "function", "Actor notification is registered")
check(Registry.IsLiveTrackingAvailable() == true, "live tracking reports available")
check(Registry.IsSnapshotReady() == false, "initial snapshot is deferred")
check(#queue == 1, "initial snapshot is queued rather than executed during require")

local listenerCalls = {}
check(Registry.OnNewActor(function(actor) listenerCalls[#listenerCalls + 1] = actor end) == true,
    "new actor listener registers")
check(#queue == 1, "no replay is queued when the actor cache is empty")

local first = makeActor("First")
allActors = { first }
actorCallback(first)
check(#queue == 2, "new object callback only queues game-thread work")
check(#listenerCalls == 0, "new object callback does not touch UObject before queue flush")

flushQueue()
check(Registry.IsSnapshotReady() == true, "initial snapshot becomes ready after queued scan")
check(#listenerCalls == 1, "listener sees actor from initial snapshot once")
runOnGameThread(function()
    local actors = Registry.GetAll()
    check(#actors == 1 and actors[1] == first, "cached actor snapshot returns the discovered actor")
end)

local second = makeActor("Second")
actorCallback(second)
check(#listenerCalls == 1, "spawn callback defers listener execution")
flushQueue()
check(#listenerCalls == 2 and listenerCalls[2] == second, "spawned actor is delivered to listener")
runOnGameThread(function()
    local actors = Registry.GetAll()
    check(#actors == 2, "live actor notification updates cached snapshot")
end)

local beforeRefresh = #listenerCalls
runOnGameThread(function()
    check(Registry.Refresh() == true, "manual refresh succeeds")
end)
check(#listenerCalls == beforeRefresh, "refresh does not rerun spawn listeners for cached actors")

local lateListenerCalls = 0
Registry.OnNewActor(function() lateListenerCalls = lateListenerCalls + 1 end)
check(#queue == 1, "late listener replay is queued")
flushQueue()
check(lateListenerCalls == 2, "late listener receives pre-existing actors")

local invalid = makeActor("Invalid")
invalid.valid = false
allActors = { first, second, invalid }
runOnGameThread(function()
    check(Registry.Refresh() == true, "refresh accepts mixed valid and invalid objects")
    local actors = Registry.GetAll()
    check(#actors == 2, "invalid actor references are excluded")
end)

failFindAll = true
runOnGameThread(function()
    check(Registry.Refresh() == false, "global scan failure is reported")
end)
failFindAll = false

failQueue = true
actorCallback(makeActor("QueueFailure"))
check(Registry.IsLiveTrackingAvailable() == false, "live tracking disables itself after queue failure")
failQueue = false
runOnGameThread(function()
    check(Registry.Refresh() == true, "manual refresh recovers after queue failure")
end)

print("[PoppyCheats tests] Passed " .. assertions .. " assertions")
