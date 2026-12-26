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

local function collectEnemies()
    local result, seen = {}, {}
    -- Filter the cached Actor snapshot by Pawn inheritance; no global object scan per click.
    local actors, scanOk = Registry.GetOfClass("Pawn")
    if not scanOk then
        print("[PoppyCheats] Enemy enumeration failed: Pawn class lookup unavailable\n")
        return result, false
    end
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
            if not ok or original == nil then
                print("[PoppyCheats] Cannot capture enemy collision state\n")
                return false
            end
            tracked[key] = { actor = actor, collision = original == true }
        end
        return setCollision(actor, false)
    end
    local saved = tracked[key]
    if not saved then return true end
    if setCollision(actor, saved.collision) then tracked[key] = nil; return true end
    return false
end

function M.SetHiddenActor(actor, value)
    if not valid(actor) then return false end
    local key = actorKey(actor)
    if value then
        if visibilitySaved[key] == nil then
            local ok, original = pcall(function() return actor.bHidden end)
            if not ok or original == nil then return false end
            visibilitySaved[key] = { actor = actor, hidden = original == true }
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
    if not valid(actor) then return false end
    local key = actorKey(actor)
    if value then
        if tickSaved[key] == nil then
            local ok, original = pcall(function() return actor:IsActorTickEnabled() end)
            if not ok or original == nil then return false end
            tickSaved[key] = { actor = actor, tick = original == true }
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
    local requested, previous = value == true, enabled
    if requested then
        local actors, scanOk = collectEnemies()
        if not scanOk or #actors == 0 then
            print("[PoppyCheats] Pacify not applied: no enemy candidates or enumeration failure\n")
            return false
        end
        local previouslyTracked = {}
        for key in pairs(tracked) do previouslyTracked[key] = true end
        enabled = true
        local success = true
        for _, actor in ipairs(actors) do
            if not setActor(actor, true) then success = false end
        end
        if not success then
            enabled = previous
            -- Roll back only entries created by this call; preserve earlier active pacification.
            for key, saved in pairs(tracked) do
                if not previouslyTracked[key] then
                    if not valid(saved.actor) then
                        tracked[key] = nil
                    elseif setCollision(saved.actor, saved.collision) then
                        tracked[key] = nil
                    end
                end
            end
        end
        return success
    end

    local success = true
    for key, saved in pairs(tracked) do
        if not valid(saved.actor) then
            tracked[key] = nil
        elseif setCollision(saved.actor, saved.collision) then
            tracked[key] = nil
        else
            success = false
        end
    end
    if success then
        enabled = false
    else
        enabled = true
        local actors = collectEnemies()
        for _, actor in ipairs(actors) do setActor(actor, true) end
    end
    return success
end

function M.SetAllHidden(value)
    local requested, previous = value == true, hidden
    if not requested then
        local success = true
        for key, saved in pairs(visibilitySaved) do
            if not valid(saved.actor) then
                visibilitySaved[key] = nil
            elseif not M.SetHiddenActor(saved.actor, false) then
                success = false
            end
        end
        if success then hidden = false else hidden = true end
        return success
    end
    local actors = collectEnemies()
    if #actors == 0 then return false end
    local success = true
    for _, actor in ipairs(actors) do
        if not M.SetHiddenActor(actor, true) then success = false end
    end
    if success then hidden = true
    else
        for _, actor in ipairs(actors) do M.SetHiddenActor(actor, previous) end
    end
    return success
end

function M.SetAllFrozen(value)
    local requested, previous = value == true, frozen
    if not requested then
        local success = true
        for key, saved in pairs(tickSaved) do
            if not valid(saved.actor) then
                tickSaved[key] = nil
            elseif not M.SetFrozenActor(saved.actor, false) then
                success = false
            end
        end
        if success then frozen = false else frozen = true end
        return success
    end
    local actors = collectEnemies()
    if #actors == 0 then return false end
    local success = true
    for _, actor in ipairs(actors) do
        if not M.SetFrozenActor(actor, true) then success = false end
    end
    if success then frozen = true
    else
        for _, actor in ipairs(actors) do M.SetFrozenActor(actor, previous) end
    end
    return success
end

function M.TeleportEnemiesToPlayer(pawn)
    if not valid(pawn) then
        print("[PoppyCheats] Enemy teleport skipped: player pawn unavailable\n")
        return 0
    end
    local ok, playerLocation = pcall(function() return pawn:K2_GetActorLocation() end)
    if not ok or not playerLocation or not finite(playerLocation.X) or not finite(playerLocation.Y) or not finite(playerLocation.Z)
        or math.abs(playerLocation.X) > 10000000 or math.abs(playerLocation.Y) > 10000000 or math.abs(playerLocation.Z) > 10000000 then
        print("[PoppyCheats] Enemy teleport skipped: player location is outside safe engine range\n")
        return 0
    end
    local actors = collectEnemies()
    local moved = 0
    for index, actor in ipairs(actors) do
        local target = { X = playerLocation.X + 250.0 + ((index - 1) % 4) * 100.0,
            Y = playerLocation.Y + math.floor((index - 1) / 4) * 100.0, Z = playerLocation.Z }
        if finite(target.X) and finite(target.Y) and finite(target.Z)
            and math.abs(target.X) <= 10000000 and math.abs(target.Y) <= 10000000 and math.abs(target.Z) <= 10000000 then
            local moveOk, result = pcall(function() return actor:K2_SetActorLocation(target, false, {}, true) end)
            if moveOk and result == true then moved = moved + 1 end
        end
    end
    print("[PoppyCheats] Enemy teleport successes: " .. tostring(moved) .. " / " .. tostring(#actors) .. "\n")
    return moved
end

local function applyActiveEnemyFlags(actor)
    if not isEnemy(actor) then return end
    if enabled then setActor(actor, true) end
    if hidden then M.SetHiddenActor(actor, true) end
    if frozen then M.SetFrozenActor(actor, true) end
end

if type(NotifyOnNewObject) == "function" then
    local ok, err = pcall(function()
        -- NotifyOnNewObject includes subclasses, so Pawn also covers Character.
        NotifyOnNewObject("/Script/Engine.Pawn", function(actor)
            -- Object construction callbacks are not assumed to be on the game thread.
            ExecuteInGameThread(function() applyActiveEnemyFlags(actor) end)
        end)
    end)
    if not ok then print("[PoppyCheats] Enemy spawn notification unavailable: " .. tostring(err) .. "\n") end
end

return M
