local ModMenu = require("ModMenu.ModMenu")
local UEHelpers = require("UEHelpers")
local Registry = require("actor_registry")
local Player = require("player")
local Enemies = require("enemies")
local Extras = require("extras")
local World = require("world")
local Expansions = require("expansions")

local state = {
    godMode = false, noClip = false, speedEnabled = false, speedMultiplier = 3.0,
    jumpMultiplier = 1.0, gravityMultiplier = 1.0, airControl = 0.5, airControlSet = false, infiniteJump = false,
    fov = 90.0, fovSet = false, noMonsters = false, savedLocation = nil,
    teleportX = 0.0, teleportY = 0.0, teleportZ = 0.0, playerScale = 1.0, playerCollisionDisabled = false,
    playerHidden = false, enemiesHidden = false, enemiesFrozen = false,
}
local function log(message) print("[PoppyCheats] " .. tostring(message) .. "\n") end
local function finiteNumber(value)
    return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end
local function isValid(obj)
    if obj == nil then return false end
    local ok, result = pcall(function() return obj:IsValid() end)
    return ok and result == true
end
local function getController()
    local ok, controller = pcall(function() return UEHelpers:GetPlayerController() end)
    if not ok or not controller then return nil end
    local validOk, isValid = pcall(function() return controller:IsValid() end)
    if validOk and isValid == true then return controller end
    return nil
end
local function getPawn()
    local controller = getController()
    if controller then
        local ok, pawn = pcall(function() return controller.Pawn end)
        if ok and pawn then
            local validOk, isValid = pcall(function() return pawn:IsValid() end)
            if validOk and isValid == true then Player.SetCurrentPawn(pawn); return pawn end
        end
        -- During possession / respawn transitions, do not fall back to a stale previous pawn.
        return nil
    end
    return Player.GetCurrentPawn()
end
local function safeApply(name, callback)
    local ok, result = pcall(callback)
    if not ok then log(name .. " failed: " .. tostring(result)); return false end
    if result ~= true then log(name .. " failed: operation did not confirm success"); return false end
    return true
end
local function setToggle(key, value, callback, sectionId, itemId)
    local previous = state[key]
    if type(value) ~= "boolean" then
        if sectionId and itemId then ModMenu.Set(sectionId, itemId, previous == true) end
        log(key .. " rejected a non-boolean toggle value")
        return
    end
    state[key] = value
    if not safeApply(key, function() return callback(state[key]) end) then
        state[key] = previous
        if sectionId and itemId then ModMenu.Set(sectionId, itemId, previous == true) end
    end
end
ModMenu.Init({
    title = "PoppyCheats 0.1.23", instanceId = "PoppyCheats",
    key = Key.F4, keyHint = "F4", dock = "right", theme = "dark",
    tabs = { "Player", "Movement", "Camera", "Teleport", "Enemies", "GrabPack", "World", "Visuals", "Tools", "Expansions", "Diagnostics", "Settings", "Info" },
    ignoreLook = true, cursorMode = "modmenu",
})

ModMenu.Register({ id = "Player", title = "Player", tab = "Player", items = {
    { type = "checkbox", id = "god", label = "God Mode", default = false,
      onChange = function(on) setToggle("godMode", on, function(v) return Player.ApplyGodMode(getPawn(), v) end, "Player", "god") end },
    { type = "button", id = "applyGod", label = "Reapply God Mode",
      onClick = function() safeApply("God Mode", function() return Player.ApplyGodMode(getPawn(), state.godMode) end) end },
    { type = "separator" },
    { type = "button", id = "stopMomentum", label = "Stop All Momentum",
      onClick = function() safeApply("Stop momentum", function() return Extras.StopPlayerVelocity(getPawn()) end) end },
    { type = "button", id = "levelRotation", label = "Level Player Rotation",
      onClick = function() safeApply("Level rotation", function() return Extras.ResetPlayerRotation(getPawn()) end) end },
    { type = "label", label = "Player reference follows the currently possessed pawn." },
    { type = "button", id = "refreshPawn", label = "Refresh Player Reference",
      onClick = function() local pawn = getPawn(); if pawn then Player.SetCurrentPawn(pawn); log("Player reference refreshed") else log("Player pawn not found") end end },
} })

