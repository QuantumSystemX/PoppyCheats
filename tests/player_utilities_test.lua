package.path = "Mods/PoppyCheats/scripts/?.lua;" .. package.path

local actors = {}
local registry = {}
function registry.GetAll() return actors end
function registry.GetOfClass()
    return actors, true
end
package.preload["actor_registry"] = function() return registry end

local cameraClass = { IsValid = function() return true end }
StaticFindObject = function(path)
    if path == "/Script/Engine.CameraComponent" then return cameraClass end
    return nil
end

local assertions = 0
local function check(condition, message)
    assertions = assertions + 1
    if not condition then error("Assertion " .. assertions .. " failed: " .. message) end
end

local nextAddress = 500
local function makeMovement()
    nextAddress = nextAddress + 1
    local movement = {
        valid = true,
        address = nextAddress,
        MovementMode = 1,
        CustomMovementMode = 0,
        MaxWalkSpeed = 200,
        MaxFlySpeed = 400,
        JumpZVelocity = 420,
        GravityScale = 1,
        AirControl = 0.05,
        Velocity = { X = 100, Y = -50, Z = 20 },
        failMode = nil,
        failModes = nil,
    }
    function movement:IsValid() return self.valid end
    function movement:GetAddress() return self.address end
    function movement:GetFullName() return "CharacterMovementComponent" end
    function movement:SetMovementMode(mode, custom)
        if self.failMode == mode or (self.failModes and self.failModes[mode]) then error("simulated movement mode failure") end
        self.MovementMode = mode
        if mode == 6 then self.CustomMovementMode = custom or 0 end
    end
    function movement:StopMovementImmediately()
        self.Velocity = { X = 0, Y = 0, Z = 0 }
    end
    return movement
end

local function makeCamera(fov)
    nextAddress = nextAddress + 1
    local camera = { valid = true, address = nextAddress, FieldOfView = fov or 90 }
    function camera:IsValid() return self.valid end
    function camera:GetAddress() return self.address end
    return camera
end

local function makePawn(opts)
    opts = opts or {}
    nextAddress = nextAddress + 1
    local movement = opts.movement or makeMovement()
    local camera = opts.camera or makeCamera(opts.fov)
    local pawn = {
        valid = opts.valid ~= false,
        address = nextAddress,
        CharacterMovement = movement,
        JumpMaxCount = opts.jumpMaxCount or 2,
        tick = true,
        bCanBeDamaged = opts.canBeDamaged ~= false,
        bHidden = opts.hidden == true,
        collision = opts.collision ~= false,
        scale = { X = 1, Y = 1, Z = 1 },
        location = { X = 0, Y = 0, Z = 0 },
        rotation = { Pitch = 10, Yaw = 90, Roll = 20 },
        forward = { X = 1, Y = 0, Z = 0 },
        camera = camera,
        failMove = false,
        failHiddenValue = nil,
        failHiddenAll = false,
        failCollisionValue = nil,
        failCollisionAll = false,
        failScaleAll = false,
    }
    function pawn:IsValid() return self.valid end
    function pawn:GetAddress() return self.address end
    function pawn:GetFullName() return "PlayerPawn" end
    function pawn:GetActorEnableCollision() return self.collision end
    function pawn:SetActorEnableCollision(value)
        self.collision = value
        if self.failCollisionAll or self.failCollisionValue == value then error("simulated collision setter failure") end
    end
    function pawn:SetActorHiddenInGame(value)
        self.bHidden = value
        if self.failHiddenAll or self.failHiddenValue == value then error("simulated visibility setter failure") end
    end
    function pawn:IsActorTickEnabled() return self.tick end
    function pawn:SetActorTickEnabled(value) self.tick = value end
    function pawn:GetActorScale3D()
        return { X = self.scale.X, Y = self.scale.Y, Z = self.scale.Z }
    end
    function pawn:SetActorScale3D(value)
        self.scale = { X = value.X, Y = value.Y, Z = value.Z }
        if self.failScaleAll then error("simulated scale setter failure") end
    end
    function pawn:GetActorForwardVector()
        return { X = self.forward.X, Y = self.forward.Y, Z = self.forward.Z }
    end
    function pawn:K2_GetActorLocation()
        return { X = self.location.X, Y = self.location.Y, Z = self.location.Z }
    end
    function pawn:K2_SetActorLocation(value)
        if self.failMove then return false end
        self.location = { X = value.X, Y = value.Y, Z = value.Z }
        return true
    end
    function pawn:K2_GetActorRotation()
        return { Pitch = self.rotation.Pitch, Yaw = self.rotation.Yaw, Roll = self.rotation.Roll }
    end
    function pawn:K2_SetActorRotation(value)
        self.rotation = { Pitch = value.Pitch, Yaw = value.Yaw, Roll = value.Roll }
        return true
    end
    function pawn:GetComponentByClass(class)
        if class == cameraClass then return self.camera end
        return nil
    end
    return pawn
