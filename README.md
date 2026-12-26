# PoppyCheats

In-game single-player mod for **Poppy Playtime Chapter 1 (Steam)**.

## Version 0.1.23

### 0.1.23 audit fixes
- All actor UObject checks and writes originating from NotifyOnNewObject are now marshalled onto the game thread; enemy spawn handling shares the actor registry listener instead of installing a second per-actor hook.
- Actor registry listeners run only for newly discovered actors, replay pre-existing actors once, and disable live tracking if queueing fails.
- Initial FindAllOf snapshot no longer falls back to unsafe synchronous work when game-thread scheduling is unavailable; Diagnostics reports the condition and offers manual refresh.
- PlayerController hook retry registration is marshalled onto the game thread.
- God Mode, movement values, FOV, player visibility, collision and scale now attempt rollback even when a setter throws after changing state; incomplete rollback keeps a recoverable toggle/state active.
- No Clip and speed restore their independent properties even if another property restore fails; partial rollback remains retryable.
- All menu checkbox callbacks and player module toggles reject non-boolean inputs instead of relying on Lua truthiness.
- Numeric controls validate their declared UI ranges before mutating stored state.
- The visual recovery action now also attempts to disable No Clip before restoring player collision.
- Regression tests now cover setter exceptions, partial rollback, No Clip recovery and numeric/boolean input validation.

### 0.1.22 audit fixes
- Enemy discovery now scans cached AActor instances instead of assuming every enemy derives from Pawn.
- Enemy spawn tracking listens for Actor subclasses, so actor-based enemy implementations are not missed.
- Pacify, hide and freeze can be armed before an enemy appears; later matching actors inherit the active settings.
- Enemy restore operations now reapply successfully restored actors if another actor fails restoration, preserving a coherent global toggle state.
- Partial enable rollback keeps tracking and the UI toggle armed when some actor changes cannot be reverted.
- Enemy teleport validates the destination for each actor, reports failures and attempts per-actor rollback.
- Actor registry defers its initial global FindAllOf snapshot off the mod-load path, no longer repeats that expensive scan on every diagnostic, and exposes readiness/live-notification status plus manual refresh in Diagnostics.
- Player respawn state now uses the ClientRestart post-hook and retries hook registration when PlayerController becomes available.
- God Mode, movement values, FOV, scale and teleport changes now attempt rollback when readback verification fails.
- Player and forward teleports verify the actual destination; failed moves attempt to restore the previous location.
- Rotation reset, actor tick changes and Stop All Momentum now verify the resulting state; scale/rotation/teleport rollback paths also verify restoration.
- World scans compare actor addresses instead of wrapper identity and reject malformed keyword filters.
- Actor diagnostics distinguish unavailable class lookups from a genuine zero count.
- Added isolated Lua regression suites with 172 assertions covering enemy spawn/toggles/partial restore/rollback/teleport plus player movement, No Clip, God Mode, FOV, scale, collision, rotation and utility behavior; they run in GitHub Actions.

### 0.1.21 audit fixes
- Hardened finite-number validation for movement, teleport, FOV and scale inputs.
- Restricted movement-property writes to the properties actually supported by the UI.
- Made No Clip restoration retain original movement data when a restore step cannot complete.
- Made player respawn reapplication report individual failures instead of silently ignoring them.
- Added safe UObject validity checks to menu diagnostics and player lookup.
- Deduplicated actor scans, bounded diagnostic output, and validated scan radii / result limits.
- Made enemy matching case-insensitive, removed duplicate Pawn/Character enumeration, and improved restore tracking.
- Replaced non-reflected native getter/setter calls with reflected component/property access for movement, damage state, visibility, rotation inspection and FOV.
- Added a cached actor registry: the global FindAllOf snapshot is taken once, new actors are tracked through NotifyOnNewObject, and diagnostics reuse the cache.
- Queued respawn and enemy-spawn UObject changes onto the UE game thread.
- Preserved custom movement sub-modes during No Clip restoration and retained hidden/frozen enemy references for later restore.
- Added rollback when switching from No Clip to the independent collision toggle fails.


