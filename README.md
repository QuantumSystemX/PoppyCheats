# PoppyCheats

An in-process mod DLL project for **Poppy Playtime Chapter 1 (Steam)**.

## Current status

**Version:** 0.1.0  
**Stage:** project bootstrap  
**Target architecture:** Windows x64  
**Game engine:** Unreal Engine 4.27 is the current working target; confirm against the installed game before engine-specific integration.

## Development environment

- Visual Studio 2026
- MSVC 14.44.35207 (compiler 19.44.35230)
- CMake
- Windows 10/11 SDK

## Build

Open a Visual Studio Developer Command Prompt and run:

```bat
cmake -S . -B build -A x64
cmake --build build --config Release
```

The output DLL is written to the build configuration output directory.

## Initial milestone

- [x] Establish repository and source layout
- [ ] Build and verify the bootstrap DLL locally
- [ ] Confirm the game's actual module/engine details
- [ ] Select and validate the Unreal integration/loader
- [ ] Add the F4 in-game menu
- [ ] Implement features incrementally with in-game tests

## Safety

This project is intended for offline/single-player experimentation. The bootstrap currently does not modify game memory, patch game code, or implement cheat features. Do not install unverified binaries into the game directory.
