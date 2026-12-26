local M = {}
local currentPawn = nil
local originals = {}
local godModeEnabled = false

local function finite(value)
    return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end

local function valid(obj)
    if obj == nil then return false end
    local ok, result = pcall(function() return obj:IsValid() end)
    return ok and result == true
end
local function keyFor(pawn)
    local ok, address = pcall(function() return pawn:GetAddress() end)
    return ok and address ~= nil and tostring(address) or tostring(pawn)
end
local function savedFor(pawn)
    local key = keyFor(pawn)
    originals[key] = originals[key] or {}
    return originals[key]
end
local function movementOf(pawn)
    if not valid(pawn) then return nil end
    local ok, movement = pcall(function() return pawn.CharacterMovement end)
    if ok and valid(movement) then return movement end
    local classOk, movementClass = pcall(function() return StaticFindObject("/Script/Engine.CharacterMovementComponent") end)
    if classOk and valid(movementClass) then
        local componentOk, component = pcall(function() return pawn:GetComponentByClass(movementClass) end)
        if componentOk and valid(component) then return component end
    end
    return nil
end

function M.SetCurrentPawn(pawn)
    if valid(pawn) then currentPawn = pawn; return true end
    return false
end
function M.GetCurrentPawn() if valid(currentPawn) then return currentPawn end return nil end

function M.ApplyGodMode(pawn, enabled)
    if type(enabled) ~= "boolean" then return false end
    if not valid(pawn) then pawn = currentPawn end
    if not valid(pawn) then return false end
    currentPawn = pawn
    local saved = savedFor(pawn)
    local partial = false
    local ok, err = pcall(function()
        if enabled then
            if saved.canBeDamaged == nil then
                local readOk, original = pcall(function() return pawn.bCanBeDamaged end)
                if not readOk or type(original) ~= "boolean" then
                    error("bCanBeDamaged property is not exposed as a boolean")
                end
                saved.canBeDamaged = original
            end
            local previous = pawn.bCanBeDamaged
            local applyOk, applyErr = pcall(function()
                pawn.bCanBeDamaged = false
                if pawn.bCanBeDamaged ~= false then error("damage flag did not change") end
            end)
            if not applyOk then
                local rollbackOk = pcall(function()
                    pawn.bCanBeDamaged = previous
                    if pawn.bCanBeDamaged ~= previous then error("damage flag rollback was not confirmed") end
                end)
                if not rollbackOk then
                    partial = true
                    error("God Mode setter failed and damage flag rollback failed: " .. tostring(applyErr))
                end
                error("God Mode setter failed; previous damage state restored: " .. tostring(applyErr))
            end
        elseif saved.canBeDamaged ~= nil then
            pawn.bCanBeDamaged = saved.canBeDamaged
            if pawn.bCanBeDamaged ~= saved.canBeDamaged then error("original damage state was not restored") end
            saved.canBeDamaged = nil
        end
    end)
    if ok then godModeEnabled = enabled end
    if not ok then print("[PoppyCheats] God Mode error: " .. tostring(err) .. "\n") end
    return ok or partial
end