end

local Player = require("player")
local Extras = require("extras")
local pawn = makePawn()
local controller = {
    valid = true,
    address = 9999,
    Pawn = pawn,
    PlayerCameraManager = { valid = true, DefaultFOV = 90 },
}
function controller:IsValid() return self.valid end
function controller:GetAddress() return self.address end

check(Player.SetCurrentPawn(pawn) == true, "valid pawn can be stored")
check(Player.GetCurrentPawn() == pawn, "stored pawn can be retrieved")
check(Player.ApplyGodMode(pawn, 1) == false, "God Mode rejects numeric toggle input")
check(pawn.bCanBeDamaged == true, "invalid God Mode input leaves damage flag unchanged")
check(Player.ApplyGodMode(pawn, true) == true, "God Mode applies")
check(pawn.bCanBeDamaged == false, "God Mode disables standard damage")
check(Player.ApplyGodMode(pawn, false) == true, "God Mode restores")
check(pawn.bCanBeDamaged == true, "God Mode restores original damage flag")

local originalMode = pawn.CharacterMovement.MovementMode
check(Player.ApplyNoClip(pawn, 0) == false, "No Clip rejects numeric toggle input")
check(pawn.collision == true, "invalid No Clip input leaves collision unchanged")
check(Player.ApplyNoClip(pawn, true) == true, "No Clip applies")
check(pawn.collision == false, "No Clip disables actor collision")
check(pawn.CharacterMovement.MovementMode == 5, "No Clip switches to Flying")
check(Player.ApplyNoClip(pawn, false) == true, "No Clip restores")
check(pawn.collision == true, "No Clip restores original collision")
check(pawn.CharacterMovement.MovementMode == originalMode, "No Clip restores original movement mode")

pawn.CharacterMovement.MovementMode = 6
pawn.CharacterMovement.CustomMovementMode = 7
check(Player.ApplyNoClip(pawn, true) == true, "No Clip supports custom movement mode")
check(Player.ApplyNoClip(pawn, false) == true, "No Clip restores custom movement mode")
check(pawn.CharacterMovement.MovementMode == 6, "custom movement enum is restored")
check(pawn.CharacterMovement.CustomMovementMode == 7, "custom movement sub-mode is restored")

check(Player.ApplyNoClip(pawn, true) == true, "No Clip can be re-enabled for independent restore test")
pawn.CharacterMovement.failMode = 6
check(Player.ApplyNoClip(pawn, false) == false, "No Clip reports a failed movement restore")
check(pawn.collision == true, "No Clip restores collision even when movement restore fails")
check(pawn.CharacterMovement.MovementMode == 5, "failed movement mode remains tracked for retry")
pawn.CharacterMovement.failMode = nil
check(Player.ApplyNoClip(pawn, false) == true, "No Clip retries the retained movement restore")
check(pawn.CharacterMovement.MovementMode == 6, "No Clip retry restores the original custom mode")

pawn.CharacterMovement.failMode = 5
check(Player.ApplyNoClip(pawn, true) == false, "No Clip reports movement-mode setter failure")
check(pawn.collision == true, "No Clip rolls collision back after failure")
check(pawn.CharacterMovement.MovementMode == 6, "No Clip rolls movement mode back after failure")
pawn.CharacterMovement.failMode = nil
pawn.CharacterMovement.MovementMode = 1
pawn.CharacterMovement.CustomMovementMode = 0
pawn.CharacterMovement.failModes = { [5] = true, [1] = true }
check(Player.ApplyNoClip(pawn, true) == true, "No Clip remains armed when rollback itself fails")
check(pawn.collision == true, "No Clip restores collision even when movement rollback fails")
pawn.CharacterMovement.failModes = nil
check(Player.ApplyNoClip(pawn, false) == true, "No Clip can retry incomplete movement restoration")
check(pawn.CharacterMovement.MovementMode == 1, "No Clip retry restores the original movement mode")

