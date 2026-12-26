local M = {}
local Registry = require("actor_registry")
local tracked = {}
local enabled, hidden, frozen = false, false, false
local visibilitySaved, tickSaved = {}, {}
local ENEMY_NAMES = { "huggy", "wuggy" }
local IGNORE_NAMES = { "trigger", "volume", "sequence", "track", "light", "scare", "reveal", "cine", "cutscene", "timeline", "spline", "door" }

local function valid(obj)
    if obj == nil then return false end
    local ok, result = pcall(function() return obj:IsValid() end)
    return ok and result == true
end

local function finite(value)
    return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end

local function actorKey(actor)
    local ok, address = pcall(function() return actor:GetAddress() end)
    if ok and address ~= nil then return tostring(address) end
    return tostring(actor)
end

local function fullName(obj)
    local ok, name = pcall(function() return obj:GetFullName() end)
    return ok and tostring(name) or ""
end

local function containsAny(value, list)
    for _, word in ipairs(list) do
        if string.find(value, word, 1, true) then return true end
    end
    return false
end

local function isEnemy(obj)
    if not valid(obj) then return false end
    local name = string.lower(fullName(obj))
    return name ~= "" and not containsAny(name, IGNORE_NAMES) and containsAny(name, ENEMY_NAMES)
end

