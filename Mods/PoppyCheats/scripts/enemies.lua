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
local function isEnemy(obj)
    if not obj or not obj.IsValid or not obj:IsValid() then return false end
    local name = fullName(obj)
    return name ~= "" and not containsAny(name, IGNORE_NAMES) and containsAny(name, ENEMY_NAMES)
end
local function setActor(actor, state)
    if not actor or not actor:IsValid() then return end
    local key = tostring(actor:GetAddress())
    if state then
        if not tracked[key] then
            local ok, collision = pcall(function() return actor:GetActorEnableCollision() end)
            if ok then tracked[key] = { actor = actor, collision = collision }
            else tracked[key] = { actor = actor, collision = true } end
        end
        pcall(function() actor:SetActorEnableCollision(false) end)
        print("[PoppyCheats] Pacified: " .. fullName(actor) .. "\n")
    else
        local saved = tracked[key]
        if saved then
            pcall(function() actor:SetActorEnableCollision(saved.collision) end)
            tracked[key] = nil
        end
    end
end

function M.Scan()
    local found = 0
    for _, className in ipairs({ "Pawn", "Character" }) do
        local ok, actors = pcall(function() return FindAllOf(className) end)
        if ok and actors then
            for _, actor in pairs(actors) do
                if isEnemy(actor) then
                    found = found + 1
                    if enabled then setActor(actor, true) end
                    if hidden then M.SetHiddenActor(actor, true) end
                    if frozen then M.SetFrozenActor(actor, true) end
                    print("[PoppyCheats] Enemy candidate: " .. fullName(actor) .. "\n")
                end
            end
        end
    end
    print(string.format("[PoppyCheats] Enemy scan complete. Matches: %d\n", found))
    return found
end
function M.SetPacified(value)
    enabled = value == true
    if enabled then
        M.Scan()
    else
        for _, saved in pairs(tracked) do
            if saved.actor and saved.actor:IsValid() then
                pcall(function() saved.actor:SetActorEnableCollision(saved.collision) end)
            end
        end
        tracked = {}
    end
end

function M.SetHiddenActor(actor, value)
    if not actor or not actor:IsValid() then return false end
    local key = tostring(actor:GetAddress())
    local ok = pcall(function()
        if value then
            if visibilitySaved[key] == nil then
                local readOk, original = pcall(function() return actor:IsHidden() end)
                visibilitySaved[key] = readOk and original or false
            end
            actor:SetActorHiddenInGame(true)
        else
            actor:SetActorHiddenInGame(visibilitySaved[key] == true)
            visibilitySaved[key] = nil
        end
    end)
    return ok
end

function M.SetFrozenActor(actor, value)
    if not actor or not actor:IsValid() then return false end
    local key = tostring(actor:GetAddress())
    local ok = pcall(function()
        if value then
            if tickSaved[key] == nil then
                local readOk, original = pcall(function() return actor:IsActorTickEnabled() end)
                tickSaved[key] = readOk and original or true
            end
            actor:SetActorTickEnabled(false)
        else
            actor:SetActorTickEnabled(tickSaved[key] ~= false)
            tickSaved[key] = nil
        end
    end)
    return ok
end

function M.SetAllHidden(value)
    hidden = value == true
    if hidden then M.Scan(); return end
    for _, className in ipairs({ "Pawn", "Character" }) do
        local ok, actors = pcall(function() return FindAllOf(className) end)
        if ok and actors then
            for _, actor in pairs(actors) do
                if isEnemy(actor) then M.SetHiddenActor(actor, false) end
            end
        end
    end
end

function M.SetAllFrozen(value)
    frozen = value == true
    if frozen then M.Scan(); return end
    for _, className in ipairs({ "Pawn", "Character" }) do
        local ok, actors = pcall(function() return FindAllOf(className) end)
        if ok and actors then
            for _, actor in pairs(actors) do
                if isEnemy(actor) then M.SetFrozenActor(actor, false) end
            end
        end
    end
end

function M.TeleportEnemiesToPlayer(pawn)
    if not pawn or not pawn.IsValid or not pawn:IsValid() then return 0 end
    local ok, playerLocation = pcall(function() return pawn:K2_GetActorLocation() end)
    if not ok or not playerLocation then return 0 end
    local moved = 0
    for _, className in ipairs({ "Pawn", "Character" }) do
        local scanOk, actors = pcall(function() return FindAllOf(className) end)
        if scanOk and actors then
            for _, actor in pairs(actors) do
                if isEnemy(actor) then
                    local moveOk = pcall(function()
                        actor:K2_SetActorLocation({ X = playerLocation.X + 250.0, Y = playerLocation.Y, Z = playerLocation.Z }, false, {}, true)
                    end)
                    if moveOk then moved = moved + 1 end
                end
            end
        end
    end
    print("[PoppyCheats] Enemy teleport attempts: " .. tostring(moved) .. "\\n")
    return moved
end

if NotifyOnNewObject then
    pcall(function() NotifyOnNewObject("/Script/Engine.Pawn", function(actor) if enabled and isEnemy(actor) then setActor(actor, true) end end) end)
    pcall(function() NotifyOnNewObject("/Script/Engine.Character", function(actor) if enabled and isEnemy(actor) then setActor(actor, true) end end) end)
end
return M