check(Player.ApplySpeed(pawn, 1, 3) == false, "speed rejects numeric toggle input")
check(Player.ApplySpeed(pawn, true, 3) == true, "custom speed applies")
check(pawn.CharacterMovement.MaxWalkSpeed == 600, "walk speed multiplier uses original baseline")
check(pawn.CharacterMovement.MaxFlySpeed == 1200, "fly speed multiplier uses original baseline")
check(Player.ApplySpeed(pawn, true, 2) == true, "speed multiplier can be changed while enabled")
check(pawn.CharacterMovement.MaxWalkSpeed == 400, "speed update does not compound previous multiplier")
check(Player.ApplySpeed(pawn, false, 2) == true, "custom speed restores")
check(pawn.CharacterMovement.MaxWalkSpeed == 200 and pawn.CharacterMovement.MaxFlySpeed == 400, "both original speed values restore")
check(Player.ApplySpeed(pawn, true, 0/0) == false, "speed rejects NaN multiplier")

check(Player.SetMovementValue(pawn, "AirControl", 0) == true, "Air Control accepts zero")
check(pawn.CharacterMovement.AirControl == 0, "Air Control zero is applied")
check(Player.ResetMovementValue(pawn, "AirControl") == true, "Air Control resets")
check(pawn.CharacterMovement.AirControl == 0.05, "Air Control original value restores")
check(Player.SetMovementValue(pawn, "JumpMaxCount", 99) == true, "multi-jump count applies")
check(pawn.JumpMaxCount == 99, "JumpMaxCount is written on the character")
check(Player.ResetMovementValue(pawn, "JumpMaxCount") == true, "multi-jump count resets")
check(pawn.JumpMaxCount == 2, "original JumpMaxCount restores")
check(Player.SetMovementMultiplier(pawn, "JumpZVelocity", 0.5) == true, "jump multiplier applies")
check(pawn.CharacterMovement.JumpZVelocity == 210, "jump multiplier uses original baseline")
check(Player.ResetMovementValue(pawn, "JumpZVelocity") == true, "jump velocity resets")
check(pawn.CharacterMovement.JumpZVelocity == 420, "original jump velocity restores")
check(Player.SetMovementMultiplier(pawn, "GravityScale", 0) == true, "zero gravity scale is accepted")
check(pawn.CharacterMovement.GravityScale == 0, "zero gravity scale applies")
check(Player.ResetMovementValue(pawn, "GravityScale") == true, "gravity scale resets")
check(pawn.CharacterMovement.GravityScale == 1, "original gravity scale restores")
check(Player.SetMovementValue(pawn, "UnknownProperty", 1) == false, "unknown movement properties are rejected")
check(Player.SetMovementValue(pawn, "JumpMaxCount", 1.5) == false, "fractional jump count is rejected")

check(Player.Teleport(pawn, 100, 200, 300) == true, "player teleport applies")
check(pawn.location.X == 100 and pawn.location.Y == 200 and pawn.location.Z == 300, "player teleport reaches requested coordinates")
check(Player.Teleport(pawn, 0/0, 0, 0) == false, "player teleport rejects NaN coordinates")
pawn.failMove = true
check(Player.Teleport(pawn, 1, 2, 3) == false, "player teleport reports engine failure")
pawn.failMove = false

check(Player.SetFOV(controller, 120) == true, "camera FOV applies")
check(pawn.camera.FieldOfView == 120, "FOV writes the active pawn camera component")
check(Player.ResetFOV(controller) == 90, "camera FOV resets to original")
check(pawn.camera.FieldOfView == 90, "original camera FOV is restored")
check(Player.SetFOV(controller, 200) == false, "FOV rejects out-of-range values")
local oldCamera = pawn.camera
check(Player.SetFOV(controller, 120) == true, "FOV applies before a camera target switch")
local newCamera = makeCamera(75)
pawn.camera = newCamera
check(Player.SetFOV(controller, 110) == true, "FOV follows a changed camera target")
check(oldCamera.FieldOfView == 90, "old camera target is restored on camera switch")
check(newCamera.FieldOfView == 110, "new camera target receives requested FOV")
check(Player.ResetFOV(controller) == 75, "new camera target resets to its own original FOV")

