# PoppyCheats

In-game single-player mod for **Poppy Playtime Chapter 1 (Steam)**.

## Version 0.1.1

This repository uses UE4SS as the Unreal Engine integration layer. UE4SS provides the injected runtime DLL; PoppyCheats is the Lua mod loaded by that runtime. This avoids shipping a standalone DLL with no game-specific Unreal bindings.

### Included in this development build

- F4 in-game menu (ModMenu framework)
- God Mode: blocks standard Unreal damage and disables normal damage reception on the current player pawn
- Fly / No Clip: disables pawn collision and switches CharacterMovement to Flying
- Super Speed: multiplies walk and fly speeds by 3
- Save Position / Teleport to Saved Position
- Pacify Huggy Wuggy: disables collision for matching enemy pawn/character actors
- Enemy scan and UE4SS log output

### Important limitations

- God Mode cannot guarantee protection from scripted death sequences or direct level transitions.
- Enemy matching currently targets names containing Huggy or Wuggy; helper actors are filtered to reduce puzzle breakage.
- Infinite stamina is not included: the presence and property name of a stamina system in Chapter 1 have not been verified.
- Teleport and movement properties are guarded at runtime, but must be validated against the installed game build.
- The menu requires the separate ModMenu shared framework.
- This is a UE4SS Lua mod, not a standalone PoppyCheats.dll. UE4SS supplies the injected DLL runtime.

## Dependencies

1. RE-UE4SS 4.0.0 (or a compatible build): https://github.com/UE4SS-RE/RE-UE4SS/releases
2. ModMenu shared runtime (MIT): https://github.com/mattdavida/ue4ss-ModMenu/releases

Install UE4SS into the game's Poppy Playtime\Binaries\Win64 folder beside Poppy_Playtime-Win64-Shipping.exe. Install the ModMenu release archive into Binaries\Win64\Mods\ so that Mods\shared\ModMenu\ModMenu.lua exists.

Copy this repository's Mods\PoppyCheats folder into Binaries\Win64\Mods\PoppyCheats. Add PoppyCheats : 1 to the existing Binaries\Win64\Mods\mods.txt. Do not overwrite other entries in mods.txt.

## Build / package

The Lua mod does not need CMake compilation. The legacy CMake target remains a native bootstrap experiment and is not the runtime required by this UE4SS-based mod. The game integration is performed by UE4SS.

## Project status

- [x] Repository structure and UE4SS integration approach
- [x] F4 menu layout and feature registration
- [x] Player feature module
- [x] Enemy pacification module
- [ ] Validate UE4SS compatibility against the user's installed Chapter 1 build
- [ ] Confirm actual Huggy actor names from runtime log
- [ ] Add further game-specific features after actor/property discovery

All runtime behavior remains unverified until tested in the target game.
