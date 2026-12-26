package.path = "Mods/PoppyCheats/scripts/?.lua;" .. package.path

local listeners = {}
local registry = { actors = {} }
function registry.GetAll()
    if registry.fail then error("registry failure") end
    return registry.actors
end
function registry.OnNewActor(callback)
    listeners[#listeners + 1] = callback
    for _, actor in ipairs(registry.actors) do callback(actor) end
    return true
end
function registry.AddActor(actor)
    registry.actors[#registry.actors + 1] = actor
    for _, callback in ipairs(listeners) do callback(actor) end
end

package.preload["actor_registry"] = function()
    return registry
end

local assertions = 0
local function check(condition, message)
    assertions = assertions + 1
    if not condition then error("Assertion " .. assertions .. " failed: " .. message) end
end

local nextAddress = 100
local function makeActor(name, opts)
    opts = opts or {}
    nextAddress = nextAddress + 1
    local actor = {
        valid = opts.valid ~= false,
        address = nextAddress,
        name = name,
        collision = opts.collision ~= false,
        bHidden = opts.hidden == true,
        tick = opts.tick ~= false,
        location = opts.location or { X = 10, Y = 20, Z = 30 },
        failCollisionValue = nil,
        failHiddenValue = nil,
        failTickValue = nil,
        misplace = false,
    }
    function actor:IsValid() return self.valid end
    function actor:GetAddress() return self.address end
    function actor:GetFullName() return "BP_" .. self.name .. " /Game/Test." .. self.name end
    function actor:GetActorEnableCollision() return self.collision end
    function actor:SetActorEnableCollision(value)
        if self.failCollisionAll or self.failCollisionValue == value then error("simulated collision setter failure") end
        self.collision = value
    end
    function actor:SetActorHiddenInGame(value)
        if self.failHiddenValue == value then error("simulated visibility setter failure") end
        self.bHidden = value
    end
    function actor:IsActorTickEnabled() return self.tick end
    function actor:SetActorTickEnabled(value)
        if self.failTickValue == value then error("simulated tick setter failure") end
        self.tick = value
    end
    function actor:K2_GetActorLocation()
        return { X = self.location.X, Y = self.location.Y, Z = self.location.Z }
    end
    function actor:K2_SetActorLocation(target)
        if self.failMove then return false end
        if self.misplace then
            self.misplace = false
            self.location = { X = target.X + 5, Y = target.Y, Z = target.Z }
        else
            self.location = { X = target.X, Y = target.Y, Z = target.Z }
        end
        return true
    end
    return actor
end

local Enemies = require("enemies")
check(type(listeners[1]) == "function", "central actor spawn listener is registered")

check(Enemies.SetPacified(true) == true, "pacify can be armed before any enemy exists")
check(Enemies.SetAllHidden(true) == true, "hide can be armed before any enemy exists")
check(Enemies.SetAllFrozen(true) == true, "freeze can be armed before any enemy exists")

local door = makeActor("DoorController")
registry.actors = {}
registry.AddActor(door)
check(door.collision == true, "non-enemy collision is untouched")
check(door.bHidden == false, "non-enemy visibility is untouched")
check(door.tick == true, "non-enemy tick is untouched")

local enemy = makeActor("hUgGyWugGy")
registry.actors = {}
registry.AddActor(enemy)
check(enemy.collision == false, "case-insensitive enemy match is pacified")
check(enemy.bHidden == true, "armed hide applies to a newly spawned enemy")
check(enemy.tick == false, "armed freeze applies to a newly spawned enemy")

check(Enemies.SetPacified(false) == true, "pacify restores original collision")
check(enemy.collision == true, "collision original true is preserved")
check(Enemies.SetAllHidden(false) == true, "hide restores original visibility")
check(enemy.bHidden == false, "visibility original false is preserved")
check(Enemies.SetAllFrozen(false) == true, "freeze restores original tick")
check(enemy.tick == true, "tick original true is preserved")

local trigger = makeActor("HuggyTrigger")
registry.actors = {}
registry.AddActor(trigger)
check(trigger.collision == true, "known trigger helper is excluded from enemy matching")
check(trigger.bHidden == false, "excluded trigger is not hidden")
check(trigger.tick == true, "excluded trigger is not frozen")

local duplicate = makeActor("HuggyDuplicate", { collision = false, hidden = true, tick = false })
registry.actors = { duplicate, duplicate }
local count, scanOk = Enemies.Scan()
check(count == 1, "duplicate actor references are deduplicated")
check(scanOk == true, "successful scan reports success")
check(Enemies.SetPacified(true) == true, "pacify accepts actors with collision already disabled")
check(Enemies.SetPacified(false) == true, "pacify restores original false collision")
check(duplicate.collision == false, "original collision false remains false")
check(Enemies.SetAllHidden(true) == true, "hide accepts actors already hidden")
check(Enemies.SetAllHidden(false) == true, "hide restores original true visibility")
check(duplicate.bHidden == true, "original visibility true remains true")
check(Enemies.SetAllFrozen(true) == true, "freeze accepts actors already tick-disabled")
check(Enemies.SetAllFrozen(false) == true, "freeze restores original false tick")
check(duplicate.tick == false, "original tick false remains false")

check(Enemies.SetPacified("true") == false, "pacify rejects non-boolean input")
check(Enemies.SetAllHidden(1) == false, "hide rejects non-boolean input")
check(Enemies.SetAllFrozen(nil) == false, "freeze rejects nil input")

local invalid = makeActor("HuggyInvalid", { valid = false })
registry.actors = { invalid }
local invalidCount = Enemies.Scan()
check(invalidCount == 0, "invalid actor objects are ignored")

local a = makeActor("HuggyA")
local b = makeActor("HuggyB")
registry.actors = { a, b }
check(Enemies.SetPacified(true) == true, "multi-enemy pacify applies")
b.failCollisionValue = true
check(Enemies.SetPacified(false) == false, "partial collision restore reports failure")
check(a.collision == false, "successfully restored actor is re-pacified after partial failure")
check(b.collision == false, "failed actor remains tracked and suppressed")
b.failCollisionValue = nil
check(Enemies.SetPacified(false) == true, "collision restoration can be retried")
check(a.collision == true and b.collision == true, "retry restores both original collision states")

check(Enemies.SetAllHidden(true) == true, "multi-enemy hide applies")
b.failHiddenValue = false
check(Enemies.SetAllHidden(false) == false, "partial visibility restore reports failure")
check(a.bHidden == true, "successfully restored actor is re-hidden after partial failure")
b.failHiddenValue = nil
check(Enemies.SetAllHidden(false) == true, "visibility restoration can be retried")
check(a.bHidden == false and b.bHidden == false, "retry restores both original visibility states")

check(Enemies.SetAllFrozen(true) == true, "multi-enemy freeze applies")
b.failTickValue = true
check(Enemies.SetAllFrozen(false) == false, "partial tick restore reports failure")
check(a.tick == false, "successfully restored actor is re-frozen after partial failure")
b.failTickValue = nil
check(Enemies.SetAllFrozen(false) == true, "tick restoration can be retried")
check(a.tick == true and b.tick == true, "retry restores both original tick states")

local c = makeActor("HuggyC")
local d = makeActor("HuggyD")
registry.actors = { c, d }
d.failCollisionValue = false
check(Enemies.SetPacified(true) == false, "failed enable with successful rollback reports failure")
check(c.collision == true, "earlier actor is rolled back after later enable fails")
d.failCollisionValue = nil
check(Enemies.SetPacified(false) == true, "failed enable leaves no hidden pacify state")

local e = makeActor("HuggyE")
local f = makeActor("HuggyF")
registry.actors = { e, f }
f.failCollisionAll = true
-- Fail both the enable and rollback writes; the mod must keep the toggle armed.
check(Enemies.SetPacified(true) == true, "incomplete rollback keeps pacify toggle armed")
f.failCollisionAll = false
check(Enemies.SetPacified(false) == true, "incomplete rollback state can be restored later")
check(e.collision == true and f.collision == true, "later retry restores both actors")

local player = makeActor("Player", { location = { X = 0, Y = 0, Z = 0 } })
local mover = makeActor("HuggyMover")
registry.actors = { mover }
local moved, moveOk = Enemies.TeleportEnemiesToPlayer(player)
check(moved == 1, "enemy teleport reports one successful actor")
check(moveOk == true, "enemy teleport reports complete success")
check(mover.location.X == 250 and mover.location.Y == 0 and mover.location.Z == 0, "enemy teleport uses deterministic offset")

mover.location = { X = 10, Y = 20, Z = 30 }
mover.misplace = true
local movedWrong, wrongOk = Enemies.TeleportEnemiesToPlayer(player)
check(movedWrong == 0 and wrongOk == false, "enemy teleport rejects a mismatched destination")
check(mover.location.X == 10 and mover.location.Y == 20 and mover.location.Z == 30, "mismatched enemy teleport rolls back")

registry.fail = true
check(Enemies.SetPacified(true) == false, "registry failure is not reported as successful pacification")
registry.fail = nil

print("[PoppyCheats tests] Passed " .. assertions .. " assertions")