ModMenu.Register({ id = "Movement", title = "Movement", tab = "Movement", items = {
    { type = "checkbox", id = "noclip", label = "Fly / No Clip", default = false,
      onChange = function(on)
          if type(on) ~= "boolean" then
              ModMenu.Set("Movement", "noclip", state.noClip)
              log("No Clip rejected a non-boolean toggle value")
              return
          end
          local hadCollisionOverride = state.playerCollisionDisabled
          if on and hadCollisionOverride then
              if not safeApply("Restore collision before No Clip", function() return Extras.SetPlayerCollision(getPawn(), true) end) then
                  ModMenu.Set("Movement", "noclip", false)
                  return
              end
              state.playerCollisionDisabled = false
          end
          local applied = safeApply("No Clip", function() return Player.ApplyNoClip(getPawn(), on == true) end)
          if applied then
              state.noClip = on == true
              if on and hadCollisionOverride then ModMenu.Set("Visuals", "playerCollision", false) end
              if not on and hadCollisionOverride then
                  if safeApply("Reapply player collision override", function() return Extras.SetPlayerCollision(getPawn(), false) end) then
                      state.playerCollisionDisabled = true
                      ModMenu.Set("Visuals", "playerCollision", true)
                  else
                      state.playerCollisionDisabled = false
                      ModMenu.Set("Visuals", "playerCollision", false)
                  end
              end
          else
              state.noClip = not (on == true)
              if on and hadCollisionOverride then
                  if safeApply("Rollback collision override", function() return Extras.SetPlayerCollision(getPawn(), false) end) then
                      state.playerCollisionDisabled = true
                      ModMenu.Set("Visuals", "playerCollision", true)
                  else
                      state.playerCollisionDisabled = false
                      ModMenu.Set("Visuals", "playerCollision", false)
                  end
              end
              ModMenu.Set("Movement", "noclip", state.noClip)
          end
      end },
    { type = "checkbox", id = "speedToggle", label = "Enable Custom Speed", default = false,
      onChange = function(on)
          local previous = state.speedEnabled
          if type(on) ~= "boolean" then
              ModMenu.Set("Movement", "speedToggle", previous)
              log("Speed rejected a non-boolean toggle value")
              return
          end
          state.speedEnabled = on
          if not safeApply("Speed", function() return Player.ApplySpeed(getPawn(), state.speedEnabled, state.speedMultiplier) end) then
              state.speedEnabled = previous
              ModMenu.Set("Movement", "speedToggle", previous)
          end
      end },
    { type = "number", id = "speedMultiplier", label = "Speed multiplier", default = 3.0, min = 0.5, max = 10.0,
      onChange = function(v)
          local previous = state.speedMultiplier
          if not finiteNumber(v) or v < 0.5 or v > 10.0 then
              ModMenu.Set("Movement", "speedMultiplier", previous)
              log("Speed multiplier must be between 0.5 and 10.")
              return
          end
          state.speedMultiplier = v
          if state.speedEnabled and not safeApply("Speed", function() return Player.ApplySpeed(getPawn(), true, v) end) then
              state.speedMultiplier = previous; ModMenu.Set("Movement", "speedMultiplier", previous)
          end
      end },
    { type = "separator" },
    { type = "number", id = "jumpMultiplier", label = "Jump height multiplier", default = 1.0, min = 0.25, max = 5.0,
      onChange = function(v)
          local previous = state.jumpMultiplier
          if not finiteNumber(v) or v < 0.25 or v > 5.0 then
              ModMenu.Set("Movement", "jumpMultiplier", previous)
              log("Jump multiplier must be between 0.25 and 5.")
              return
          end
          if safeApply("Jump height", function() return Player.SetMovementMultiplier(getPawn(), "JumpZVelocity", v) end) then state.jumpMultiplier = v
          else ModMenu.Set("Movement", "jumpMultiplier", previous) end
      end },
    { type = "button", id = "resetJump", label = "Reset Jump Height",
      onClick = function()
          if safeApply("Reset Jump Height", function() return Player.ResetMovementValue(getPawn(), "JumpZVelocity") end) then
              state.jumpMultiplier = 1.0; ModMenu.Set("Movement", "jumpMultiplier", 1.0)
          end
      end },
    { type = "number", id = "gravityMultiplier", label = "Gravity scale", default = 1.0, min = 0.0, max = 3.0,
      onChange = function(v)
          local previous = state.gravityMultiplier
          if not finiteNumber(v) or v < 0.0 or v > 3.0 then
              ModMenu.Set("Movement", "gravityMultiplier", previous)
              log("Gravity scale must be between 0 and 3.")
              return
          end
          if safeApply("Gravity", function() return Player.SetMovementMultiplier(getPawn(), "GravityScale", v) end) then state.gravityMultiplier = v
          else ModMenu.Set("Movement", "gravityMultiplier", previous) end
      end },
    { type = "button", id = "resetGravity", label = "Reset Gravity",
      onClick = function()
          if safeApply("Reset Gravity", function() return Player.ResetMovementValue(getPawn(), "GravityScale") end) then
              state.gravityMultiplier = 1.0; ModMenu.Set("Movement", "gravityMultiplier", 1.0)
          end
      end },
    { type = "number", id = "airControl", label = "Air control", default = 0.5, min = 0.0, max = 5.0,
      onChange = function(v)
          local previous = state.airControl
          if not finiteNumber(v) or v < 0.0 or v > 5.0 then
              ModMenu.Set("Movement", "airControl", previous)
              log("Air control must be between 0 and 5.")
              return
          end
          if safeApply("Air control", function() return Player.SetMovementValue(getPawn(), "AirControl", v) end) then
              state.airControl = v; state.airControlSet = true
          else ModMenu.Set("Movement", "airControl", previous) end
      end },
    { type = "button", id = "resetAir", label = "Reset Air Control",
      onClick = function()
          if safeApply("Reset Air Control", function() return Player.ResetMovementValue(getPawn(), "AirControl") end) then
              state.airControl = 0.5; state.airControlSet = false
              ModMenu.Set("Movement", "airControl", 0.5)
          end
      end },
    { type = "checkbox", id = "infiniteJump", label = "Infinite / Multi Jump", default = false,
      onChange = function(on)
          if type(on) ~= "boolean" then
              ModMenu.Set("Movement", "infiniteJump", state.infiniteJump)
              log("Infinite Jump rejected a non-boolean toggle value")
              return
          end
          local success
          if on then
              success = safeApply("Infinite Jump", function() return Player.SetMovementValue(getPawn(), "JumpMaxCount", 99) end)
          else
              success = safeApply("Reset Jump Count", function() return Player.ResetMovementValue(getPawn(), "JumpMaxCount") end)
          end
          if success then state.infiniteJump = on == true
          else ModMenu.Set("Movement", "infiniteJump", state.infiniteJump) end
      end },
} })

