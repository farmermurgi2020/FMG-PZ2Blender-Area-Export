# FMG PZ2Blender Area Export

A Project Zomboid Build 42 mod that exports an area of the map to a text file, so it can be rebuilt in Blender with
the [PZ Scene Setup](https://github.com/farmermurgi2020/PZ-Scene-Setup) add-on ("Import area").

## Use
1. Pick an area:
   - world map: right-click > **PZ2Blender: export area**, then click two opposite corners; or
   - in the world: right-click a tile > **PZ2Blender area export** > **Corner 1 here**, then another tile > **Corner 2 here**.
2. In the window, set the floors (default: all) and a name, then **Export**.
3. The file is written to `Zomboid/Lua/FMGPZ2Blender/<name>.txt` on the machine that runs the world:
   your PC in single player, the server in multiplayer (admins only).

Only tiles the game has loaded are written, so stand in or next to the area. Max 300 x 300 tiles.

## What's in the file
Tab-separated text: a header (format version, game version, map, mod list, area), then one line per object (`O`:
position, floor, sprite, object type, tile flags, door/window state, room, overlay sprites), vehicle (`V`: script,
position, angles, skin, colour) ground item (`I`: type, position, turn, clothing texture variant) and light (`L`: the switch / lamp, switched on,
has power, `room` or `lamp`, colour, radius, light position, room), and an `end` line with counts. The room column is `<room name>@<x>,<y>,<z>#<building x>,<building y>` (`-1` outside).

## Status
0.1.2. Tested in single player (lights, ground items, basements: 2026-12-14) and a game hosted from this PC (0.1.1,
2026-12-13), Build 42.22. A dedicated server is not tested yet. Multiplayer needs the account's access level to be
`admin` (a custom role name doesn't pass the check yet).
