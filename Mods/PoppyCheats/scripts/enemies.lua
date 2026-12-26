local M = {}
local tracked = {}
local enabled = false
local hidden = false
local frozen = false
local visibilitySaved = {}
local tickSaved = {}
local ENEMY_NAMES = { "Huggy", "Wuggy" }
local IGNORE_NAMES = { "Trigger", "Volume", "Sequence", "Track", "Light", "Scare", "Reveal", "Cine", "Cutscene", "Timeline", "Spline", "Door" }

local function containsAny(value, list)
    for _, word in ipairs(list) do
        if string.find(value, word, 1, true) then return true end
    end
    return false
end
local function fullName(obj)
    local ok, name = pcall(function() return obj:GetFullName() end)
    return ok and name or ""
end
local function isValid(obj)
    if not obj or not obj.IsValid then return false end
    local ok, result = pcall(function() return obj:IsValid() end)
    return ok and result == true
end

local function actorKey(actor)
    local ok, address = pcall(function() return actor:GetAddress() end)
    return ok and tostring(address) or tostring(actor)
end

local function isEnemy(obj)
    if not isValid(obj) then return false end
    local name = fullName(obj)
    return name ~= "" and not containsAny(name, IGNORE_NAMES) and containsAny(name, ENEMY_NAMES)
end

local function collectEnemies()
    local result, seen = {}, {}
    for _, className in ipairs({ "Pawn", "Character" }) do
        local ok, actors = pcall(function() return FindAllOf(className) end)
        if ok and actors then
            for _, actor in pairs(actors) do
                if isEnemy(actor) then
                    local addressOk, address = pcall(function() return actor:GetAddress() end)
                    local key = addressOk and tostring(address) or tostring(actor)
                    if not seen[key] then seen[key] = true; result[#result + 1] = actor end
                end
            end
        end
    end
    return result
end
local function setActor(actor, state)
    if not isValid(actor) then return false end
    local key = actorKey(actor)
    local ok, err = pcall(function()
        if state then
            if not tracked[key] then
                local collision = actor:GetActorEnableCollision()
                if collision == nil then error("cannot read enemy collision state") end
                tracked[key] = { actor = actor, collision = collision == true }
            end
            actor:SetActorEnableCollision(false)
        else
            local saved = tracked[key]
            if saved then
                actor:SetActorEnableCollision(saved.collision)
                tracked[key] = nil
            end
        end
    end)
    if not ok then print("[PoppyCheats] Enemy collision error: " .. tostring(err) .. "\n") end
    return ok
end

function M.Scan()
    local found, success = 0, true
    for _, actor in ipairs(collectEnemies()) do
        found = found + 1
        if enabled and not setActor(actor, true) then success = false end
        if hidden and not M.SetHiddenActor(actor, true) then success = false end
        if frozen and not M.SetFrozenActor(actor, true) then success = false end
        print("[PoppyCheats] Enemy candidate: " .. fullName(actor) .. "\n")
    end
    print(string.format("[PoppyCheats] Enemy scan complete. Matches: %d\n", found))
    return found, success
end
function M.SetPacified(value)
    local requested = value == true
    local previous = enabled
    enabled = requested
    local success = true
    if requested then
        local _, scanSuccess = M.Scan()
        success = scanSuccess
        if not success then
            enabled = previous
            for key, saved in pairs(tracked) do
                if not isValid(saved.actor) then
                    tracked[key] = nil
                else
                    local ok = pcall(function() saved.actor:SetActorEnableCollision(saved.collision) end)
                    if ok then tracked[key] = nil end
                end
            end
        end
    else
        for key, saved in pairs(tracked) do
            if not isValid(saved.actor) then
                tracked[key] = nil
            else
                local ok = pcall(function() saved.actor:SetActorEnableCollision(saved.collision) end)
                if ok then tracked[key] = nil else success = false end
            end
        end
        if not success then
            enabled = true
            for _, actor in ipairs(collectEnemies()) do setActor(actor, true) end
        end
    end
    return success
end

function M.SetHiddenActor(actor, value)
    if not isValid(actor) then return false end
    local key = actorKey(actor)
    local ok, err = pcall(function()
        if value then
            if visibilitySaved[key] == nil then
                local original = actor:IsHidden()
                if original == nil then error("cannot read original hidden state") end
                visibilitySaved[key] = original == true
            end
            actor:SetActorHiddenInGame(true)
        else
            local original = visibilitySaved[key]
            if original ~= nil then
                actor:SetActorHiddenInGame(original)
                visibilitySaved[key] = nil
            end
        end
    end)
    if not ok then print("[PoppyCheats] Enemy visibility error: " .. tostring(err) .. "\n") end
    return ok
end

function M.SetFrozenActor(actor, value)
    if not isValid(actor) then return false end
    local key = actorKey(actor)
    local ok, err = pcall(function()
        if value then
            if tickSaved[key] == nil then
                local original = actor:IsActorTickEnabled()
                if original == nil then error("cannot read original tick state") end
                tickSaved[key] = original == true
            end
            actor:SetActorTickEnabled(false)
        else
            local original = tickSaved[key]
            if original ~= nil then
                actor:SetActorTickEnabled(original)
                tickSaved[key] = nil
            end
        end
    end)
    if not ok then print("[PoppyCheats] Enemy freeze error: " .. tostring(err) .. "\n") end
    return ok
end

function M.SetAllHidden(value)
    local previous = hidden
    hidden = value == true
    local actors, success = collectEnemies(), true
    for _, actor in ipairs(actors) do
        if not M.SetHiddenActor(actor, hidden) then success = false end
    end
    if not success then
        hidden = previous
        for _, actor in ipairs(actors) do M.SetHiddenActor(actor, previous) end
    end
    return success
end

function M.SetAllFrozen(value)
    local previous = frozen
    frozen = value == true
    local actors, success = collectEnemies(), true
    for _, actor in ipairs(actors) do
        if not M.SetFrozenActor(actor, frozen) then success = false end
    end
    if not success then
        frozen = previous
        for _, actor in ipairs(actors) do M.SetFrozenActor(actor, previous) end
    end
    return success
end

function M.TeleportEnemiesToPlayer(pawn)
    if not isValid(pawn) then return 0 end
    local ok, playerLocation = pcall(function() return pawn:K2_GetActorLocation() end)
    if not ok or not playerLocation then return 0 end
    local moved = 0
    for _, actor in ipairs(collectEnemies()) do
        local moveOk, result = pcall(function()
            return actor:K2_SetActorLocation({ X = playerLocation.X + 250.0, Y = playerLocation.Y, Z = playerLocation.Z }, false, {}, true)
        end)
        if moveOk and result ~= false then moved = moved + 1 end
    end
    print("[PoppyCheats] Enemy teleport successes: " .. tostring(moved) .. "\n")
    return moved
end

local function applyActiveEnemyFlags(actor)
    if not isEnemy(actor) then return end
    if enabled then setActor(actor, true) end
    if hidden then M.SetHiddenActor(actor, true) end
    if frozen then M.SetFrozenActor(actor, true) end
end

if type(NotifyOnNewObject) == "function" then
    pcall(function() NotifyOnNewObject("/Script/Engine.Pawn", applyActiveEnemyFlags) end)
    pcall(function() NotifyOnNewObject("/Script/Engine.Character", applyActiveEnemyFlags) end)
end
return M