PoppyCheats is a UE4SS Lua mod. UE4SS supplies the injected runtime DLL; the mod scripts provide game-specific features. The F4 panel uses the separate ModMenu shared framework.

## Menu and feature inventory

### Player
- God Mode: writes the reflected AActor.bCanBeDamaged property on the current player pawn; scripted fail states may bypass it.
- Refresh Player Reference: reacquires the currently possessed pawn.
- Stop All Momentum: clears CharacterMovement velocity.
- Level Camera / Player Tilt: resets pitch and roll while preserving yaw.

### Movement
- Fly / No Clip: disables pawn collision and switches CharacterMovement to Flying.
- Custom Speed: configurable multiplier from 0.5x to 10x.
- Jump Height: multiplier based on the pawn's detected starting JumpZVelocity.
- Gravity: multiplier based on the pawn's detected starting GravityScale.
- Air Control: configurable CharacterMovement value.
- Infinite / Multi Jump: raises ACharacter.JumpMaxCount to 99 (on the character, not CharacterMovement); restores the detected original value when disabled.
- Individual reset buttons and a global movement reset.

### Camera
- Field of View: adjusts the possessed pawn CameraComponent.FieldOfView property (or PlayerCameraManager.DefaultFOV when no camera component is exposed), with reset to the captured original value.

### Visuals
- Hide / show the player pawn.
- Disable / restore player collision independently of movement mode.
- Player size control from 0.25x to 3.0x with reset.
- One-click restore for player visibility and collision.

### Teleport
- Save current position.
- Edit X / Y / Z coordinates.
- Teleport to coordinates.
- Return to the saved position.

### Enemies
- Pacify Huggy Wuggy: disables collision for actors whose object names contain Huggy or Wuggy.
- Scan matching Actor objects and log their full names.
- Hide / restore matching Huggy/Wuggy actors.
- Freeze / restore matching actors by disabling their actor tick.
- Move matching enemy actors near the player (experimental; may disrupt scripted sequences).
- **Disable Huggy Completely** preset: pacifies (collision off), hides and freezes matching Huggy/Wuggy actors in one action.
- **Restore Enemies**: attempts to restore their saved collision, visibility and actor-tick states. Use this before scripted chase or cutscene sections.

### GrabPack
- Read-only actor-name scan for GrabPack / Hand candidates. No ability unlock is claimed until the actual Chapter 1 implementation is identified.

### World and tools
- Stop player momentum and level pitch/roll while preserving yaw.
- Read-only world actor count diagnostic, with a manual actor-registry refresh when live notifications are unavailable.
- Keyword scans for doors, levers, switches, keys, collectibles, checkpoints, interactables, cameras and audio actors.
- Nearby actor scan with approximate Unreal-unit distance from the player.
- Sort and list the nearest 20 actors by distance.
- Inspect matching world actors with best-effort class, location, collision and hidden-state diagnostics.
- Short and long forward teleport using the pawn's forward vector.
- Search actor names for Huggy/Wuggy, puzzle/door, GrabPack/hand, camera, audio, checkpoint/save, interactable and trigger candidates.
- Inspect the player pawn's name, location, rotation, collision, damage flag and movement component.
- Count common runtime object classes.
- Global time scale, checkpoint manipulation and puzzle bypass are not enabled until target-specific classes and state variables are confirmed.

### Settings / Info
- Reset movement modifiers.
- Runtime and safety notes.

## Dependencies

1. RE-UE4SS 4.0.0 or a compatible build: https://github.com/UE4SS-RE/RE-UE4SS/releases
2. ModMenu shared runtime: https://github.com/mattdavida/ue4ss-ModMenu/releases

Install UE4SS into the game's Poppy Playtime\Binaries\Win64 folder beside Poppy_Playtime-Win64-Shipping.exe.

Extract the ModMenu release archive into Binaries\Win64\Mods. It must provide Mods\shared\ModMenu\ModMenu.lua.

Copy this repository's Mods\PoppyCheats folder into Binaries\Win64\Mods\PoppyCheats. Add PoppyCheats : 1 to the existing Binaries\Win64\Mods\mods.txt. Do not overwrite existing entries.

## Important limitations