ModMenu.Register({ id = "Camera", title = "Camera", tab = "Camera", items = {
    { type = "number", id = "fov", label = "Field of View", default = 90.0, min = 50.0, max = 130.0,
      onChange = function(v)
          local previous = state.fov
          if not finiteNumber(v) or v < 50.0 or v > 130.0 then
              ModMenu.Set("Camera", "fov", previous)
              log("FOV must be between 50 and 130.")
              return
          end
          if safeApply("FOV", function() return Player.SetFOV(getController(), v) end) then
              state.fov = v
              state.fovSet = true
          else ModMenu.Set("Camera", "fov", previous) end
      end },
    { type = "button", id = "resetFov", label = "Reset FOV",
      onClick = function()
          local ok, original = pcall(function() return Player.ResetFOV(getController()) end)
          if ok and type(original) == "number" then
              state.fov = original
              state.fovSet = false
              ModMenu.Set("Camera", "fov", original)
          elseif not ok or original == false then
              log("FOV reset failed")
          end
      end },
} })

ModMenu.Register({ id = "Teleport", title = "Teleport", tab = "Teleport", items = {
    { type = "button", id = "savePosition", label = "Save Current Position",
      onClick = function()
          local position = Player.GetPosition(getPawn())
          if position then
              state.savedLocation = position
              state.teleportX, state.teleportY, state.teleportZ = position.X, position.Y, position.Z
              ModMenu.Set("Teleport", "x", state.teleportX); ModMenu.Set("Teleport", "y", state.teleportY); ModMenu.Set("Teleport", "z", state.teleportZ)
              log(string.format("Saved position: %.1f / %.1f / %.1f", state.teleportX, state.teleportY, state.teleportZ))
          else log("Could not read position") end
      end },
    { type = "number", id = "x", label = "X coordinate", default = 0.0, min = -1000000, max = 1000000,
      onChange = function(v) if finiteNumber(v) and math.abs(v) <= 1000000 then state.teleportX = v else ModMenu.Set("Teleport", "x", state.teleportX); log("Invalid X coordinate") end end },
    { type = "number", id = "y", label = "Y coordinate", default = 0.0, min = -1000000, max = 1000000,
      onChange = function(v) if finiteNumber(v) and math.abs(v) <= 1000000 then state.teleportY = v else ModMenu.Set("Teleport", "y", state.teleportY); log("Invalid Y coordinate") end end },
    { type = "number", id = "z", label = "Z coordinate", default = 0.0, min = -1000000, max = 1000000,
      onChange = function(v) if finiteNumber(v) and math.abs(v) <= 1000000 then state.teleportZ = v else ModMenu.Set("Teleport", "z", state.teleportZ); log("Invalid Z coordinate") end end },
    { type = "button", id = "teleportCoords", label = "Teleport to Coordinates", variant = "primary",
      onClick = function() safeApply("Coordinate teleport", function() return Player.Teleport(getPawn(), state.teleportX, state.teleportY, state.teleportZ) end) end },
    { type = "button", id = "teleportSaved", label = "Return to Saved Position",
      onClick = function() if not state.savedLocation then log("No saved position"); return end; safeApply("Saved teleport", function() return Player.Teleport(getPawn(), state.savedLocation.X, state.savedLocation.Y, state.savedLocation.Z) end) end },
    { type = "label", label = "Coordinates use Unreal units. Avoid teleporting into solid geometry." },
} })

