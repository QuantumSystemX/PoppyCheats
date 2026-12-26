local M = {}
local currentPawn = nil
local originals = {}
local godModeEnabled = false

local function valid(obj)
    if obj == nil then return false end
    local ok, result = pcall(function() return obj:IsValid() end)
    return ok and result == true
end
local function keyFor(pawn)
    local ok, address = pcall(function() return pawn:GetAddress() end)
    return ok and tostring(address) or tostring(pawn)
end
local function savedFor(pawn)
    local key = keyFor(pawn)
    originals[key] = originals[key] or {}
    return originals[key]
end
local function movementOf(pawn)
    if not valid(pawn) then return nil end
    local ok, movement = pcall(function() return pawn:GetCharacterMovement() end)
    if ok and valid(movement) then return movement end
    return nil
end

function M.SetCurrentPawn(pawn)
    if valid(pawn) then currentPawn = pawn; return true end
    return false
end
function M.GetCurrentPawn() if valid(currentPawn) then return currentPawn end return nil end

function M.ApplyGodMode(pawn, enabled)
    if not valid(pawn) then pawn = currentPawn end
    if not valid(pawn) then return false end
    currentPawn = pawn
    enabled = enabled == true
    local saved = savedFor(pawn)
    local ok, err = pcall(function()
        if enabled then
            if saved.canBeDamaged == nil then
                local readOk, original = pcall(function() return pawn.bCanBeDamaged end)
                if not readOk or original == nil then
                    readOk, original = pcall(function() return pawn:CanBeDamaged() end)
                end
                if not readOk or original == nil then
                    error("cannot read AActor.bCanBeDamaged / CanBeDamaged")
                end
                saved.canBeDamaged = original == true
            end
            pawn:SetCanBeDamaged(false)
        elseif saved.canBeDamaged ~= nil then
            pawn:SetCanBeDamaged(saved.canBeDamaged)
            saved.canBeDamaged = nil
        end
    end)
    if ok then godModeEnabled = enabled end
    if not ok then print("[PoppyCheats] God Mode error: " .. tostring(err) .. "\n") end
    return ok
end

function M.ApplyNoClip(pawn, enabled)
    if not valid(pawn) then pawn = currentPawn end
    if not valid(pawn) then return false end
    currentPawn = pawn
    local saved, movement = savedFor(pawn), movementOf(pawn)
    if enabled and not movement then
        print("[PoppyCheats] No Clip unavailable: CharacterMovement component missing\n")
        return false
    end
    local wasConfigured = saved.collision ~= nil or saved.mode ~= nil
    local ok, err = pcall(function()
        if enabled then
            if saved.collision == nil then
                local collision = pawn:GetActorEnableCollision()
                if collision == nil then error("cannot read original collision state") end
                saved.collision = collision == true
            end
            if saved.mode == nil then
                local mode = movement.MovementMode
                if mode == nil then error("cannot read original movement mode") end
                saved.mode = mode
            end
            pawn:SetActorEnableCollision(false)
            movement:SetMovementMode(5) -- MOVE_Flying
        else
            if saved.collision ~= nil then pawn:SetActorEnableCollision(saved.collision) end
            if movement and saved.mode ~= nil then movement:SetMovementMode(saved.mode) end
            saved.collision, saved.mode = nil, nil
        end
    end)
    if not ok and enabled and not wasConfigured then
        -- Roll back a partially applied enable operation.
        pcall(function() if saved.collision ~= nil then pawn:SetActorEnableCollision(saved.collision) end end)
        pcall(function() if movement and saved.mode ~= nil then movement:SetMovementMode(saved.mode) end end)
        saved.collision, saved.mode = nil, nil
    end
    if not ok then print("[PoppyCheats] No Clip error: " .. tostring(err) .. "\n") end
    return ok
end

function M.ApplySpeed(pawn, enabled, multiplier)
    if not valid(pawn) then pawn = currentPawn end
    local movement = movementOf(pawn)
    if not movement then return false end
    if enabled and (type(multiplier) ~= "number" or multiplier <= 0) then return false end
    local saved = savedFor(pawn)
    local ok, err = pcall(function()
        if enabled then
            if saved.walkSpeed == nil then
                local value = movement.MaxWalkSpeed
                if type(value) ~= "number" then error("MaxWalkSpeed unavailable") end
                saved.walkSpeed = value
            end
            if saved.flySpeed == nil then
                local value = movement.MaxFlySpeed
                if type(value) ~= "number" then error("MaxFlySpeed unavailable") end
                saved.flySpeed = value
            end
            movement.MaxWalkSpeed = saved.walkSpeed * multiplier
            movement.MaxFlySpeed = saved.flySpeed * multiplier
        else
            if saved.walkSpeed ~= nil then movement.MaxWalkSpeed = saved.walkSpeed end
            if saved.flySpeed ~= nil then movement.MaxFlySpeed = saved.flySpeed end
            saved.walkSpeed, saved.flySpeed = nil, nil
        end
    end)
    if not ok and enabled then
        pcall(function() if saved.walkSpeed ~= nil then movement.MaxWalkSpeed = saved.walkSpeed end end)
        pcall(function() if saved.flySpeed ~= nil then movement.MaxFlySpeed = saved.flySpeed end end)
        saved.walkSpeed, saved.flySpeed = nil, nil
    end
    if not ok then print("[PoppyCheats] Speed error: " .. tostring(err) .. "\n") end
    return ok
