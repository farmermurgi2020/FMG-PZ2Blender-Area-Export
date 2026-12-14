-- FMG PZ2Blender Area Export: shared core.
-- Reads every loaded tile in a rectangle (all floors), plus vehicles and ground items, and writes them to
-- Zomboid/Lua/FMGPZ2Blender/<name>.txt for the PZ Scene Setup Blender add-on.
-- Runs in the game that owns the world: single player locally, multiplayer on the server.

FMGPZ2BlenderAreaExport = FMGPZ2BlenderAreaExport or {}
local M = FMGPZ2BlenderAreaExport

M.MODULE = "FMGPZ2BlenderAreaExport"
M.FORMAT = 1                -- bump when the file layout changes (the Blender importer checks it)
M.FOLDER = "FMGPZ2Blender"  -- under Zomboid/Lua/
M.MAX_SIDE = 300            -- tiles per side
M.MIN_Z, M.MAX_Z = -32, 31  -- B42 level range
M.COLUMNS_PER_TICK = 150    -- x,y columns (all floors) per game tick
M.PROGRESS_MS = 1000

-- Tile flags written per object (only the ones set). Names from zombie.iso.SpriteDetails.IsoFlagType (42.22).
M.FLAGS = {
    "solidfloor", "FloorOverlay", "diamondFloor", "transparentFloor",
    "WallN", "WallW", "WallNW", "WallSE", "WallNTrans", "WallWTrans", "DoorWallN", "DoorWallW", "WallOverlay",
    "doorN", "doorW", "DoubleDoor1", "DoubleDoor2", "windowN", "windowW", "WindowN", "WindowW",
    "HoppableN", "HoppableW", "TallHoppableN", "TallHoppableW", "collideN", "collideW",
    "transparentN", "transparentW", "cutN", "cutW", "solid", "solidtrans", "halfheight",
    "FloorHeightOneThird", "FloorHeightTwoThirds", "vegitation", "canBeCut", "isEave",
    "attachedN", "attachedS", "attachedE", "attachedW", "attachedNW", "attachedSE", "attachedFloor",
    "attachedSurface", "attachedCeiling", "IsFloorAttached", "climbSheetN", "climbSheetW", "water",
}

local function log(text)
    print("[" .. M.MODULE .. "] " .. tostring(text))
end
M.log = log

local function clean(value)
    local s = tostring(value or "")
    s = s:gsub("[%c]", " ")
    return s
end

-- Cleans an export name into a safe file name (letters, digits, - and _), max 40 characters.
function M.cleanName(name)
    local s = tostring(name or ""):gsub("[^%w%-_]", "_"):gsub("_+", "_")
    s = s:sub(1, 40)
    if s == "" or s == "_" then s = "area" end
    return s
end

local function isInt(v)
    return type(v) == "number" and v == v and v == math.floor(v)
end

-- Checks a request table; returns a clean job description or nil, reason.
function M.validate(args)
    if type(args) ~= "table" then return nil, "Bad request." end
    for _, k in ipairs({ "x1", "y1", "x2", "y2", "z1", "z2" }) do
        if not isInt(args[k]) then return nil, "Corners and floors must be whole numbers." end
    end
    local x1, x2 = math.min(args.x1, args.x2), math.max(args.x1, args.x2)
    local y1, y2 = math.min(args.y1, args.y2), math.max(args.y1, args.y2)
    local z1, z2 = math.min(args.z1, args.z2), math.max(args.z1, args.z2)
    if x2 - x1 + 1 > M.MAX_SIDE or y2 - y1 + 1 > M.MAX_SIDE then
        return nil, "Area too big: max " .. M.MAX_SIDE .. " x " .. M.MAX_SIDE .. " tiles."
    end
    if z1 < M.MIN_Z or z2 > M.MAX_Z then
        return nil, "Floors must be between " .. M.MIN_Z .. " and " .. M.MAX_Z .. "."
    end
    return { x1 = x1, y1 = y1, x2 = x2, y2 = y2, z1 = z1, z2 = z2, name = M.cleanName(args.name) }
end

