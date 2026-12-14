# FMG PZ2Blender Area Export: notes for Claude

General PZ Build 42 rules, workflow, publishing and guideline checks live in the `pz-b42-modding` skill. Load it for
any work here. This file only holds facts specific to this mod.

- **What it does**: pick a rectangle (world map or two right-clicked tiles), and the game that owns the world writes
  every loaded tile on every floor, plus vehicles and ground items, to `Zomboid/Lua/FMGPZ2Blender/<name>.txt`.
  The PZ Scene Setup Blender add-on (`C:\AI\PZ-Scene-Setup`, "Import area") reads it. Plan: that repo's
  `docs/step3_plan.md`.
- **Mod ID and network module**: `FMGPZ2BlenderAreaExport`. Never change them.
- **Who writes**: single player = the local game; multiplayer = the server (`server/` file, admin access level only),
  so the export holds the server's world. Dedicated (PineHosting): `.cache/Lua/FMGPZ2Blender/`.
- **Core in `shared/`** (`M.validate`, `M.start`, one job at a time, `COLUMNS_PER_TICK` columns per tick, pcall per
  tick). Only loaded squares are read; a column whose floor-0 square is missing counts as "not loaded".
  Floors are clamped to each chunk's `getMinLevel/getMaxLevel`.
- **File format** (`FORMAT = 1`, tab separated): header lines `FMGPZ2B`, `game`, `map`, `mods` (load order, `;`),
  `area x1 y1 x2 y2 z1 z2`, `columns ...`; then `O` objects, `V` vehicles, `I` ground items, `L` lights; last line `end` with
  counts, missing tiles and the floor range found. Change `FORMAT` and the Blender importer together.
- **Version**: `modversion=` in `42/mod.info` (currently 0.1.2).
- **Dedicated server**: every mod in `Mods=` must be on every player's PC, so the server test needs a Workshop
  upload first (Unlisted is fine). Single player and hosted work from `Zomboid\mods`.
- **GitHub**: repo `FMG-PZ2Blender-Area-Export`, branch `main` (visibility: owner to choose).

## Decisions
- 2026-12-13: Name "FMG PZ2Blender Area Export", its own repo. Why: owner's call.
- 2026-12-13: Exports must work in single player, on a hosted game and on a dedicated server (file fetched over SFTP
  by the Blender add-on). So in multiplayer the server writes the file. Rejected: client-only export.
- 2026-12-13: Area picking both on the world map and by right-clicking two tiles in the world. Why: owner's call.
- 2026-12-13: Access: single player always, multiplayer admin access level only (as FMG Vehicle Zoning).
- 2026-12-13: Ground items are always written (cheap); no option for them.
- 2026-12-13 (0.1.1): rooms are written as `name@x,y,z#bx,by` from the room's and building's defs: the game's room ID
  is a 17-digit number Lua's numbers can't hold exactly (0.1.0 merged neighbouring rooms). `I` lines also carry the
  item's turn (`InventoryItem.getWorldZRotation`; 0.1.1 asked the world object, which lacks it, so every turn was 0) and clothing texture variant (`getVisual():getTextureChoice()`, -1 if none).
- 2026-12-14 (0.1.2): `L` lines for every IsoLightSwitch (wall switches, lamps, porch and street lights): switched on
  (`isActivated`), has power (`haveElectricity` or `hasGridPower`), then each IsoLightSource it holds (colour, radius,
  position) as kind `lamp`; one with none and a `lightR` sprite property is a lamp from its sprite; else, in a room, a
  `room` switch. Room light rectangles (IsoRoomLight) have no Lua getters, so Blender lights the room's own tiles.
  FORMAT stays 1: older add-ons skip unknown line tags.
- 2026-12-14: first Workshop upload public (owner). The poster keeps Gemini's Blender logo in the "PZ 2 BLENDER" row
  (owner's choice, knowing Steam's no-other-brands rule). Inspiration text: the Thunderdome intro video.
