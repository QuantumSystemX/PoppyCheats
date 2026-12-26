local ModMenu = require("ModMenu.ModMenu")
local UEHelpers = require("UEHelpers")
local Player = require("player")
local Enemies = require("enemies")

local state = { godMode = false, noClip = false, speed = false, noMonsters = false, savedLocation = nil }

local function log(message)
    print("[PoppyCheats] " .. tostring(message) .. "\n")
end

local function getPawn()
    local ok, controller = pcall(function() return UEHelpers:GetPlayerController() end)
    if not ok or not controller or not controller:IsValid() then return nil end
    local okPawn, pawn = pcall(function() return controller.Pawn end)
    if not okPawn or not pawn or not pawn:IsValid() then return nil end
    return pawn
end

local function applyPlayerFeatures()
    local pawn = getPawn()
    if not pawn then return end
    Player.ApplyGodMode(pawn, state.godMode)
    Player.ApplyNoClip(pawn, state.noClip)
    Player.ApplySpeed(pawn, state.speed, 3.0)
end

local function setFeature(key, value, apply)
    state[key] = value == true
    local ok, err = pcall(apply, state[key])
    if not ok then log("Feature " .. key .. " failed: " .. tostring(err)) end
end

ModMenu.Init({
    title = "PoppyCheats", instanceId = "PoppyCheats",
    key = Key.F4, keyHint = "F4", dock = "right", theme = "dark",
    tabs = { "Player", "World", "Enemies", "Info" },
    ignoreLook = true, cursorMode = "modmenu",
})

ModMenu.Register({
    id = "Player", title = "Player", tab = "Player",
    items = {
        { type = "checkbox", id = "god", label = "God Mode", default = false,
          onChange = function(on) setFeature("godMode", on, function(v) Player.ApplyGodMode(getPawn(), v) end) end },
        { type = "checkbox", id = "noclip", label = "Fly / No Clip", default = false,
          onChange = function(on) setFeature("noClip", on, function(v) Player.ApplyNoClip(getPawn(), v) end) end },
        { type = "checkbox", id = "speed", label = "Super Speed (x3)", default = false,
          onChange = function(on) setFeature("speed", on, function(v) Player.ApplySpeed(getPawn(), v, 3.0) end) end },
        { type = "button", id = "savePosition", label = "Save Position",
          onClick = function()
              local pawn = getPawn()
              if not pawn then log("Player pawn not found") return end
              local ok, location = pcall(function() return pawn:K2_GetActorLocation() end)
              if ok and location then
                  state.savedLocation = { X = location.X, Y = location.Y, Z = location.Z }
                  log(string.format("Position saved: %.1f, %.1f, %.1f", location.X, location.Y, location.Z))
              else log("Could not read player position") end
          end },
        { type = "button", id = "teleportBack", label = "Teleport to Saved Position",
          onClick = function()
              local pawn = getPawn()
              if not pawn or not state.savedLocation then log("No saved position") return end
              local ok, result = pcall(function() return pawn:K2_SetActorLocation(state.savedLocation, false, {}, true) end)
              log(ok and "Teleport requested" or ("Teleport failed: " .. tostring(result)))
          end },
    },
})

ModMenu.Register({
    id = "World", title = "World", tab = "World",
    items = {
        { type = "label", label = "World controls are kept separate from player controls." },
        { type = "label", label = "Time scale and gravity need game-specific validation before changing physics." },
    },
})

ModMenu.Register({
    id = "Enemies", title = "Enemies", tab = "Enemies",
    items = {
        { type = "checkbox", id = "noMonsters", label = "Pacify Huggy Wuggy", default = false,
          onChange = function(on) setFeature("noMonsters", on, function(v) Enemies.SetPacified(v) end) end },
        { type = "button", id = "scan", label = "Scan Enemy Actors", onClick = function() Enemies.Scan() end },
    },
})

ModMenu.Register({
    id = "Info", title = "PoppyCheats 0.1.1", tab = "Info",
    items = {
        { type = "label", label = "F4 — open / close menu" },
        { type = "label", label = "God Mode blocks standard Unreal damage events." },
        { type = "label", label = "Scripted death sequences may bypass damage hooks." },
        { type = "label", label = "No Clip and enemy pacification may affect scripted puzzles." },
        { type = "label", label = "Offline / single-player use only." },
    },
})

RegisterHook("/Script/Engine.PlayerController:ClientRestart", function(Context, NewPawn)
    local pawn = NewPawn and NewPawn.get and NewPawn:get() or getPawn()
    if pawn and pawn:IsValid() then Player.SetCurrentPawn(pawn); applyPlayerFeatures() end
end)

RegisterHook("/Script/Engine.Controller:Possess", function(Context, NewPawn)
    local pawn = NewPawn and NewPawn.get and NewPawn:get() or nil
    if pawn and pawn:IsValid() then Player.SetCurrentPawn(pawn); applyPlayerFeatures() end
end)

Player.InstallDamageHooks()
log("Loaded. Press F4 to open the menu.")
