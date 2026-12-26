local M = {}
local currentPawn = nil
local originals = {}

local function valid(obj)
    return obj ~= nil and obj.IsValid and obj:IsValid()
end

local function movementOf(pawn)
    if not valid(pawn) then return nil end
    local ok, movement = pcall(function() return pawn:GetCharacterMovement() end)
    if ok and valid(movement) then return movement end
    return nil
end

function M.SetCurrentPawn(pawn)
    if valid(pawn) then currentPawn = pawn end
end

function M.ApplyGodMode(pawn, enabled)
    if not valid(pawn) then pawn = currentPawn end
    if not valid(pawn) then return false end
    local ok, err = pcall(function() pawn:SetCanBeDamaged(not enabled) end)
    if not ok then print("[PoppyCheats] God Mode error: " .. tostring(err) .. "\n") end
    return ok
end

function M.ApplyNoClip(pawn, enabled)
    if not valid(pawn) then pawn = currentPawn end
    if not valid(pawn) then return false end
    local key = tostring(pawn:GetAddress())
    originals[key] = originals[key] or {}
    local saved = originals[key]

    local ok, err = pcall(function()
        local movement = movementOf(pawn)
        if enabled then
            if saved.collision == nil then
                local collisionOk, collision = pcall(function() return pawn:GetActorEnableCollision() end)
                if collisionOk then saved.collision = collision else saved.collision = true end
            end
            if movement and saved.mode == nil then
                local modeOk, mode = pcall(function() return movement.MovementMode end)
                if modeOk then saved.mode = mode end
            end
            pawn:SetActorEnableCollision(false)
            if movement then movement:SetMovementMode(5) end
        else
            pawn:SetActorEnableCollision(saved.collision ~= false)
            if movement then movement:SetMovementMode(saved.mode or 1) end
            saved.collision = nil
            saved.mode = nil
        end
    end)
    if not ok then print("[PoppyCheats] No Clip error: " .. tostring(err) .. "\n") end
    return ok
end

function M.ApplySpeed(pawn, enabled, multiplier)
    if not valid(pawn) then pawn = currentPawn end
    if not valid(pawn) then return false end
    local movement = movementOf(pawn)
    if not movement then return false end
    local key = tostring(pawn:GetAddress())
    originals[key] = originals[key] or {}
    local saved = originals[key]

    local ok, err = pcall(function()
        if enabled then
            if saved.walkSpeed == nil then saved.walkSpeed = movement.MaxWalkSpeed end
            if saved.flySpeed == nil then saved.flySpeed = movement.MaxFlySpeed end
            if saved.walkSpeed then movement.MaxWalkSpeed = saved.walkSpeed * multiplier end
            if saved.flySpeed then movement.MaxFlySpeed = saved.flySpeed * multiplier end
        else
            if saved.walkSpeed then movement.MaxWalkSpeed = saved.walkSpeed end
            if saved.flySpeed then movement.MaxFlySpeed = saved.flySpeed end
            saved.walkSpeed, saved.flySpeed = nil, nil
        end
    end)
    if not ok then print("[PoppyCheats] Speed error: " .. tostring(err) .. "\n") end
    return ok
end

local damageHooksInstalled = false
function M.InstallDamageHooks()
    if damageHooksInstalled then return end
    damageHooksInstalled = true
    local function zeroDamage(self, damageParam)
        if not valid(self) or not valid(currentPawn) or self ~= currentPawn then return end
        if damageParam and damageParam.set then pcall(function() damageParam:set(0.0) end) end
    end
    pcall(function() RegisterHook("/Script/Engine.Actor:ReceiveAnyDamage", function(self, Damage) zeroDamage(self, Damage) end) end)
    pcall(function() RegisterHook("/Script/Engine.Actor:ReceivePointDamage", function(self, Damage) zeroDamage(self, Damage) end) end)
    pcall(function() RegisterHook("/Script/Engine.Actor:ReceiveRadialDamage", function(self, DamageReceived) zeroDamage(self, DamageReceived) end) end)
end

return M