ModMenu.Register({ id = "Enemies", title = "Enemies", tab = "Enemies", items = {
    { type = "checkbox", id = "pacify", label = "Pacify Huggy Wuggy", default = false,
      onChange = function(on) setToggle("noMonsters", on, function(v) return Enemies.SetPacified(v) end, "Enemies", "pacify") end },
    { type = "button", id = "scanEnemies", label = "Scan Enemy Actors",
      onClick = function()
          local count, success = Enemies.Scan()
          log("Enemy scan: " .. tostring(count) .. " matches; " .. (success and "complete" or "partial / failed"))
      end },
    { type = "checkbox", id = "hideEnemies", label = "Hide Huggy / Wuggy", default = false,
      onChange = function(on) setToggle("enemiesHidden", on, function(v) return Enemies.SetAllHidden(v) end, "Enemies", "hideEnemies") end },
    { type = "checkbox", id = "freezeEnemies", label = "Freeze Huggy / Wuggy AI Actors", default = false,
      onChange = function(on) setToggle("enemiesFrozen", on, function(v) return Enemies.SetAllFrozen(v) end, "Enemies", "freezeEnemies") end },
    { type = "button", id = "bringEnemies", label = "Move Enemies Near Player",
      onClick = function()
          local moved, success = Enemies.TeleportEnemiesToPlayer(getPawn())
          log("Enemy reposition: " .. tostring(moved) .. " moved; " .. (success and "complete" or "partial / failed"))
      end },
    { type = "button", id = "disableHuggy", label = "Disable Huggy Completely", variant = "primary",
      onClick = function()
          local pacifyOk = safeApply("Pacify Huggy", function() return Enemies.SetPacified(true) end)
          local hideOk = safeApply("Hide Huggy", function() return Enemies.SetAllHidden(true) end)
          local freezeOk = safeApply("Freeze Huggy", function() return Enemies.SetAllFrozen(true) end)
          if pacifyOk then state.noMonsters = true end
          if hideOk then state.enemiesHidden = true end
          if freezeOk then state.enemiesFrozen = true end
          ModMenu.Set("Enemies", "pacify", state.noMonsters)
          ModMenu.Set("Enemies", "hideEnemies", state.enemiesHidden)
          ModMenu.Set("Enemies", "freezeEnemies", state.enemiesFrozen)
          if pacifyOk and hideOk and freezeOk then log("Huggy/Wuggy disable preset applied.")
          else log("Preset partially applied; failed operations remain unchecked. Retry or use Restore Enemies.") end
      end },
    { type = "button", id = "restoreEnemies", label = "Restore Enemies",
      onClick = function()
          local pacifyOk = safeApply("Restore enemy collision", function() return Enemies.SetPacified(false) end)
          local hideOk = safeApply("Restore enemy visibility", function() return Enemies.SetAllHidden(false) end)
          local freezeOk = safeApply("Restore enemy AI tick", function() return Enemies.SetAllFrozen(false) end)
          if pacifyOk then state.noMonsters = false end
          if hideOk then state.enemiesHidden = false end
          if freezeOk then state.enemiesFrozen = false end
          ModMenu.Set("Enemies", "pacify", state.noMonsters)
          ModMenu.Set("Enemies", "hideEnemies", state.enemiesHidden)
          ModMenu.Set("Enemies", "freezeEnemies", state.enemiesFrozen)
          if pacifyOk and hideOk and freezeOk then log("Enemy states restored.")
          else log("Some enemy states could not be restored; retry Restore Enemies.") end
      end },
    { type = "label", label = "Detection is currently limited to Huggy/Wuggy names to avoid disabling puzzle helpers." },
    { type = "label", label = "Pacification disables actor collision; scripted chase logic may still run." },
} })