- The combined enemy-disable preset can interrupt scripted chase/cutscene logic. Restore enemies before progressing; restoration is best-effort and cannot undo game logic that has already advanced. If an engine setter fails, the mod retains state for retry and logs partial rollback.

- Runtime behavior has not yet been tested against the installed Chapter 1 build. Static review fixes in 0.1.22 do not substitute for an in-game test.
- The ModMenu framework and UE4SS versions must be mutually compatible.
- God Mode may not stop scripted death sequences or direct fail-state triggers.
- No Clip can bypass puzzle triggers and may strand the player; turn it off before scripted sequences.
- Speed, jump, gravity and air-control settings depend on the target pawn exposing the standard CharacterMovement component and properties.
- Teleport uses Unreal world coordinates and may place the player inside geometry.
- FOV control uses the pawn CameraComponent when exposed; the PlayerCameraManager default is a fallback and may not override a game-controlled active camera.
- Enemy matching intentionally remains narrow until actual actor names are confirmed.
- GrabPack and world scans are read-only diagnostics, not unlock cheats.
- Infinite stamina is not included because the Chapter 1 stamina implementation has not been verified.
- Settings are session-only in this development version.

## Native CMake target

PoppyCheatsBootstrap is a diagnostic native DLL experiment only. It is not the game integration runtime and is not required for this UE4SS Lua mod. Its DllMain performs no file I/O or thread creation under the Windows loader lock; the optional log initializer is exported separately. Do not inject the bootstrap DLL as a replacement for UE4SS.

## Project status

- [x] UE4SS-based mod structure
- [x] F4 ModMenu host with tabs
- [x] Player and movement controls
- [x] Infinite / multi-jump option
- [x] Camera FOV control
- [x] Coordinate teleport and saved position
- [x] Huggy/Wuggy collision pacification
- [x] GrabPack/world read-only diagnostics
- [x] Player visibility and independent collision controls
- [x] Forward teleport utilities
- [x] Actor search, pawn inspection and runtime object counters
- [x] Player momentum reset, rotation reset and scale control
- [x] Enemy hide, freeze and reposition controls
- [x] Player scale control and visual-state restore
- [x] World keyword scans and nearby-actor distance listing
- [x] Nearest-actor sorting and world-object inspection diagnostics
- [x] One-click Huggy/Wuggy disable preset and restoration action
- [x] Player momentum and rotation utility buttons
- [ ] Verify menu input and panel rendering in Chapter 1
- [ ] Verify player visibility and collision restoration
- [ ] Verify enemy hide/freeze restoration and actor filtering
- [ ] Verify player movement and camera property compatibility
- [ ] Confirm real enemy class names and refine detection
- [ ] Map GrabPack abilities and puzzle state variables
- [ ] Add persistent settings after validating the configuration store

All game-side behavior remains unverified until run in the target game.


## Cross-chapter expansion catalog (0.1.21)

The new **Expansions** tab catalogs planned hands from Chapters 2–5 and locations from Chapters 2–5. It is intentionally metadata-only at this stage: it does not claim that those hands, assets or maps are playable in Chapter 1.

### Planned GrabPack additions
- Chapter 2: Green Hand — stored electrical charge and grapple/swing behavior.
- Chapter 3: Purple Rocket Hand — launch from purple jump pads; Orange Flare Hand — flare illumination and supported interactions.
- Chapter 4: Omni-Hand — compatible high-security scanners.
- Chapter 5: Pressure Hand and Conduct Hand — pressure and electrical interaction concepts.

### Planned map packs
- Chapter 2: Game Station, Musical Memory, Wack-a-Wuggy.
- Chapter 3: Playcare, Home Sweet Home, School, Playhouse.
- Chapter 4: Safe Haven, Prison.
- Chapter 5: chapter areas to be identified from the installed game assets.

**Porting limitation:** UE4SS Lua scripting can inspect and manipulate objects already available to the running game, but a new chapter map is a cooked Unreal level package with dependencies. Loading a level from another separately packaged game is not achieved by adding a Lua map name. It requires compatible assets, package mounting, dependency resolution, and a tested level-loading implementation. The catalog therefore marks these entries as pending rather than presenting fake teleport buttons. No proprietary game assets are bundled.