local visualPawn = makePawn()
check(Extras.SetPlayerHidden(visualPawn, true) == true, "player visibility can be disabled")
check(visualPawn.bHidden == true, "player hidden flag is applied")
check(Extras.SetPlayerHidden(visualPawn, false) == true, "player visibility restores")
check(visualPawn.bHidden == false, "original player visibility restores")
check(Extras.SetPlayerCollision(visualPawn, false) == true, "independent collision toggle disables collision")
check(visualPawn.collision == false, "independent collision state is applied")
check(Extras.SetPlayerCollision(visualPawn, true) == true, "independent collision toggle restores")
check(visualPawn.collision == true, "original player collision restores")
check(Extras.SetPlayerScale(visualPawn, 2) == true, "player scale applies")
check(visualPawn.scale.X == 2 and visualPawn.scale.Y == 2 and visualPawn.scale.Z == 2, "scale multiplier applies to all axes")
check(Extras.ResetPlayerScale(visualPawn) == true, "player scale resets")
check(visualPawn.scale.X == 1 and visualPawn.scale.Y == 1 and visualPawn.scale.Z == 1, "original player scale restores")
check(Extras.SetPlayerScale(visualPawn, 0) == false, "player scale rejects zero")
check(Extras.TeleportForward(visualPawn, 300) == true, "forward teleport applies")
check(visualPawn.location.X == 300 and visualPawn.location.Y == 0, "forward teleport uses the actor forward vector")
check(Extras.StopPlayerVelocity(visualPawn) == true, "stop momentum applies and verifies velocity")
check(visualPawn.CharacterMovement.Velocity.X == 0 and visualPawn.CharacterMovement.Velocity.Y == 0
    and visualPawn.CharacterMovement.Velocity.Z == 0, "stop momentum clears all velocity axes")
check(Extras.ResetPlayerRotation(visualPawn) == true, "player rotation levels pitch and roll")
check(visualPawn.rotation.Pitch == 0 and visualPawn.rotation.Roll == 0 and visualPawn.rotation.Yaw == 90, "rotation reset preserves yaw")
check(Extras.SetActorTick(visualPawn, false) == true, "actor tick can be disabled")
check(visualPawn:IsValid() == true, "actor remains valid after utility calls")

actors = { visualPawn }
local matches, total, scanSuccess = Extras.ScanActors({ "player" }, { "Actor" })
check(matches == 1 and total == 1 and scanSuccess == true, "actor scan returns consistent counts and status")
local counts = Extras.CountActors()
check(counts.Actor == 1 and counts.Pawn == 1, "actor counters report class counts")

local faulty = makePawn()
faulty.failHiddenValue = true
check(Extras.SetPlayerHidden(faulty, true) == false, "visibility setter failure is reported")
check(faulty.bHidden == false, "visibility setter exception rolls back prior state")
faulty.failHiddenValue = nil
faulty.failHiddenAll = true
check(Extras.SetPlayerHidden(faulty, true) == true, "visibility remains armed when rollback itself throws")
faulty.failHiddenAll = false
check(Extras.SetPlayerHidden(faulty, false) == true, "visibility partial state can be restored after retry")

faulty.failCollisionValue = false
check(Extras.SetPlayerCollision(faulty, false) == false, "collision setter failure is reported")
check(faulty.collision == true, "collision setter exception rolls back prior state")
faulty.failCollisionValue = nil
faulty.failCollisionAll = true
check(Extras.SetPlayerCollision(faulty, false) == true, "collision remains armed when rollback itself throws")
faulty.failCollisionAll = false
check(Extras.SetPlayerCollision(faulty, true) == true, "collision partial state can be restored after retry")

faulty.failScaleAll = true
check(Extras.SetPlayerScale(faulty, 2) == true, "scale remains armed when setter and rollback throw")
check(faulty.scale.X == 1, "scale rollback can restore even when setter reports failure")
faulty.failScaleAll = false
check(Extras.ResetPlayerScale(faulty) == true, "scale partial state can be reset after retry")

print("[PoppyCheats tests] Passed " .. assertions .. " assertions")