ModMenu.Register({ id = "GrabPack", title = "GrabPack", tab = "GrabPack", items = {
    { type = "label", label = "Ability controls require confirmed Chapter 1 GrabPack classes and state fields." },
    { type = "button", id = "scanGrabPack", label = "Scan GrabPack Objects",
      onClick = function()
          local matches, listed = 0, 0
          local ok, actors = pcall(function() return Registry.GetAll() end)
          if not ok or type(actors) ~= "table" then log("Cached actor registry unavailable"); return end
          for _, actor in ipairs(actors) do
              local validOk, isValid = pcall(function() return actor and actor:IsValid() end)
              if validOk and isValid == true then
                  local nameOk, name = pcall(function() return actor:GetFullName() end)
                  if nameOk and name and (string.find(string.lower(name), "grabpack", 1, true) or string.find(string.lower(name), "hand", 1, true)) then
                      matches = matches + 1
                      if listed < 100 then log("GrabPack candidate: " .. name); listed = listed + 1 end
                  end
              end
          end
          log("GrabPack scan complete. Candidates: " .. tostring(matches) .. " (listed " .. tostring(listed) .. ")")
      end },
    { type = "label", label = "Read-only scan; does not alter puzzle state." },
} })

ModMenu.Register({ id = "World", title = "World", tab = "World", items = {
    { type = "button", id = "scanDoors", label = "Find Doors and Levers",
      onClick = function() World.Scan({ "door", "lever", "switch", "button" }) end },
    { type = "button", id = "scanItems", label = "Find Keys and Collectibles",
      onClick = function() World.Scan({ "key", "collect", "item", "battery", "tape" }) end },
    { type = "button", id = "scanCheckpoints", label = "Find Checkpoints and Save Actors",
      onClick = function() World.Scan({ "checkpoint", "save", "respawn", "spawn" }) end },
    { type = "button", id = "scanInteractables", label = "Find Interactable Actors",
      onClick = function() World.Scan({ "interact", "usable", "pickup", "puzzle" }) end },
    { type = "button", id = "scanCameras", label = "Find Cameras and Audio Actors",
      onClick = function() World.Scan({ "camera", "audio", "sound", "sequence" }) end },
    { type = "button", id = "scanNearby", label = "List Actors Near Player",
      onClick = function() World.ScanNearby(getPawn(), 1500.0) end },
    { type = "button", id = "nearestActors", label = "Find 20 Nearest Actors",
      onClick = function() World.ScanNearest(getPawn(), 20) end },
    { type = "button", id = "inspectWorld", label = "Inspect Matching World Objects",
      onClick = function() World.InspectMatches({ "door", "lever", "key", "puzzle", "huggy", "wuggy" }, 40) end },
    { type = "label", label = "All world searches are read-only name scans; they do not activate or bypass puzzles." },
    { type = "button", id = "worldScan", label = "Count World Actors",
      onClick = function()
          local ok, actors = pcall(function() return Registry.GetAll() end)
          if not ok or type(actors) ~= "table" then log("Cached world actor registry unavailable"); return end
          log("World actor count: " .. tostring(#actors))
      end },
} })

ModMenu.Register({ id = "Visuals", title = "Visuals", tab = "Visuals", items = {
    { type = "checkbox", id = "hidePlayer", label = "Invisible Player", default = false,
      onChange = function(on) setToggle("playerHidden", on, function(v) return Extras.SetPlayerHidden(getPawn(), v) end, "Visuals", "hidePlayer") end },
    { type = "checkbox", id = "playerCollision", label = "Disable Player Collision", default = false,
      onChange = function(on)
          local previous = state.playerCollisionDisabled
          if type(on) ~= "boolean" then
              ModMenu.Set("Visuals", "playerCollision", previous)
              log("Player Collision rejected a non-boolean toggle value")
              return
          end
          local wasNoClip = state.noClip
          if on and state.noClip then
              if not safeApply("Disable No Clip before collision override", function() return Player.ApplyNoClip(getPawn(), false) end) then
                  ModMenu.Set("Visuals", "playerCollision", previous)
                  return
              end
              state.noClip = false
              ModMenu.Set("Movement", "noclip", false)
          end
          if safeApply("Player Collision", function() return Extras.SetPlayerCollision(getPawn(), not on) end) then
              state.playerCollisionDisabled = on == true
          else
              state.playerCollisionDisabled = previous
              ModMenu.Set("Visuals", "playerCollision", previous)
              if on and wasNoClip then
                  if safeApply("Restore No Clip after collision failure", function() return Player.ApplyNoClip(getPawn(), true) end) then
                      state.noClip = true
                      ModMenu.Set("Movement", "noclip", true)
                  end
              end
          end
      end },
    { type = "number", id = "playerScale", label = "Player scale", default = 1.0, min = 0.25, max = 3.0,
      onChange = function(v)
          local previous = state.playerScale
          if not finiteNumber(v) or v < 0.25 or v > 3.0 then
              ModMenu.Set("Visuals", "playerScale", previous)
              log("Player scale must be between 0.25 and 3.")
              return
          end
          if safeApply("Player scale", function() return Extras.SetPlayerScale(getPawn(), v) end) then state.playerScale = v
          else ModMenu.Set("Visuals", "playerScale", previous) end
      end },
    { type = "button", id = "resetPlayerScale", label = "Reset Player Scale",
      onClick = function()
          if safeApply("Player scale reset", function() return Extras.ResetPlayerScale(getPawn()) end) then
              state.playerScale = 1.0; ModMenu.Set("Visuals", "playerScale", 1.0)
          end
      end },
    { type = "button", id = "restorePlayerVisuals", label = "Restore Player Visibility and Collision",
      onClick = function()
        local noClipOk = true
        if state.noClip then
            noClipOk = safeApply("Restore No Clip collision and movement", function() return Player.ApplyNoClip(getPawn(), false) end)
            if noClipOk then state.noClip = false; ModMenu.Set("Movement", "noclip", false) end
        end
        local visibilityOk = safeApply("Restore visibility", function() return Extras.SetPlayerHidden(getPawn(), false) end)
        local collisionOk = safeApply("Restore collision", function() return Extras.SetPlayerCollision(getPawn(), true) end)
        if visibilityOk then state.playerHidden = false; ModMenu.Set("Visuals", "hidePlayer", false) end
        if collisionOk then state.playerCollisionDisabled = false; ModMenu.Set("Visuals", "playerCollision", false) end
        if noClipOk and visibilityOk and collisionOk then log("Player visibility and collision restored.")
        else log("Some player visual/collision state could not be restored; retry this action.") end
      end },
    { type = "label", label = "Visibility changes affect the player pawn only. Restore both toggles before cutscenes." },
} })

ModMenu.Register({ id = "Tools", title = "Tools", tab = "Tools", items = {
    { type = "button", id = "forwardShort", label = "Teleport Forward (300 units)",
      onClick = function() safeApply("Forward teleport", function() return Extras.TeleportForward(getPawn(), 300.0) end) end },
    { type = "button", id = "forwardLong", label = "Teleport Forward (1000 units)",
      onClick = function() safeApply("Long teleport", function() return Extras.TeleportForward(getPawn(), 1000.0) end) end },
    { type = "button", id = "inspectPawn", label = "Inspect Player Pawn",
      onClick = function() Extras.InspectPawn(getPawn()) end },
    { type = "button", id = "scanHuggy", label = "Search Huggy / Wuggy Actors",
      onClick = function() Extras.ScanActors({ "huggy", "wuggy" }, { "Actor", "Pawn", "Character" }) end },
    { type = "button", id = "scanPuzzle", label = "Search Puzzle / Door Actors",
      onClick = function() Extras.ScanActors({ "puzzle", "door", "lever", "button", "key", "hand" }, { "Actor", "Pawn" }) end },
    { type = "button", id = "scanGrab", label = "Search GrabPack / Hand Actors",
      onClick = function() Extras.ScanActors({ "grabpack", "grab_pack", "hand" }, { "Actor", "Pawn" }) end },
    { type = "label", label = "Teleport distances are world units and may cross level geometry." },
} })

ModMenu.Register({ id = "Expansions", title = "Expansions", tab = "Expansions", items = {
    { type = "label", label = "Cross-chapter expansion catalog: Chapter 2 through Chapter 5." },
    { type = "label", label = "Hands: Green, Purple Rocket, Orange Flare, Omni, Pressure and Conduct." },
    { type = "label", label = "Maps: Game Station, Musical Memory, Wack-a-Wuggy, Playcare, Home Sweet Home, School, Playhouse, Safe Haven, Prison and Chapter 5 areas." },
    { type = "button", id = "listExpansions", label = "List All Expansion Content (Log)",
      onClick = function() Expansions.PrintCatalog(log) end },
    { type = "label", label = "Important: this is a catalog only. Cross-chapter models, textures, level packages and gameplay logic are not yet installed or loadable in Chapter 1." },
    { type = "label", label = "Map porting requires compatible cooked assets, package mounting and a tested level-loading path. Do not copy copyrighted game assets into this repository." },
} })

ModMenu.Register({ id = "Diagnostics", title = "Diagnostics", tab = "Diagnostics", items = {
    { type = "button", id = "refreshActorRegistry", label = "Refresh Actor Registry",
      onClick = function()
          local ok, result = pcall(function() return Registry.Refresh() end)
          if ok and result == true then log("Actor registry refreshed.")
          else log("Actor registry refresh failed: " .. tostring(result)) end
      end },
    { type = "button", id = "actorRegistryStatus", label = "Actor Registry Status",
      onClick = function()
          local live = Registry.IsLiveTrackingAvailable()
          local ready = Registry.IsSnapshotReady()
          log("Actor registry: " .. (ready and "initial snapshot ready" or "initial snapshot pending")
              .. " | live notifications: " .. (live and "available" or "unavailable; manual refresh required"))
      end },
    { type = "button", id = "countObjects", label = "Count Runtime Objects",
      onClick = function() Extras.CountActors() end },
    { type = "button", id = "inspectPlayer", label = "Print Player State",
      onClick = function() Extras.InspectPawn(getPawn()) end },
    { type = "button", id = "scanAllActors", label = "List All Actors (Log)",
      onClick = function() Extras.ScanActors(nil, { "Actor" }) end },
    { type = "label", label = "Diagnostics write results to the UE4SS console / log." },
} })

ModMenu.Register({ id = "Settings", title = "Settings", tab = "Settings", items = {
    { type = "label", label = "Menu toggle: F4 | Theme: Dark" },
    { type = "label", label = "Settings are session-only in this development build." },
    { type = "label", label = "Failed actions are logged; retry restoration if an engine operation fails." },
    { type = "button", id = "resetMovement", label = "Reset Movement Modifiers",
      onClick = function()
          local noClipOk = true
          if state.noClip then
              noClipOk = safeApply("Reset No Clip", function() return Player.ApplyNoClip(getPawn(), false) end)
              if noClipOk then
                  state.noClip = false
                  ModMenu.Set("Movement", "noclip", false)
              end
          end
          local speedOk = safeApply("Reset Speed", function() return Player.ApplySpeed(getPawn(), false, state.speedMultiplier) end)
          local jumpOk = safeApply("Reset Jump", function() return Player.ResetMovementValue(getPawn(), "JumpZVelocity") end)
          local gravityOk = safeApply("Reset Gravity", function() return Player.ResetMovementValue(getPawn(), "GravityScale") end)
          local airOk = safeApply("Reset Air Control", function() return Player.ResetMovementValue(getPawn(), "AirControl") end)
          local multiJumpOk = safeApply("Reset Infinite Jump", function() return Player.ResetMovementValue(getPawn(), "JumpMaxCount") end)
          if speedOk then state.speedEnabled = false; state.speedMultiplier = 3.0; ModMenu.Set("Movement", "speedToggle", false); ModMenu.Set("Movement", "speedMultiplier", 3.0) end
          if jumpOk then state.jumpMultiplier = 1.0; ModMenu.Set("Movement", "jumpMultiplier", 1.0) end
          if gravityOk then state.gravityMultiplier = 1.0; ModMenu.Set("Movement", "gravityMultiplier", 1.0) end
          if airOk then state.airControl = 0.5; state.airControlSet = false; ModMenu.Set("Movement", "airControl", 0.5) end
          if multiJumpOk then state.infiniteJump = false; ModMenu.Set("Movement", "infiniteJump", false) end
          if noClipOk and speedOk and jumpOk and gravityOk and airOk and multiJumpOk then log("All movement modifiers restored.")
          else log("Some movement modifiers could not be restored; their settings were left active. Retry reset.") end
      end },
} })

ModMenu.Register({ id = "Info", title = "PoppyCheats 0.1.23", tab = "Info", items = {
    { type = "label", label = "F4 — open / close menu" },
    { type = "label", label = "Runtime: UE4SS + ModMenu shared framework" },
    { type = "label", label = "God Mode blocks standard Unreal damage; scripted kills may bypass it." },
    { type = "label", label = "No Clip can bypass puzzle triggers; disable it before scripted sequences." },
    { type = "label", label = "Offline single-player use only. Runtime behavior remains untested." },
    { type = "label", label = "Build: 0.1.23 | Pawn state reapplication is hook-dependent." },
} })

local function applyPlayerState(pawn)
    local ok, err = pcall(function()
        if not pawn then return end
        local validOk, isValid = pcall(function() return pawn:IsValid() end)
        if not validOk or isValid ~= true then return end
        Player.SetCurrentPawn(pawn)
        local failures = {}
        local function apply(label, condition, callback)
            if condition then
                local callOk, result = pcall(callback)
                if not callOk or result ~= true then failures[#failures + 1] = label end
            end
        end
        apply("God Mode", state.godMode, function() return Player.ApplyGodMode(pawn, true) end)
        apply("No Clip", state.noClip, function() return Player.ApplyNoClip(pawn, true) end)
        apply("Speed", state.speedEnabled, function() return Player.ApplySpeed(pawn, true, state.speedMultiplier) end)
        apply("Jump", state.jumpMultiplier ~= 1.0, function() return Player.SetMovementMultiplier(pawn, "JumpZVelocity", state.jumpMultiplier) end)
        apply("Gravity", state.gravityMultiplier ~= 1.0, function() return Player.SetMovementMultiplier(pawn, "GravityScale", state.gravityMultiplier) end)
        apply("Air Control", state.airControlSet, function() return Player.SetMovementValue(pawn, "AirControl", state.airControl) end)
        apply("Infinite Jump", state.infiniteJump, function() return Player.SetMovementValue(pawn, "JumpMaxCount", 99) end)
        apply("Player visibility", state.playerHidden, function() return Extras.SetPlayerHidden(pawn, true) end)
        apply("Player collision", state.playerCollisionDisabled, function() return Extras.SetPlayerCollision(pawn, false) end)
        apply("Player scale", state.playerScale ~= 1.0, function() return Extras.SetPlayerScale(pawn, state.playerScale) end)
        apply("FOV", state.fovSet, function() return Player.SetFOV(getController(), state.fov, pawn) end)
        if #failures > 0 then log("Pawn state partially reapplied; failed: " .. table.concat(failures, ", ")) end
    end)
    if not ok then log("Pawn state reapply failed: " .. tostring(err)) end
end

local clientRestartHooked = false
local function registerClientRestartHook()
    if clientRestartHooked then return true end
    local ok, preId, postId = pcall(function()
        -- For /Script functions, RegisterHook's third callback runs after the
        -- original UFunction. Reapplying from the pre-hook can race possession.
        return RegisterHook("/Script/Engine.PlayerController:ClientRestart",
            function() end,
            function(Context, NewPawn)
                local paramOk, newPawn = pcall(function()
                    return NewPawn and NewPawn.get and NewPawn:get() or nil
                end)
                if not paramOk then log("ClientRestart pawn parameter read failed: " .. tostring(newPawn)) end
                local queueOk, queueErr = pcall(function()
                    ExecuteInGameThread(function()
                        local pawn = paramOk and isValid(newPawn) and newPawn or getPawn()
                        applyPlayerState(pawn)
                    end)
                end)
                if not queueOk then log("Could not queue respawn state reapply: " .. tostring(queueErr)) end
            end)
    end)
    if ok and preId ~= nil and postId ~= nil then
        clientRestartHooked = true
        log("ClientRestart post-hook registered.")
        return true
    end
    if not ok then log("ClientRestart hook registration failed: " .. tostring(preId))
    else log("ClientRestart hook did not return both hook IDs") end
    return false
end

registerClientRestartHook()
if not clientRestartHooked and type(NotifyOnNewObject) == "function" and type(ExecuteInGameThread) == "function" then
    local retryQueued = false
    local notifyOk, notifyErr = pcall(function()
        NotifyOnNewObject("/Script/Engine.PlayerController", function()
            if clientRestartHooked or retryQueued then return end
            retryQueued = true
            local queueOk, queueErr = pcall(function()
                ExecuteInGameThread(function()
                    retryQueued = false
                    registerClientRestartHook()
                end)
            end)
            if not queueOk then
                retryQueued = false
                log("Could not queue ClientRestart hook retry: " .. tostring(queueErr))
            end
        end)
    end)
    if not notifyOk then log("ClientRestart hook retry notification failed: " .. tostring(notifyErr)) end
end

-- Do not hook Controller:Possess globally: that also fires for AI controllers.

log("Loaded PoppyCheats 0.1.23. Press F4 to open the menu.")