local function flagsOf(props)
    if not props then return "" end
    local out = {}
    for _, name in ipairs(M.FLAGS) do
        local flag = IsoFlagType[name]
        if flag and props:has(flag) then out[#out + 1] = name end
    end
    return table.concat(out, ",")
end

local function call(obj, method)
    local fn = obj[method]
    if not fn then return nil end
    return fn(obj)
end

local function stateOf(obj)
    local out = {}
    if call(obj, "IsOpen") then out[#out + 1] = "open" end
    if call(obj, "isLocked") then out[#out + 1] = "locked" end
    if instanceof(obj, "IsoWindow") then
        if call(obj, "isSmashed") then out[#out + 1] = "smashed" end
        if call(obj, "isGlassRemoved") then out[#out + 1] = "noglass" end
    end
    if call(obj, "isBarricaded") then out[#out + 1] = "barricaded" end
    return table.concat(out, ",")
end

-- Overlay and attached sprites (wall decals, signs, curtains drawn on the object), ";"-separated.
local function extrasOf(obj)
    local out = {}
    local overlay = obj:getOverlaySprite()
    if overlay and overlay:getName() then out[#out + 1] = overlay:getName() end
    local attached = obj:getAttachedAnimSprite()
    if attached then
        for i = 0, attached:size() - 1 do
            local inst = attached:get(i)
            local sprite = inst and inst:getParentSprite()
            if sprite and sprite:getName() then out[#out + 1] = sprite:getName() end
        end
    end
    return table.concat(out, ";")
end

local function modList()
    local mods = getActivatedMods()
    local out = {}
    if mods then
        for i = 0, mods:size() - 1 do out[#out + 1] = clean(mods:get(i)) end
    end
    return table.concat(out, ";")
end

-- Room key: "<name>@<x>,<y>,<z>#<building x>,<building y>" from the room's and building's defs (whole numbers).
-- The game's room ID is a 17-digit number that Lua's numbers can't hold exactly, so neighbouring rooms came out the
-- same in 0.1.0. "-1" outside.
local function roomKey(sq)
    local ok, key = pcall(function()
        local room = sq:getRoom()
        if not room then return "-1" end
        local def = room:getRoomDef()
        if not def then return "-1" end
        local key = string.format("%s@%d,%d,%d", tostring(def:getName() or "room"), def:getX(), def:getY(), def:getZ())
        local b = room:getBuilding()
        local bdef = b and b:getDef()
        if bdef then key = key .. string.format("#%d,%d", bdef:getX(), bdef:getY()) end
        return key
    end)
    return ok and key or "-1"
end

-- Lights: one "L" line per light a switch / lamp / street light gives off:
-- L x y z sprite switchedOn powered kind(room|lamp) r g b radius lightX lightY lightZ room
-- A room switch has no light sources of its own (the game lights its room's ceiling rectangles), so it is written
-- as kind "room" with the switch's room key; lamps, porch and street lights write each light source they hold, or
-- the sprite's own light colour and radius when they hold none yet.
local function writeLights(job, sq, obj, name, room)
    local ok, err = pcall(function()
        local x, y, z = sq:getX(), sq:getY(), sq:getZ()
        local on = obj:isActivated() and 1 or 0
        local okP, hasPower = pcall(function() return sq:haveElectricity() or sq:hasGridPower() end)
        local powered = (okP and hasPower) and 1 or 0
        local lights = obj:getLights()
        local w = job.writer
        local n = lights and lights:size() or 0
        if n > 0 then
            for i = 0, n - 1 do
                local l = lights:get(i)
                w:write(string.format("L\t%d\t%d\t%d\t%s\t%d\t%d\tlamp\t%.3f\t%.3f\t%.3f\t%d\t%d\t%d\t%d\t%s\n",
                    x, y, z, clean(name), on, powered, l:getR(), l:getG(), l:getB(), l:getRadius(),
                    l:getX(), l:getY(), l:getZ(), room))
                job.lights = job.lights + 1
            end
            return
        end
        local props = obj:getSprite() and obj:getSprite():getProperties()
        local r = props and tonumber(props:get("lightR"))
        if r then
            w:write(string.format("L\t%d\t%d\t%d\t%s\t%d\t%d\tlamp\t%.3f\t%.3f\t%.3f\t%d\t%d\t%d\t%d\t%s\n",
                x, y, z, clean(name), on, powered, r / 255, (tonumber(props:get("lightG")) or 255) / 255,
                (tonumber(props:get("lightB")) or 255) / 255, tonumber(props:get("LightRadius")) or 10, x, y, z, room))
        elseif room ~= "-1" then
            w:write(string.format("L\t%d\t%d\t%d\t%s\t%d\t%d\troom\t1\t1\t1\t0\t%d\t%d\t%d\t%s\n",
                x, y, z, clean(name), on, powered, x, y, z, room))
        else
            return
        end
        job.lights = job.lights + 1
    end)
    if not ok then log("light at " .. sq:getX() .. "," .. sq:getY() .. "," .. sq:getZ() .. " not read: " .. tostring(err)) end
end

local function writeSquare(job, sq)
    local w = job.writer
    local x, y, z = sq:getX(), sq:getY(), sq:getZ()
    local room = clean(roomKey(sq))
    local objects = sq:getObjects()
    for i = 0, objects:size() - 1 do
        local obj = objects:get(i)
        if instanceof(obj, "IsoWorldInventoryObject") then
            local item = obj:getItem()
            if item then
                -- turn (degrees about the vertical) and the clothing texture variant, -1 when the item has none
                -- the turn lives on the item (InventoryItem.getWorldZRotation, as the game's placement UI reads it);
                -- methods are checked before calling: debug mode logs errors even inside pcall
                local okR, rot = item.getWorldZRotation ~= nil, 0
                if okR then rot = item:getWorldZRotation() end
                local okT, tex = item.getVisual ~= nil, -1
                if okT then
                    local v = item:getVisual()
                    tex = (v and v.getTextureChoice) and v:getTextureChoice() or -1
                end
                w:write(string.format("I\t%s\t%.3f\t%.3f\t%.3f\t%.1f\t%d\n", clean(item:getFullType()),
                    obj:getWorldPosX(), obj:getWorldPosY(), obj:getWorldPosZ(),
                    okR and tonumber(rot) or 0, okT and tonumber(tex) or -1))
                job.items = job.items + 1
            end
        else
            local sprite = obj:getSprite()
            local name = sprite and sprite:getName()
            if name then
                w:write(table.concat({ "O", x, y, z, clean(name), clean(obj:getObjectName()),
                    clean(sprite:getType()), flagsOf(sprite:getProperties()), stateOf(obj), room,
                    clean(extrasOf(obj)) }, "\t") .. "\n")
                job.objects = job.objects + 1
                if instanceof(obj, "IsoLightSwitch") then writeLights(job, sq, obj, name, room) end
            end
        end
    end
    local moving = sq:getMovingObjects()
    for i = 0, moving:size() - 1 do
        local v = moving:get(i)
        if v and instanceof(v, "BaseVehicle") and not job.seen[v] then
            job.seen[v] = true
            local vx, vy = v:getX(), v:getY()
            if vx >= job.x1 and vx < job.x2 + 1 and vy >= job.y1 and vy < job.y2 + 1 then
                w:write(string.format("V\t%s\t%.3f\t%.3f\t%.3f\t%.2f\t%.2f\t%.2f\t%d\t%.3f\t%.3f\t%.3f\n",
                    clean(v:getScriptName()), vx, vy, v:getZ(), v:getAngleX(), v:getAngleY(), v:getAngleZ(),
                    v:getSkinIndex(), v:getColorHue(), v:getColorSaturation(), v:getColorValue()))
                job.vehicles = job.vehicles + 1
            end
        end
    end
end

local function doColumn(job, x, y)
    local cell = getCell()
    local base = cell:getGridSquare(x, y, 0)
    if not base then
        job.missing = job.missing + 1
        return
    end
    local z1, z2 = job.z1, job.z2
    local chunk = base:getChunk()
    if chunk then
        z1 = math.max(z1, chunk:getMinLevel())
        z2 = math.min(z2, chunk:getMaxLevel())
    end
    for z = z1, z2 do
        local sq = (z == 0) and base or cell:getGridSquare(x, y, z)
        if sq then
            if z < job.zLow then job.zLow = z end
            if z > job.zHigh then job.zHigh = z end
            writeSquare(job, sq)
        end
    end
end

local function summary(job)
    local total = (job.x2 - job.x1 + 1) * (job.y2 - job.y1 + 1)
    local text = string.format("%s: %d objects, %d vehicles, %d ground items, %d lights, floors %s to %s.",
        job.name, job.objects, job.vehicles, job.items, job.lights,
        job.zHigh >= job.zLow and job.zLow or "-", job.zHigh >= job.zLow and job.zHigh or "-")
    if job.missing > 0 then
        text = text .. string.format(" %d of %d tiles were not loaded: stand closer and export again.", job.missing, total)
    end
    return text
end

local function finish(job, ok, message)
    if job.writer then
        if ok then
            job.writer:write(string.format("end\t%d\t%d\t%d\t%d\t%d\t%d\n", job.objects, job.vehicles, job.items,
                job.missing, job.zHigh >= job.zLow and job.zLow or 0, job.zHigh >= job.zLow and job.zHigh or 0))
        end
        pcall(function() job.writer:close() end)
        job.writer = nil
    end
    M.job = nil
    Events.OnTick.Remove(M.onTick)
    log((ok and "done " or "failed ") .. message)
    job.report(ok and "done" or "failed", message, 100)
end

function M.onTick()
    local job = M.job
    if not job then
        Events.OnTick.Remove(M.onTick)
        return
    end
    local ok, err = pcall(function()
        local n = 0
        while n < M.COLUMNS_PER_TICK and job.y <= job.y2 do
            doColumn(job, job.x, job.y)
            n = n + 1
            job.x = job.x + 1
            if job.x > job.x2 then
                job.x = job.x1
                job.y = job.y + 1
            end
        end
    end)
    if not ok then
        finish(job, false, job.name .. ": stopped by an error: " .. tostring(err))
        return
    end
    if job.y > job.y2 then
        finish(job, true, summary(job) .. " File: Lua/" .. job.path)
        return
    end
    local now = getTimestampMs()
    if now - job.lastProgress >= M.PROGRESS_MS then
        job.lastProgress = now
        local rows = job.y2 - job.y1 + 1
        local pct = math.floor((job.y - job.y1) * 100 / rows)
        job.report("progress", string.format("%s: %d%% (%d objects so far)", job.name, pct, job.objects), pct)
    end
end

-- Starts an export. report(kind, message, percent) is called with "progress", "done" or "failed".
function M.start(spec, report)
    if M.job then return false, "An export is already running (" .. M.job.name .. ")." end
    local job = {}
    for k, v in pairs(spec) do job[k] = v end
    job.report = report
    job.path = M.FOLDER .. "/" .. spec.name .. ".txt"
    job.x, job.y = spec.x1, spec.y1
    job.objects, job.vehicles, job.items, job.missing, job.lights = 0, 0, 0, 0, 0
    job.zLow, job.zHigh = 999, -999
    job.seen = {}
    job.lastProgress = getTimestampMs()
    local ok, writer = pcall(getFileWriter, job.path, true, false)
    if not ok or not writer then return false, "Could not write Lua/" .. job.path end
    job.writer = writer
    local okHeader, err = pcall(function()
        writer:write("FMGPZ2B\t" .. M.FORMAT .. "\n")
        writer:write("game\t" .. clean(getCore():getVersion()) .. "\n")
        writer:write("map\t" .. clean(getWorld():getMap()) .. "\n")
        writer:write("mods\t" .. modList() .. "\n")
        writer:write(string.format("area\t%d\t%d\t%d\t%d\t%d\t%d\n", job.x1, job.y1, job.x2, job.y2, job.z1, job.z2))
        writer:write("columns\tO\tx\ty\tz\tsprite\tobject\ttype\tflags\tstate\troom\textras\n")
        writer:write("columns\tV\tscript\tx\ty\tz\tangleX\tangleY\tangleZ\tskin\thue\tsaturation\tvalue\n")
        writer:write("columns\tI\titem\tx\ty\tz\trot\ttex\n")
        writer:write("columns\tL\tx\ty\tz\tsprite\ton\tpowered\tkind\tr\tg\tb\tradius\tlightX\tlightY\tlightZ\troom\n")
    end)
    if not okHeader then
        pcall(function() writer:close() end)
        return false, "Could not write the file header: " .. tostring(err)
    end
    M.job = job
    Events.OnTick.Add(M.onTick)
    log(string.format("start %s: %d,%d to %d,%d floors %d to %d", job.name, job.x1, job.y1, job.x2, job.y2, job.z1, job.z2))
    return true, "Exporting " .. job.name .. "..."
end
