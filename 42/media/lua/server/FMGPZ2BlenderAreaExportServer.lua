-- FMG PZ2Blender Area Export: server side (hosted and dedicated multiplayer).
-- The server owns the world in multiplayer, so it reads the tiles and writes the file in its own Zomboid/Lua folder.
if not isServer() then return end

require "FMGPZ2BlenderAreaExport"

local MODULE = "FMGPZ2BlenderAreaExport"
local M = FMGPZ2BlenderAreaExport
local lastRequest = {}

local function reply(player, command, ok, message, percent)
    sendServerCommand(player, MODULE, command, { ok = ok, message = message, percent = percent or 0 })
end

Events.OnClientCommand.Add(function(module, command, player, args)
    if module ~= MODULE then return end
    if not player or player:getAccessLevel() ~= "admin" then
        M.log("refused " .. tostring(command) .. " from a non-admin: " .. tostring(player and player:getUsername()))
        return
    end
    if command ~= "export" then
        reply(player, "result", false, "Unknown command: " .. tostring(command))
        return
    end
    local user = player:getUsername()
    local now = getTimestampMs()
    if lastRequest[user] and now - lastRequest[user] < 2000 then
        reply(player, "result", false, "Wait a moment before exporting again.")
        return
    end
    lastRequest[user] = now
    local spec, err = M.validate(args)
    if not spec then
        reply(player, "result", false, err)
        return
    end
    M.log(user .. " asked for " .. spec.name)
    local ok, message = M.start(spec, function(kind, text, percent)
        reply(player, kind == "progress" and "progress" or "result", kind ~= "failed", text, percent)
    end)
    reply(player, ok and "progress" or "result", ok, message, 0)
end)