-- Search all cached Actors, not only Pawn subclasses: some game enemies may be
-- implemented as plain AActor-derived objects.
local function collectEnemies()
    local ok, actors = pcall(function() return Registry.GetAll() end)
    if not ok or type(actors) ~= "table" then
        print("[PoppyCheats] Enemy enumeration failed: actor registry unavailable\n")
        return {}, false
    end
    local result, seen = {}, {}
    for _, actor in pairs(actors) do
        if isEnemy(actor) then
            local key = actorKey(actor)
            if not seen[key] then
                seen[key] = true
                result[#result + 1] = actor
            end
        end
    end
    return result, true
end

local function setCollision(actor, value)
    if not valid(actor) then return false end
    local ok, err = pcall(function()
        actor:SetActorEnableCollision(value)
        if actor:GetActorEnableCollision() ~= value then error("collision state did not change") end
    end)
    if not ok then print("[PoppyCheats] Enemy collision error: " .. tostring(err) .. "\n") end
    return ok
end

local function setActor(actor, state)
    if not valid(actor) then return false end
    local key = actorKey(actor)
    if state then
        if not tracked[key] then
            local ok, original = pcall(function() return actor:GetActorEnableCollision() end)
            if not ok or type(original) ~= "boolean" then
                print("[PoppyCheats] Cannot capture enemy collision state\n")
                return false
            end
            tracked[key] = { actor = actor, collision = original }
        end
        return setCollision(actor, false)
    end
    local saved = tracked[key]
    if not saved then return true end
    if setCollision(actor, saved.collision) then tracked[key] = nil; return true end
    return false
end

local function rollbackNewEntries(savedBefore, store, restore)
    local complete = true
    for key, saved in pairs(store) do
        if not savedBefore[key] then
            if not valid(saved.actor) then
                store[key] = nil
            elseif restore(saved.actor, false) then
                -- The restore helper removes its saved entry on success.
            else
                complete = false
            end
        end
    end
    return complete
end

function M.SetHiddenActor(actor, value)
    if not valid(actor) or type(value) ~= "boolean" then return false end
    local key = actorKey(actor)
    if value then
        if visibilitySaved[key] == nil then
            local ok, original = pcall(function() return actor.bHidden end)
            if not ok or type(original) ~= "boolean" then return false end
            visibilitySaved[key] = { actor = actor, hidden = original }
        end
        local ok = pcall(function()
            actor:SetActorHiddenInGame(true)
            if actor.bHidden ~= true then error("hidden state did not change") end
        end)
        return ok
    end
    local saved = visibilitySaved[key]
    if saved == nil then return true end
    local ok = pcall(function()
        actor:SetActorHiddenInGame(saved.hidden)
        if actor.bHidden ~= saved.hidden then error("visibility state did not restore") end
    end)
    if ok then visibilitySaved[key] = nil end
    return ok
end

function M.SetFrozenActor(actor, value)
    if not valid(actor) or type(value) ~= "boolean" then return false end
    local key = actorKey(actor)
    if value then
        if tickSaved[key] == nil then
            local ok, original = pcall(function() return actor:IsActorTickEnabled() end)
            if not ok or type(original) ~= "boolean" then return false end
            tickSaved[key] = { actor = actor, tick = original }
        end
        return pcall(function()
            actor:SetActorTickEnabled(false)
            if actor:IsActorTickEnabled() ~= false then error("tick disable did not apply") end
        end)
    end
    local saved = tickSaved[key]
    if saved == nil then return true end
    local ok = pcall(function()
        actor:SetActorTickEnabled(saved.tick)
        if actor:IsActorTickEnabled() ~= saved.tick then error("tick state did not restore") end
    end)
    if ok then tickSaved[key] = nil end
    return ok
end

function M.Scan()
    local actors, scanOk = collectEnemies()
    local success = scanOk
    for _, actor in ipairs(actors) do
        if enabled and not setActor(actor, true) then success = false end
        if hidden and not M.SetHiddenActor(actor, true) then success = false end
        if frozen and not M.SetFrozenActor(actor, true) then success = false end
        print("[PoppyCheats] Enemy candidate: " .. fullName(actor) .. "\n")
    end
    print(string.format("[PoppyCheats] Enemy scan complete. Matches: %d\n", #actors))
    return #actors, success
end

function M.SetPacified(value)
    if type(value) ~= "boolean" then return false end
    local requested = value == true
    if requested then
        local previous = enabled
        local actors, scanOk = collectEnemies()
        if not scanOk then return false end
        local previouslyTracked = {}
        for key in pairs(tracked) do previouslyTracked[key] = true end
        enabled = true -- Arm the feature even if the enemy has not spawned yet.
        local success = true
        for _, actor in ipairs(actors) do
            if not setActor(actor, true) then success = false end
        end
        if not success then
            local rollbackComplete = rollbackNewEntries(previouslyTracked, tracked, function(actor, state)
                return setActor(actor, state)
            end)
            if rollbackComplete then enabled = previous else enabled = true end
            if not rollbackComplete then
                print("[PoppyCheats] Pacify partially applied; retained tracking and kept the toggle armed.\n")
                return true
            end
        end
        return success
    end

    local snapshot = {}
    for key, saved in pairs(tracked) do snapshot[#snapshot + 1] = { key = key, actor = saved.actor } end
    local restored = {}
    local success = true
    for _, item in ipairs(snapshot) do
        if not valid(item.actor) then
            tracked[item.key] = nil
        elseif setActor(item.actor, false) then
            restored[#restored + 1] = item.actor
        else
            success = false
        end
    end
    if success then
        enabled = false
        return true
    end
    -- Reapply the effect to actors already restored so the global state remains coherent.
    for _, actor in ipairs(restored) do
        if not setActor(actor, true) then
            print("[PoppyCheats] Warning: could not reapply collision suppression during rollback\n")
        end
    end
    enabled = true
    return false
end

function M.SetAllHidden(value)
    if type(value) ~= "boolean" then return false end
    if value ~= true then
        local snapshot = {}
        for key, saved in pairs(visibilitySaved) do snapshot[#snapshot + 1] = { key = key, actor = saved.actor } end
        local restored, success = {}, true
        for _, item in ipairs(snapshot) do
            if not valid(item.actor) then
                visibilitySaved[item.key] = nil
            elseif M.SetHiddenActor(item.actor, false) then
                restored[#restored + 1] = item.actor
            else
                success = false
            end
        end
        if success then hidden = false; return true end
        for _, actor in ipairs(restored) do
            if not M.SetHiddenActor(actor, true) then
                print("[PoppyCheats] Warning: could not re-hide actor during visibility rollback\n")
            end
        end
        hidden = true
        return false
    end

    local actors, scanOk = collectEnemies()
    if not scanOk then return false end
    local previous = hidden
    local before = {}
    for key in pairs(visibilitySaved) do before[key] = true end
    hidden = true -- Arm for actors that spawn after this action.
    local success = true
    for _, actor in ipairs(actors) do
        if not M.SetHiddenActor(actor, true) then success = false end
    end
    if success then return true end
    local rollbackComplete = rollbackNewEntries(before, visibilitySaved, function(actor, state)
        return M.SetHiddenActor(actor, state)
    end)
    if rollbackComplete then hidden = previous else hidden = true end
    if not rollbackComplete then
        print("[PoppyCheats] Visibility partially applied; retained tracking and kept the toggle armed.\n")
        return true
    end
    return false
end

function M.SetAllFrozen(value)
    if type(value) ~= "boolean" then return false end
    if value ~= true then
        local snapshot = {}
        for key, saved in pairs(tickSaved) do snapshot[#snapshot + 1] = { key = key, actor = saved.actor } end
        local restored, success = {}, true
        for _, item in ipairs(snapshot) do
            if not valid(item.actor) then
                tickSaved[item.key] = nil
            elseif M.SetFrozenActor(item.actor, false) then
                restored[#restored + 1] = item.actor
            else
                success = false
            end
        end
        if success then frozen = false; return true end
        for _, actor in ipairs(restored) do
            if not M.SetFrozenActor(actor, true) then
                print("[PoppyCheats] Warning: could not re-freeze actor during tick rollback\n")
            end
        end
        frozen = true
        return false
    end

    local actors, scanOk = collectEnemies()
    if not scanOk then return false end
    local previous = frozen
    local before = {}
    for key in pairs(tickSaved) do before[key] = true end
    frozen = true -- Arm for actors that spawn after this action.
    local success = true
    for _, actor in ipairs(actors) do
        if not M.SetFrozenActor(actor, true) then success = false end
    end
    if success then return true end
    local rollbackComplete = rollbackNewEntries(before, tickSaved, function(actor, state)
        return M.SetFrozenActor(actor, state)
    end)
    if rollbackComplete then frozen = previous else frozen = true end
    if not rollbackComplete then
        print("[PoppyCheats] Freeze partially applied; retained tracking and kept the toggle armed.\n")
        return true
    end
    return false
end

function M.TeleportEnemiesToPlayer(pawn)
    if not valid(pawn) then
        print("[PoppyCheats] Enemy teleport skipped: player pawn unavailable\n")
        return 0, false
    end
    local ok, playerLocation = pcall(function() return pawn:K2_GetActorLocation() end)
    if not ok or not playerLocation or not finite(playerLocation.X) or not finite(playerLocation.Y) or not finite(playerLocation.Z)
        or math.abs(playerLocation.X) > 10000000 or math.abs(playerLocation.Y) > 10000000 or math.abs(playerLocation.Z) > 10000000 then
        print("[PoppyCheats] Enemy teleport skipped: player location is outside safe engine range\n")
        return 0, false
    end
    local actors, scanOk = collectEnemies()
    if not scanOk then return 0, false end
    local moved, failed = 0, 0
    for index, actor in ipairs(actors) do
        local originalOk, original = pcall(function() return actor:K2_GetActorLocation() end)
        local target = { X = playerLocation.X + 250.0 + ((index - 1) % 4) * 100.0,
            Y = playerLocation.Y + math.floor((index - 1) / 4) * 100.0, Z = playerLocation.Z }
        local targetValid = finite(target.X) and finite(target.Y) and finite(target.Z)
            and math.abs(target.X) <= 10000000 and math.abs(target.Y) <= 10000000 and math.abs(target.Z) <= 10000000
        local success = false
        if originalOk and original and finite(original.X) and finite(original.Y) and finite(original.Z) and targetValid then
            local moveOk, result = pcall(function() return actor:K2_SetActorLocation(target, false, {}, true) end)
            if moveOk and result == true then
                local readOk, actual = pcall(function() return actor:K2_GetActorLocation() end)
                success = readOk and actual and finite(actual.X) and finite(actual.Y) and finite(actual.Z)
                    and math.abs(actual.X - target.X) <= 1.0 and math.abs(actual.Y - target.Y) <= 1.0
                    and math.abs(actual.Z - target.Z) <= 1.0
            end
            if not success and valid(actor) then
                local rollbackOk = pcall(function()
                    local restored = actor:K2_SetActorLocation(original, false, {}, true)
                    if restored ~= true then error("enemy teleport rollback setter failed") end
                    local actual = actor:K2_GetActorLocation()
                    if not actual or not finite(actual.X) or not finite(actual.Y) or not finite(actual.Z)
                        or math.abs(actual.X - original.X) > 1.0 or math.abs(actual.Y - original.Y) > 1.0
                        or math.abs(actual.Z - original.Z) > 1.0 then error("enemy teleport rollback was not confirmed") end
                end)
                if not rollbackOk then
                    print("[PoppyCheats] Enemy teleport rollback failed for " .. fullName(actor) .. "\n")
                end
            end
        end
        if success then moved = moved + 1 else failed = failed + 1 end
    end
    print("[PoppyCheats] Enemy teleport successes: " .. tostring(moved) .. " / " .. tostring(#actors)
        .. " (failed " .. tostring(failed) .. ")\n")
    return moved, failed == 0
end

local function applyActiveEnemyFlags(actor)
    if not isEnemy(actor) then return end
    local failures = {}
    if enabled and not setActor(actor, true) then failures[#failures + 1] = "collision" end
    if hidden and not M.SetHiddenActor(actor, true) then failures[#failures + 1] = "visibility" end
    if frozen and not M.SetFrozenActor(actor, true) then failures[#failures + 1] = "tick" end
    if #failures > 0 then
        print("[PoppyCheats] Could not apply active flags to " .. fullName(actor)
            .. ": " .. table.concat(failures, ", ") .. "\n")
    end
end

if type(NotifyOnNewObject) == "function" then
    local ok, err = pcall(function()
        -- Listen for all AActor subclasses; enemy implementations are not guaranteed to be Pawns.
        NotifyOnNewObject("/Script/Engine.Actor", function(actor)
            -- NotifyOnNewObject callback thread is not assumed to be the game thread.
            -- Perform name/validity checks and all UObject writes only in the queued callback.
            local queueOk, queueErr = pcall(function()
                ExecuteInGameThread(function()
                    local applyOk, applyErr = pcall(applyActiveEnemyFlags, actor)
                    if not applyOk then
                        print("[PoppyCheats] New enemy state application failed: " .. tostring(applyErr) .. "\n")
                    end
                end)
            end)
            if not queueOk then print("[PoppyCheats] Could not queue new enemy state: " .. tostring(queueErr) .. "\n") end
        end)
    end)
    if not ok then print("[PoppyCheats] Actor spawn notification unavailable: " .. tostring(err) .. "\n") end
end

return M
