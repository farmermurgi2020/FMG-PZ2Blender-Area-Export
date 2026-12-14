# Roadmap: FMG PZ2Blender Area Export
Stage: alpha
Current version: 0.1.2

Scope: export an in-game area (all floors: tiles, vehicles, ground items) to a text file for the PZ Scene Setup
Blender add-on; works in single player, on a hosted game and on a dedicated server.

## In progress
- [ ] RM-1 Export core: loaded tiles per floor with sprite, object type, tile flags, door/window state, room, overlays; vehicles; ground items; lights (0.1.2); progress over ticks (feature)
- [ ] RM-2 Area picking on the world map and with right-click corners in the world, export window with floors and name (feature)
- [ ] RM-3 Multiplayer: server writes the export for admins, progress and result sent back (feature)

## Planned
- [ ] RM-4 Workshop upload (Unlisted) for the dedicated-server test (release)

## Ideas
- [ ] RM-5 Corpses and zombies in the export (feature)

## Done

## Mod compatibility
| Mod | Workshop ID | Status | Notes | Work item |
|---|---|---|---|---|
| 6301 3D models for Viewpoint (used by the Blender importer) | 3810302175 | Compatible | Not needed in-game; the importer reads its model files | - |
