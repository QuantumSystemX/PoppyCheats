local M = {}
local Registry = require("actor_registry")
local visibilityOriginal = {}
local collisionOriginal = {}
local scaleOriginal = {}

local function finite(value)
    return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end

local function actorKey(actor)
    local ok, address = pcall(function() return actor:GetAddress() end)
    return ok and address ~= nil and tostring(address) or tostring(actor)
end

local function valid(obj)
    if obj == nil then return false end
    local ok, result = pcall(function() return obj:IsValid() end)
    return ok and result == true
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

function M.SetPlayerHidden(pawn, hidden)
    if not valid(pawn) or type(hidden) ~= "boolean" then return false end
    local key = actorKey(pawn)
    local partial = false
    local ok, err = pcall(function()
        if hidden then
            if visibilityOriginal[key] == nil then
                local readOk, value = pcall(function() return pawn.bHidden end)
                if not readOk or type(value) ~= "boolean" then error("cannot read original visibility") end
                visibilityOriginal[key] = value
            end
            local previousOk, previous = pcall(function() return pawn.bHidden end)
            if not previousOk or type(previous) ~= "boolean" then error("cannot read current visibility for rollback") end
            local applyOk, applyErr = pcall(function()
                pawn:SetActorHiddenInGame(true)
                if pawn.bHidden ~= true then error("engine did not apply hidden state") end
            end)
            if not applyOk then
                local rollbackOk = pcall(function()
                    pawn:SetActorHiddenInGame(previous)
                    if pawn.bHidden ~= previous then error("visibility rollback was not confirmed") end
                end)
                if not rollbackOk then
                    partial = true
                    error("visibility setter failed and rollback failed: " .. tostring(applyErr))
                end
                error("visibility setter failed; previous state restored: " .. tostring(applyErr))
            end
        else
            local original = visibilityOriginal[key]
            if original ~= nil then
                pawn:SetActorHiddenInGame(original)
                if pawn.bHidden ~= original then error("engine did not restore visibility") end
                visibilityOriginal[key] = nil
            end
        end
    end)
    if not ok then print("[PoppyCheats] Player visibility error: " .. tostring(err) .. "\n") end
    return ok or partial
end

function M.SetPlayerCollision(pawn, enabled)
    if not valid(pawn) or type(enabled) ~= "boolean" then return false end
    local key = actorKey(pawn)
    local partial = false
    local ok, err = pcall(function()
        if enabled then
            local original = collisionOriginal[key]
            if original ~= nil then
                pawn:SetActorEnableCollision(original)
                if pawn:GetActorEnableCollision() ~= original then error("engine did not restore collision") end
                collisionOriginal[key] = nil
            end
        else
            if collisionOriginal[key] == nil then
                local readOk, value = pcall(function() return pawn:GetActorEnableCollision() end)
                if not readOk or type(value) ~= "boolean" then error("cannot read original collision state") end
                collisionOriginal[key] = value
            end
            local previous = pawn:GetActorEnableCollision()
            if type(previous) ~= "boolean" then error("cannot read current collision for rollback") end
            local applyOk, applyErr = pcall(function()
                pawn:SetActorEnableCollision(false)
                if pawn:GetActorEnableCollision() ~= false then error("engine did not disable collision") end
            end)
            if not applyOk then
                local rollbackOk = pcall(function()
                    pawn:SetActorEnableCollision(previous)
                    if pawn:GetActorEnableCollision() ~= previous then error("collision rollback was not confirmed") end
                end)
                if not rollbackOk then
                    partial = true
                    error("collision setter failed and rollback failed: " .. tostring(applyErr))
                end
                error("collision setter failed; previous state restored: " .. tostring(applyErr))
            end
        end
    end)
    if not ok then print("[PoppyCheats] Player collision error: " .. tostring(err) .. "\n") end
    return ok or partial
end

