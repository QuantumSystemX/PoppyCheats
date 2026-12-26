# PoppyCheats 0.1.21 — static bug-fix ledger

This ledger records 50 concrete defect conditions addressed by the 0.1.21 source audit.
These are code-level defects / unsafe edge cases found by inspection; they are **not**
claims that 50 failures were reproduced in a live Poppy Playtime session.

## Player and menu state

1. Guarded Pawn:IsValid() in player lookup so a stale UObject wrapper cannot escape the protected call.
2. Prevented fallback to the previously possessed pawn while a valid controller is between pawns during respawn.
3. Removed the global Controller:Possess hook because it can run for AI controllers, not only the player.
4. Added explicit diagnostics when the player respawn hook cannot be registered.
5. Added per-feature failure reporting when active player settings are reapplied to a new pawn.
6. Protected the world actor counter's per-actor validity check.
7. Preserved the previous saved teleport point when a new position capture fails.
8. Restored No Clip after a failed collision-toggle transition only when No Clip was active before the transition.
9. Restricted movement-value writes to the properties actually supported by the menu.
10. Restricted movement reset calls to the supported property set.

## Movement, teleport and camera

11. Rejected NaN speed multipliers.
12. Rejected infinite speed multipliers.
13. Added an upper safety bound for direct speed API calls.
14. Rejected non-finite captured MaxWalkSpeed baselines.
15. Rejected non-finite captured MaxFlySpeed baselines.
16. Rejected overflowed calculated walk/fly speeds before assignment.
17. Preserved the walk-speed baseline if rollback fails.
18. Preserved the fly-speed baseline if rollback fails.
19. Rejected non-finite direct movement values.
20. Required JumpMaxCount to be an integer.
21. Bounded JumpMaxCount to a safe positive range.
22. Bounded AirControl to a finite non-negative range.
23. Restricted multiplier writes to JumpZVelocity and GravityScale.
24. Rejected non-finite movement multipliers.
25. Rejected negative or excessive movement multipliers.
26. Rejected non-finite computed movement values.
27. Rejected non-finite teleport coordinates.
28. Required K2_SetActorLocation to explicitly confirm success.
29. Rejected non-finite coordinates read back from the pawn.
30. Rejected non-finite FOV values.
31. Bounded FOV requests to a valid camera range.
32. Validated the captured original FOV before storing it.
33. Made Reset FOV fail explicitly when no original FOV was captured.
34. Retained the original No Clip movement mode if the movement component is unavailable during restore.
35. Made No Clip rollback restore collision and movement mode independently, retaining any baseline whose rollback fails.

## Visuals and diagnostics

36. Required a boolean argument for player visibility changes.
37. Required a boolean argument for player collision changes.
38. Rejected non-finite forward-teleport distances.
39. Bounded forward-teleport distance to prevent extreme accidental jumps.
40. Validated the pawn location and forward vector before calculating a destination.
41. Required forward teleport to receive an explicit successful engine result.
42. Validated the current yaw before resetting player rotation.
43. Required the rotation operation to explicitly confirm success.
44. Rejected non-finite player scale values.
45. Bounded direct player scale requests.
46. Validated the captured original scale vector.
47. Rejected overflowed calculated scale components.
48. Required a boolean argument for actor tick changes.
49. Deduplicated actors returned by overlapping class scans and bounded printed results.
50. Fixed nil UObject-address fallbacks so unrelated wrappers are not all grouped under the string "nil".

## Additional enemy and world-scan hardening

The same audit also made enemy-name matching case-insensitive, removed duplicate Pawn/Character
enumeration, made pacification fail when no candidates are found, preserved previously tracked
enemy state during a failed repeated pacify operation, and allowed hidden/frozen states to be
restored from retained actor references even when those actors no longer appear in the live scan.
It also added a cached actor registry: one initial FindAllOf snapshot, incremental Actor notifications,
IsA-based class filtering, and reuse by world, enemy, GrabPack and diagnostic scans. This avoids
repeating the very slow global object-array scan on every button press. Respawn and spawn-triggered
writes are queued through ExecuteInGameThread. World scan output and limits are bounded, nearby
scan radii are validated, nearby/nearest/inspect results are deduplicated, invalid distances are
rejected, enemy teleport destinations are spread, and one Pawn notification covers Character
subclasses. The API audit also replaced non-reflected native calls for movement, damage state,
visibility, rotation inspection and FOV with reflected properties/components.

## Verification status

- Lua 5.4 syntax validation: passed in GitHub Actions for the 0.1.21 source snapshot; the workflow checks every Lua script.
- Static source review: completed for the current Lua modules.
- UE4SS runtime load: not run here.
- Poppy Playtime Chapter 1 gameplay tests: not run here.
- C++ bootstrap build: not run here.

A successful syntax check does not prove that game-specific reflected properties, function
signatures, or gameplay behavior work in the installed game build.