end

local function propertyTarget(pawn, movement, property)
    -- JumpMaxCount is an ACharacter property; other supported values belong to CharacterMovement.
    if property == "JumpMaxCount" then return pawn end
    return movement
end

function M.SetMovementValue(pawn, property, value)
    if value == nil then return false end
    if not valid(pawn) then pawn = currentPawn end
    if not valid(pawn) then return false end
    local movement = movementOf(pawn)
    local target = propertyTarget(pawn, movement, property)
    if not valid(target) then return false end
    local saved = savedFor(pawn)
    local key = "base_" .. property
    local ok, err = pcall(function()
        if saved[key] == nil then
            local original = target[property]
            if original == nil then error("property unavailable: " .. property) end
            saved[key] = original
        end
        target[property] = value
    end)
    if not ok then print("[PoppyCheats] " .. property .. " error: " .. tostring(err) .. "\n") end
    return ok
end

function M.SetMovementMultiplier(pawn, property, multiplier)
    if type(multiplier) ~= "number" or multiplier ~= multiplier or multiplier == math.huge or multiplier == -math.huge then return false end
    if not valid(pawn) then pawn = currentPawn end
    if not valid(pawn) then return false end
    local movement = movementOf(pawn)
    local target = propertyTarget(pawn, movement, property)
    if not valid(target) then return false end
    local saved = savedFor(pawn)
    local key = "base_" .. property
    local ok, err = pcall(function()
        if saved[key] == nil then
            local original = target[property]
            if type(original) ~= "number" then error("numeric property unavailable: " .. property) end
            saved[key] = original
        end
        local desired = saved[key] * multiplier
        if desired ~= desired or desired == math.huge or desired == -math.huge then error("computed movement value is not finite") end
        target[property] = desired
    end)
    if not ok then print("[PoppyCheats] " .. property .. " multiplier error: " .. tostring(err) .. "\n") end
    return ok
end

function M.ResetMovementValue(pawn, property)
    if not valid(pawn) then pawn = currentPawn end
    if not valid(pawn) then return false end
    local movement = movementOf(pawn)
    local target = propertyTarget(pawn, movement, property)
    if not valid(target) then return false end
    local saved = savedFor(pawn)
    local key = "base_" .. property
    if saved[key] == nil then return true end
    local ok, err = pcall(function() target[property] = saved[key] end)
    if ok then saved[key] = nil
    else print("[PoppyCheats] " .. property .. " reset error: " .. tostring(err) .. "\n") end
    return ok
end

function M.Teleport(pawn, x, y, z)
    if not valid(pawn) then pawn = currentPawn end
    if not valid(pawn) then return false end
    local ok, result = pcall(function()
        return pawn:K2_SetActorLocation({ X = x, Y = y, Z = z }, false, {}, true)
    end)
    if not ok then print("[PoppyCheats] Teleport error: " .. tostring(result) .. "\n") end
    return ok and result ~= false
end

function M.GetPosition(pawn)
    if not valid(pawn) then pawn = currentPawn end
    if not valid(pawn) then return nil end
    local ok, location = pcall(function() return pawn:K2_GetActorLocation() end)
    if not ok or not location then return nil end
    return { X = location.X, Y = location.Y, Z = location.Z }
end

local originalFOV = {}
function M.SetFOV(controller, value)
    if not valid(controller) then return false end
    local ok, err = pcall(function()
        local camera = controller.PlayerCameraManager
        if not valid(camera) then error("PlayerCameraManager unavailable") end
        local key = keyFor(camera)
        if originalFOV[key] == nil then
            local current = camera:GetFOVAngle()
            if type(current) ~= "number" then error("cannot read original camera FOV") end
            originalFOV[key] = current
        end
        camera:SetFOV(value)
    end)
    if not ok then print("[PoppyCheats] FOV error: " .. tostring(err) .. "\n") end
    return ok
end

function M.ResetFOV(controller)
    if not valid(controller) then return false end
    local ok, err = pcall(function()
        local camera = controller.PlayerCameraManager
        if not valid(camera) then error("PlayerCameraManager unavailable") end
        local key = keyFor(camera)
        local original = originalFOV[key]
        if original ~= nil then
            camera:SetFOV(original)
            originalFOV[key] = nil
            return original
        end
        return nil
    end)
    if not ok then print("[PoppyCheats] FOV reset error: " .. tostring(err) .. "\n"); return false end
    return err
end

-- God Mode uses AActor:SetCanBeDamaged(false). No unsafe post-damage
-- parameter hooks are installed; those callbacks cannot reliably undo damage.
return M