function M.TeleportForward(pawn, distance)
    if not valid(pawn) or not finite(distance) or math.abs(distance) > 100000 then return false end
    local original
    local ok, err = pcall(function()
        local location = pawn:K2_GetActorLocation()
        if not location or not finite(location.X) or not finite(location.Y) or not finite(location.Z) then error("current location unavailable") end
        original = { X = location.X, Y = location.Y, Z = location.Z }
        local forward = pawn:GetActorForwardVector()
        if not location or not forward or not finite(location.X) or not finite(location.Y) or not finite(location.Z)
            or not finite(forward.X) or not finite(forward.Y) or not finite(forward.Z) then error("position or forward vector unavailable") end
        local target = {
            X = location.X + forward.X * distance,
            Y = location.Y + forward.Y * distance,
            Z = location.Z + forward.Z * distance
        }
        if not finite(target.X) or not finite(target.Y) or not finite(target.Z)
            or math.abs(target.X) > 10000000 or math.abs(target.Y) > 10000000 or math.abs(target.Z) > 10000000 then
            error("computed forward destination is outside safe engine range")
        end
        local moved = pawn:K2_SetActorLocation(target, false, {}, true)
        if moved ~= true then error("engine did not confirm destination") end
        local actual = pawn:K2_GetActorLocation()
        if not actual or not finite(actual.X) or not finite(actual.Y) or not finite(actual.Z)
            or math.abs(actual.X - target.X) > 1.0 or math.abs(actual.Y - target.Y) > 1.0
            or math.abs(actual.Z - target.Z) > 1.0 then error("engine location does not match requested destination") end
    end)
    if not ok then
        if original and valid(pawn) then
            local rollbackOk = pcall(function()
                local restored = pawn:K2_SetActorLocation(original, false, {}, true)
                if restored ~= true then error("rollback setter failed") end
                local actual = pawn:K2_GetActorLocation()
                if not actual or not finite(actual.X) or not finite(actual.Y) or not finite(actual.Z)
                    or math.abs(actual.X - original.X) > 1.0 or math.abs(actual.Y - original.Y) > 1.0
                    or math.abs(actual.Z - original.Z) > 1.0 then error("rollback was not confirmed") end
            end)
            if not rollbackOk then print("[PoppyCheats] Forward teleport rollback failed\n") end
        end
        print("[PoppyCheats] Forward teleport error: " .. tostring(err) .. "\n")
    end
    return ok
end