function M.ApplyNoClip(pawn, enabled)
    if type(enabled) ~= "boolean" then return false end
    if not valid(pawn) then pawn = currentPawn end
    if not valid(pawn) then return false end
    currentPawn = pawn
    local saved, movement = savedFor(pawn), movementOf(pawn)
    if enabled and not movement then
        print("[PoppyCheats] No Clip unavailable: CharacterMovement component missing\n")
        return false
    end
    local ok, err = pcall(function()
        if enabled then
            if saved.collision == nil then
                local collision = pawn:GetActorEnableCollision()
                if type(collision) ~= "boolean" then error("cannot read boolean original collision state") end
                saved.collision = collision
            end
            if saved.mode == nil then
                local mode = movement.MovementMode
                if not finite(mode) or mode % 1 ~= 0 or mode < 0 or mode > 6 then
                    error("original movement mode is outside the known Unreal movement enum")
                end
                local customMode = 0
                if mode == 6 then
                    customMode = movement.CustomMovementMode
                    if not finite(customMode) or customMode % 1 ~= 0 or customMode < 0 or customMode > 255 then
                        error("cannot read valid original custom movement sub-mode")
                    end
                end
                saved.mode, saved.customMode = mode, customMode
            end
            pawn:SetActorEnableCollision(false)
            if pawn:GetActorEnableCollision() ~= false then error("collision disable was not applied") end
            movement:SetMovementMode(5, 0) -- MOVE_Flying
            if movement.MovementMode ~= 5 then error("movement mode did not switch to Flying") end
        else
            local restoreErrors = {}
            if saved.mode ~= nil then
                if not movement then
                    restoreErrors[#restoreErrors + 1] = "movement component unavailable; original movement mode retained for retry"
                else
                    local modeOk, modeErr = pcall(function()
                        movement:SetMovementMode(saved.mode, saved.customMode or 0)
                        if movement.MovementMode ~= saved.mode then error("original movement mode was not restored") end
                        if saved.mode == 6 and movement.CustomMovementMode ~= saved.customMode then error("original custom movement sub-mode was not restored") end
                    end)
                    if modeOk then saved.mode, saved.customMode = nil, nil
                    else restoreErrors[#restoreErrors + 1] = tostring(modeErr) end
                end
            end
            if saved.collision ~= nil then
                local collisionOk, collisionErr = pcall(function()
                    pawn:SetActorEnableCollision(saved.collision)
                    if pawn:GetActorEnableCollision() ~= saved.collision then error("original collision state was not restored") end
                end)
                if collisionOk then saved.collision = nil
                else restoreErrors[#restoreErrors + 1] = tostring(collisionErr) end
            end
            if #restoreErrors > 0 then error(table.concat(restoreErrors, "; ")) end
        end
    end)
    local partial = false
    if not ok and enabled then
        -- Roll back each part independently; retain any original value whose rollback failed.
        local collisionRestored = saved.collision == nil
        local modeRestored = saved.mode == nil
        if saved.collision ~= nil then
            local rollbackOk = pcall(function()
                pawn:SetActorEnableCollision(saved.collision)
                if pawn:GetActorEnableCollision() ~= saved.collision then error("collision rollback was not confirmed") end
            end)
            collisionRestored = rollbackOk
        end
        if saved.mode ~= nil and movement then
            local rollbackOk = pcall(function()
                movement:SetMovementMode(saved.mode, saved.customMode or 0)
                if movement.MovementMode ~= saved.mode then error("movement rollback was not confirmed") end
                if saved.mode == 6 and movement.CustomMovementMode ~= saved.customMode then error("custom movement rollback was not confirmed") end
            end)
            modeRestored = rollbackOk
        end
        if collisionRestored then saved.collision = nil else partial = true end
        if modeRestored then saved.mode, saved.customMode = nil, nil else partial = true end
        if partial then print("[PoppyCheats] No Clip rollback was incomplete; keeping the toggle active so restoration can be retried.\n") end
    end
    if not ok then print("[PoppyCheats] No Clip error: " .. tostring(err) .. "\n") end
    return ok or partial
end

function M.ApplySpeed(pawn, enabled, multiplier)
    if type(enabled) ~= "boolean" then return false end
    if not valid(pawn) then pawn = currentPawn end
    local movement = movementOf(pawn)
    if not movement then return false end
    if enabled and (not finite(multiplier) or multiplier <= 0 or multiplier > 100) then return false end
    local saved = savedFor(pawn)
    local ok, err = pcall(function()
        if enabled then
            if saved.walkSpeed == nil then
                local value = movement.MaxWalkSpeed
                if not finite(value) then error("MaxWalkSpeed unavailable or non-finite") end
                saved.walkSpeed = value
            end
            if saved.flySpeed == nil then
                local value = movement.MaxFlySpeed
                if not finite(value) then error("MaxFlySpeed unavailable or non-finite") end
                saved.flySpeed = value
            end
            local walk, fly = saved.walkSpeed * multiplier, saved.flySpeed * multiplier
            if not finite(walk) or not finite(fly) or math.abs(walk) > 10000000 or math.abs(fly) > 10000000 then error("computed speed is outside safe engine range") end
            movement.MaxWalkSpeed = walk
            movement.MaxFlySpeed = fly
            if not finite(movement.MaxWalkSpeed) or not finite(movement.MaxFlySpeed)
                or math.abs(movement.MaxWalkSpeed - walk) > 0.05 or math.abs(movement.MaxFlySpeed - fly) > 0.05 then
                error("engine did not apply speed values")
            end
        else
            local restoreErrors = {}
            if saved.walkSpeed ~= nil then
                local walkOk, walkErr = pcall(function()
                    movement.MaxWalkSpeed = saved.walkSpeed
                    if not finite(movement.MaxWalkSpeed) or math.abs(movement.MaxWalkSpeed - saved.walkSpeed) > 0.05 then
                        error("engine did not restore MaxWalkSpeed")
                    end
                end)
                if walkOk then saved.walkSpeed = nil else restoreErrors[#restoreErrors + 1] = tostring(walkErr) end
            end
            if saved.flySpeed ~= nil then
                local flyOk, flyErr = pcall(function()
                    movement.MaxFlySpeed = saved.flySpeed
                    if not finite(movement.MaxFlySpeed) or math.abs(movement.MaxFlySpeed - saved.flySpeed) > 0.05 then
                        error("engine did not restore MaxFlySpeed")
                    end
                end)
                if flyOk then saved.flySpeed = nil else restoreErrors[#restoreErrors + 1] = tostring(flyErr) end
            end
            if #restoreErrors > 0 then error(table.concat(restoreErrors, "; ")) end
        end
    end)
    local partial = false
    if not ok and enabled then
        local walkRestored = saved.walkSpeed == nil
        local flyRestored = saved.flySpeed == nil
        if saved.walkSpeed ~= nil then walkRestored = pcall(function()
            movement.MaxWalkSpeed = saved.walkSpeed
            if not finite(movement.MaxWalkSpeed) or math.abs(movement.MaxWalkSpeed - saved.walkSpeed) > 0.05 then error("walk speed rollback was not confirmed") end
        end) end
        if saved.flySpeed ~= nil then flyRestored = pcall(function()
            movement.MaxFlySpeed = saved.flySpeed
            if not finite(movement.MaxFlySpeed) or math.abs(movement.MaxFlySpeed - saved.flySpeed) > 0.05 then error("fly speed rollback was not confirmed") end
        end) end
        if walkRestored then saved.walkSpeed = nil else partial = true end
        if flyRestored then saved.flySpeed = nil else partial = true end
        if partial then print("[PoppyCheats] Speed rollback was incomplete; keeping the toggle active so restoration can be retried.\n") end
    end
    if not ok then print("[PoppyCheats] Speed error: " .. tostring(err) .. "\n") end
    return ok or partial
end

local function propertyTarget(pawn, movement, property)
    -- JumpMaxCount is an ACharacter property; other supported values belong to CharacterMovement.
    if property == "JumpMaxCount" then return pawn end
    return movement
end

function M.SetMovementValue(pawn, property, value)
    if property ~= "JumpMaxCount" and property ~= "AirControl" then return false end
    if not finite(value) then return false end
    if property == "JumpMaxCount" and (value < 1 or value > 100 or value % 1 ~= 0) then return false end
    if property == "AirControl" and (value < 0 or value > 20) then return false end
    if not valid(pawn) then pawn = currentPawn end
    if not valid(pawn) then return false end
    local movement = movementOf(pawn)
    local target = propertyTarget(pawn, movement, property)
    if not valid(target) then return false end
    local saved = savedFor(pawn)
    local key = "base_" .. property
    local partial = false
    local ok, err = pcall(function()
        if saved[key] == nil then
            local original = target[property]
            if not finite(original) then error("numeric property unavailable: " .. property) end
            saved[key] = original
        end
        local previous = target[property]
        if not finite(previous) then error("current numeric property unavailable: " .. property) end
        local applyOk, applyErr = pcall(function()
            target[property] = value
            local applied = target[property]
            if not finite(applied) or math.abs(applied - value) > 0.001 then error("engine did not apply " .. property) end
        end)
        if not applyOk then
            local rollbackOk = pcall(function()
                target[property] = previous
                local restored = target[property]
                if not finite(restored) or math.abs(restored - previous) > 0.001 then error(property .. " rollback was not confirmed") end
            end)
            if not rollbackOk then
                partial = true
                error(property .. " setter failed and rollback failed: " .. tostring(applyErr))
            end
            error(property .. " setter failed; previous value restored: " .. tostring(applyErr))
        end
    end)
    if not ok then print("[PoppyCheats] " .. property .. " error: " .. tostring(err) .. "\n") end
    return ok or partial
end

function M.SetMovementMultiplier(pawn, property, multiplier)
    if property ~= "JumpZVelocity" and property ~= "GravityScale" then return false end
    if not finite(multiplier) or multiplier < 0 or multiplier > 20 then return false end
    if not valid(pawn) then pawn = currentPawn end
    if not valid(pawn) then return false end
    local movement = movementOf(pawn)
    local target = propertyTarget(pawn, movement, property)
    if not valid(target) then return false end
    local saved = savedFor(pawn)
    local key = "base_" .. property
    local partial = false
    local ok, err = pcall(function()
        if saved[key] == nil then
            local original = target[property]
            if not finite(original) then error("numeric property unavailable or non-finite: " .. property) end
            saved[key] = original
        end
        local previous = target[property]
        if not finite(previous) then error("current numeric property unavailable: " .. property) end
        local desired = saved[key] * multiplier
        if not finite(desired) or math.abs(desired) > 10000000 then error("computed movement value is outside safe engine range") end
        local applyOk, applyErr = pcall(function()
            target[property] = desired
            local applied = target[property]
            if not finite(applied) or math.abs(applied - desired) > 0.001 then error("engine did not apply " .. property .. " multiplier") end
        end)
        if not applyOk then
            local rollbackOk = pcall(function()
                target[property] = previous
                local restored = target[property]
                if not finite(restored) or math.abs(restored - previous) > 0.001 then error(property .. " rollback was not confirmed") end
            end)
            if not rollbackOk then
                partial = true
                error(property .. " setter failed and rollback failed: " .. tostring(applyErr))
            end
            error(property .. " setter failed; previous value restored: " .. tostring(applyErr))
        end
    end)
    if not ok then print("[PoppyCheats] " .. property .. " multiplier error: " .. tostring(err) .. "\n") end
    return ok or partial
end

function M.ResetMovementValue(pawn, property)
    if property ~= "JumpMaxCount" and property ~= "AirControl" and property ~= "JumpZVelocity" and property ~= "GravityScale" then return false end
    if not valid(pawn) then pawn = currentPawn end
    if not valid(pawn) then return false end
    local movement = movementOf(pawn)
    local target = propertyTarget(pawn, movement, property)
    if not valid(target) then return false end
    local saved = savedFor(pawn)
    local key = "base_" .. property
    if saved[key] == nil then return true end
    local ok, err = pcall(function()
        target[property] = saved[key]
        local restored = target[property]
        if not finite(restored) or math.abs(restored - saved[key]) > 0.001 then error("engine did not restore " .. property) end
    end)
    if ok then saved[key] = nil
    else print("[PoppyCheats] " .. property .. " reset error: " .. tostring(err) .. "\n") end
    return ok
end

function M.Teleport(pawn, x, y, z)
    if not valid(pawn) then pawn = currentPawn end
    if not valid(pawn) or not finite(x) or not finite(y) or not finite(z)
        or math.abs(x) > 10000000 or math.abs(y) > 10000000 or math.abs(z) > 10000000 then return false end
    local original
    local ok, result = pcall(function()
        local start = pawn:K2_GetActorLocation()
        if not start or not finite(start.X) or not finite(start.Y) or not finite(start.Z) then
            error("cannot capture current player location")
        end
        original = { X = start.X, Y = start.Y, Z = start.Z }
        local moved = pawn:K2_SetActorLocation({ X = x, Y = y, Z = z }, false, {}, true)
        if moved ~= true then error("engine did not confirm teleport") end
        local actual = pawn:K2_GetActorLocation()
        if not actual or not finite(actual.X) or not finite(actual.Y) or not finite(actual.Z)
            or math.abs(actual.X - x) > 1.0 or math.abs(actual.Y - y) > 1.0
            or math.abs(actual.Z - z) > 1.0 then
            error("actual position does not match requested teleport destination")
        end
        return true
    end)
    if not ok then
        if original and valid(pawn) then
            local rollbackOk = pcall(function()
                local restored = pawn:K2_SetActorLocation(original, false, {}, true)
                if restored ~= true then error("position rollback setter failed") end
                local actual = pawn:K2_GetActorLocation()
                if not actual or not finite(actual.X) or not finite(actual.Y) or not finite(actual.Z)
                    or math.abs(actual.X - original.X) > 1.0 or math.abs(actual.Y - original.Y) > 1.0
                    or math.abs(actual.Z - original.Z) > 1.0 then error("position rollback was not confirmed") end
            end)
            if not rollbackOk then print("[PoppyCheats] Teleport rollback failed\n") end
        end
        print("[PoppyCheats] Teleport error: " .. tostring(result) .. "\n")
        return false
    end
    return result == true
end

function M.GetPosition(pawn)
    if not valid(pawn) then pawn = currentPawn end
    if not valid(pawn) then return nil end
    local ok, location = pcall(function() return pawn:K2_GetActorLocation() end)
    if not ok or not location or not finite(location.X) or not finite(location.Y) or not finite(location.Z) then return nil end
    return { X = location.X, Y = location.Y, Z = location.Z }
end

local originalFOV = {}

local function fovTarget(controller, pawnOverride)
    local pawn = pawnOverride
    local pawnOk = true
    if not valid(pawn) then pawnOk, pawn = pcall(function() return controller.Pawn end) end
    if pawnOk and valid(pawn) then
        local classOk, cameraClass = pcall(function() return StaticFindObject("/Script/Engine.CameraComponent") end)
        if classOk and valid(cameraClass) then
            local componentOk, component = pcall(function() return pawn:GetComponentByClass(cameraClass) end)
            if componentOk and valid(component) then
                local valueOk, current = pcall(function() return component.FieldOfView end)
                if valueOk and finite(current) and current >= 1 and current <= 179 then
                    return component, "FieldOfView", false
                end
            end
        end
    end

    -- Fallback for pawns without a reflected CameraComponent.
    local cameraOk, camera = pcall(function() return controller.PlayerCameraManager end)
    if cameraOk and valid(camera) then
        local valueOk, current = pcall(function() return camera.DefaultFOV end)
        if valueOk and finite(current) and current >= 1 and current <= 179 then
            return camera, "DefaultFOV", true
        end
    end
    return nil, nil
end

function M.SetFOV(controller, value, pawnOverride)
    if not valid(controller) or not finite(value) or value < 1 or value > 179 then return false end
    local partial = false
    local ok, err = pcall(function()
        local target, property, usingDefaultFOV = fovTarget(controller, pawnOverride)
        if not valid(target) or not property then error("no reflected CameraComponent.FieldOfView or PlayerCameraManager.DefaultFOV") end
        local key = keyFor(controller)
        local saved = originalFOV[key]
        if saved and saved.target ~= target then
            if valid(saved.target) then
                saved.target[saved.property] = saved.value
                local restoredOld = saved.target[saved.property]
                if not finite(restoredOld) or math.abs(restoredOld - saved.value) > 0.1 then
                    error("could not restore FOV on the previous camera target")
                end
            end
            originalFOV[key] = nil
            saved = nil
        end
        local previous = target[property]
        if not finite(previous) or previous < 1 or previous > 179 then error("cannot read valid current FOV property") end
        if not saved then
            saved = { target = target, property = property, value = previous }
            originalFOV[key] = saved
        end
        local applyOk, applyErr = pcall(function()
            target[property] = value
            local applied = target[property]
            if not finite(applied) or math.abs(applied - value) > 0.1 then error("engine did not apply requested FOV property") end
        end)
        if not applyOk then
            local rollbackOk = pcall(function()
                target[property] = previous
                local restored = target[property]
                if not finite(restored) or math.abs(restored - previous) > 0.1 then error("FOV rollback was not confirmed") end
            end)
            if not rollbackOk then
                partial = true
                error("FOV setter failed and rollback failed: " .. tostring(applyErr))
            end
            error("FOV setter failed; previous value restored: " .. tostring(applyErr))
        end
        if usingDefaultFOV then print("[PoppyCheats] Warning: no CameraComponent found; PlayerCameraManager.DefaultFOV changed, but active view FOV may be controlled elsewhere.\n") end
    end)
    if not ok then print("[PoppyCheats] FOV error: " .. tostring(err) .. "\n") end
    return ok or partial
end

function M.ResetFOV(controller)
    if not valid(controller) then return false end
    local ok, result = pcall(function()
        local key = keyFor(controller)
        local saved = originalFOV[key]
        if not saved then return false end
        if not valid(saved.target) then error("original FOV target is no longer valid") end
        saved.target[saved.property] = saved.value
        local restored = saved.target[saved.property]
        if not finite(restored) or math.abs(restored - saved.value) > 0.1 then error("engine did not restore original FOV property") end
        originalFOV[key] = nil
        return saved.value
    end)
    if not ok then print("[PoppyCheats] FOV reset error: " .. tostring(result) .. "\n"); return false end
    return type(result) == "number" and result or false
end

-- God Mode writes the reflected AActor.bCanBeDamaged property directly.
-- No unsafe post-damage parameter hooks are installed.
return M