function M.ScanActors(keywords, classes)
    local matches, total = 0, 0
    if keywords ~= nil and type(keywords) ~= "table" then
        print("[PoppyCheats] Actor scan aborted: keywords must be a table or nil\n")
        return 0, 0, false
    end
    local registryOk, actors = pcall(function() return Registry.GetAll() end)
    if not registryOk or type(actors) ~= "table" then
        print("[PoppyCheats] Actor scan aborted: actor registry unavailable\n")
        return 0, 0, false
    end
    local classList = classes or { "Actor" }
    if type(classList) ~= "table" then
        print("[PoppyCheats] Actor scan aborted: class filter must be a table\n")
        return 0, 0, false
    end
    local includeAll = #classList == 0
    for _, className in ipairs(classList) do
        if className == "Actor" then includeAll = true; break end
    end
    local classObjects, unresolved = {}, {}
    if not includeAll then
        for _, className in ipairs(classList) do
            local ok, class = pcall(function()
                return StaticFindObject("/Script/Engine." .. tostring(className))
            end)
            if ok and valid(class) then
                classObjects[#classObjects + 1] = class
            else
                unresolved[#unresolved + 1] = tostring(className)
            end
        end
    end
    if #unresolved > 0 then
        print("[PoppyCheats] Actor scan skipped unresolved classes: " .. table.concat(unresolved, ", ") .. "\n")
    end
    if not includeAll and #classObjects == 0 then
        print("[PoppyCheats] Actor scan aborted: no requested class could be resolved\n")
        return 0, 0, false
    end
    for _, actor in ipairs(actors) do
        if valid(actor) then
            local inClass = includeAll
            if not inClass then
                for _, class in ipairs(classObjects) do
                    local isOk, matchesClass = pcall(function() return actor:IsA(class) end)
                    if isOk and matchesClass == true then inClass = true; break end
                end
            end
            if inClass then
                total = total + 1
                local nameOk, name = pcall(function() return actor:GetFullName() end)
                if nameOk and type(name) == "string" then
                    local include = not keywords or #keywords == 0
                    if not include then
                        local candidate = string.lower(name)
                        for _, word in ipairs(keywords) do
                            if string.find(candidate, string.lower(tostring(word)), 1, true) then include = true; break end
                        end
                    end
                    if include then
                        matches = matches + 1
                        if matches <= 300 then print("[PoppyCheats] Actor: " .. name .. "\n") end
                    end
                end
            end
        end
    end
    print(string.format("[PoppyCheats] Actor scan: %d matches / %d cached objects (max 300 names listed)\n", matches, total))
    return matches, total, true
end

function M.InspectPawn(pawn)
    if not valid(pawn) then print("[PoppyCheats] No valid player pawn\n"); return false end
    local function read(label, getter)
        local ok, value = pcall(getter)
        print("[PoppyCheats] " .. label .. ": " .. (ok and tostring(value) or ("unavailable (" .. tostring(value) .. ")")) .. "\n")
    end
    read("Pawn", function() return pawn:GetFullName() end)
    read("Location", function()
        local v = pawn:K2_GetActorLocation()
        return string.format("X %.1f | Y %.1f | Z %.1f", v.X, v.Y, v.Z)
    end)
    read("Rotation", function()
        local rotation = pawn:K2_GetActorRotation()
        if not rotation or not finite(rotation.Pitch) or not finite(rotation.Yaw) or not finite(rotation.Roll) then error("rotation unavailable") end
        return string.format("Pitch %.1f | Yaw %.1f | Roll %.1f", rotation.Pitch, rotation.Yaw, rotation.Roll)
    end)
    read("Collision", function() return pawn:GetActorEnableCollision() end)
    read("Can be damaged", function()
        local value = pawn.bCanBeDamaged
        if value == nil then return "property unavailable" end
        return value
    end)
    read("Movement component", function()
        local movement = movementOf(pawn)
        if not valid(movement) then error("CharacterMovement component unavailable through reflection") end
        return movement:GetFullName()
    end)
    return true
end


function M.StopPlayerVelocity(pawn)
    if not valid(pawn) then return false end
    local ok, err = pcall(function()
        local movement = movementOf(pawn)
        if not valid(movement) then error("CharacterMovement component unavailable through reflection") end
        movement:StopMovementImmediately()
        local velocity = movement.Velocity
        if not velocity or not finite(velocity.X) or not finite(velocity.Y) or not finite(velocity.Z) then
            error("movement velocity property is unavailable for verification")
        end
        if math.abs(velocity.X) > 0.5 or math.abs(velocity.Y) > 0.5 or math.abs(velocity.Z) > 0.5 then
            error("movement velocity did not settle to zero")
        end
    end)
    if not ok then print("[PoppyCheats] Stop velocity error: " .. tostring(err) .. "\n") end
    return ok
end

function M.ResetPlayerRotation(pawn)
    if not valid(pawn) then return false end
    local original
    local ok, err = pcall(function()
        local current = pawn:K2_GetActorRotation()
        if not current or not finite(current.Pitch) or not finite(current.Yaw) or not finite(current.Roll) then error("current rotation unavailable") end
        original = { Pitch = current.Pitch, Yaw = current.Yaw, Roll = current.Roll }
        local changed = pawn:K2_SetActorRotation({ Pitch = 0.0, Yaw = current.Yaw, Roll = 0.0 }, false)
        if changed ~= true then error("engine did not confirm rotation") end
        local restored = pawn:K2_GetActorRotation()
        if not restored or not finite(restored.Pitch) or not finite(restored.Yaw) or not finite(restored.Roll)
            or math.abs(restored.Pitch) > 0.1 or math.abs(restored.Roll) > 0.1
            or math.abs(restored.Yaw - current.Yaw) > 0.1 then
            error("pitch and roll did not reset")
        end
    end)
    if not ok then
        if original and valid(pawn) then
            local rollbackOk = pcall(function()
                local restored = pawn:K2_SetActorRotation(original, false)
                if restored ~= true then error("rotation rollback setter failed") end
                local actual = pawn:K2_GetActorRotation()
                if not actual or not finite(actual.Pitch) or not finite(actual.Yaw) or not finite(actual.Roll)
                    or math.abs(actual.Pitch - original.Pitch) > 0.1
                    or math.abs(actual.Yaw - original.Yaw) > 0.1
                    or math.abs(actual.Roll - original.Roll) > 0.1 then error("rotation rollback was not confirmed") end
            end)
            if not rollbackOk then print("[PoppyCheats] Rotation rollback failed\n") end
        end
        print("[PoppyCheats] Rotation reset error: " .. tostring(err) .. "\n")
    end
    return ok
end

function M.SetPlayerScale(pawn, scale)
    if not valid(pawn) or not finite(scale) or scale < 0.05 or scale > 10 then return false end
    local key = actorKey(pawn)
    local partial = false
    local ok, err = pcall(function()
        if scaleOriginal[key] == nil then
            local original = pawn:GetActorScale3D()
            if not original or not finite(original.X) or not finite(original.Y) or not finite(original.Z) then
                error("cannot read finite original actor scale")
            end
            scaleOriginal[key] = { X = original.X, Y = original.Y, Z = original.Z }
        end
        local previous = pawn:GetActorScale3D()
        if not previous or not finite(previous.X) or not finite(previous.Y) or not finite(previous.Z) then
            error("cannot capture current actor scale for rollback")
        end
        local original = scaleOriginal[key]
        local x, y, z = original.X * scale, original.Y * scale, original.Z * scale
        if not finite(x) or not finite(y) or not finite(z)
            or math.abs(x) > 10000000 or math.abs(y) > 10000000 or math.abs(z) > 10000000 then
            error("computed actor scale is outside safe engine range")
        end
        local applyOk, applyErr = pcall(function()
            pawn:SetActorScale3D({ X = x, Y = y, Z = z })
            local applied = pawn:GetActorScale3D()
            if not applied or not finite(applied.X) or not finite(applied.Y) or not finite(applied.Z)
                or math.abs(applied.X - x) > 0.001 or math.abs(applied.Y - y) > 0.001 or math.abs(applied.Z - z) > 0.001 then
                error("engine did not apply player scale")
            end
        end)
        if not applyOk then
            local rollbackOk = pcall(function()
                pawn:SetActorScale3D(previous)
                local restored = pawn:GetActorScale3D()
                if not restored or not finite(restored.X) or not finite(restored.Y) or not finite(restored.Z)
                    or math.abs(restored.X - previous.X) > 0.001
                    or math.abs(restored.Y - previous.Y) > 0.001 or math.abs(restored.Z - previous.Z) > 0.001 then
                    error("scale rollback was not confirmed")
                end
            end)
            if not rollbackOk then
                partial = true
                error("scale setter failed and rollback failed: " .. tostring(applyErr))
            end
            error("scale setter failed; previous scale restored: " .. tostring(applyErr))
        end
    end)
    if not ok then print("[PoppyCheats] Scale error: " .. tostring(err) .. "\n") end
    return ok or partial
end

function M.ResetPlayerScale(pawn)
    if not valid(pawn) then return false end
    local key = actorKey(pawn)
    local original = scaleOriginal[key]
    if not original then return true end
    local previous
    local ok, err = pcall(function()
        previous = pawn:GetActorScale3D()
        if not previous or not finite(previous.X) or not finite(previous.Y) or not finite(previous.Z) then
            error("cannot capture current scale for reset rollback")
        end
        pawn:SetActorScale3D({ X = original.X, Y = original.Y, Z = original.Z })
        local restored = pawn:GetActorScale3D()
        if not restored or not finite(restored.X) or not finite(restored.Y) or not finite(restored.Z)
            or math.abs(restored.X - original.X) > 0.001
            or math.abs(restored.Y - original.Y) > 0.001 or math.abs(restored.Z - original.Z) > 0.001 then
            error("engine did not restore player scale")
        end
    end)
    if ok then
        scaleOriginal[key] = nil
    else
        if previous and valid(pawn) then
            local rollbackOk = pcall(function()
                pawn:SetActorScale3D(previous)
                local actual = pawn:GetActorScale3D()
                if not actual or not finite(actual.X) or not finite(actual.Y) or not finite(actual.Z)
                    or math.abs(actual.X - previous.X) > 0.001
                    or math.abs(actual.Y - previous.Y) > 0.001 or math.abs(actual.Z - previous.Z) > 0.001 then
                    error("scale rollback was not confirmed")
                end
            end)
            if not rollbackOk then print("[PoppyCheats] Scale reset rollback failed\n") end
        end
        print("[PoppyCheats] Scale reset error: " .. tostring(err) .. "\n")
    end
    return ok
end

function M.SetActorTick(actor, enabled)
    if not valid(actor) or type(enabled) ~= "boolean" then return false end
    local ok, err = pcall(function()
        actor:SetActorTickEnabled(enabled)
        if actor:IsActorTickEnabled() ~= enabled then error("actor tick state did not change") end
    end)
    if not ok then print("[PoppyCheats] Actor tick error: " .. tostring(err) .. "\n") end
    return ok
end

function M.CountActors()
    local counts = {}
    for _, className in ipairs({ "Actor", "Pawn", "Character", "PlayerController", "PlayerCameraManager" }) do
        local actors, ok = Registry.GetOfClass(className)
        if ok then
            counts[className] = #actors
            print(string.format("[PoppyCheats] %s: %d\n", className, #actors))
        else
            counts[className] = nil
            print("[PoppyCheats] " .. className .. ": unavailable (class lookup failed)\n")
        end
    end
    return counts
end



return M
