-- FMG PZ2Blender Area Export: client window and area picking (world map and in the world).
require "ISUI/ISCollapsableWindow"
require "ISUI/Maps/ISWorldMap"
require "ISUI/ISContextMenu"
require "ISUI/ISRichTextPanel"
require "FMGPZ2BlenderAreaExport"

local MODULE = "FMGPZ2BlenderAreaExport"
local M = FMGPZ2BlenderAreaExport
local Window = ISCollapsableWindow:derive("FMGPZ2BlenderAreaExportWindow")
local window

-- Single player: always. Multiplayer: admins only (the server checks again).
local function allowed()
    if not isClient() then return true end
    return getAccessLevel() == "admin"
end

local function bounds(a, b)
    return {
        x1 = math.min(a.x, b.x), y1 = math.min(a.y, b.y),
        x2 = math.max(a.x, b.x), y2 = math.max(a.y, b.y),
    }
end

function Window:createChildren()
    ISCollapsableWindow.createChildren(self)
    local top = self:titleBarHeight() + 8
    local font = getTextManager():getFontHeight(UIFont.Small)
    local row = math.max(26, font + 8)

    self.cornerLabel = ISLabel:new(10, top, font, "", 1, 1, 1, 1, UIFont.Small, true)
    self:addChild(self.cornerLabel)
    top = top + row

    self:addChild(ISLabel:new(10, top + 4, font, "Floors from", 1, 1, 1, 1, UIFont.Small, true))
    self.zFrom = ISTextEntryBox:new(tostring(M.MIN_Z), 100, top, 50, row - 4)
    self.zFrom:initialise()
    self:addChild(self.zFrom)
    self:addChild(ISLabel:new(160, top + 4, font, "to", 1, 1, 1, 1, UIFont.Small, true))
    self.zTo = ISTextEntryBox:new(tostring(M.MAX_Z), 184, top, 50, row - 4)
    self.zTo:initialise()
    self:addChild(self.zTo)
    top = top + row

    self:addChild(ISLabel:new(10, top + 4, font, "Name", 1, 1, 1, 1, UIFont.Small, true))
    self.nameEntry = ISTextEntryBox:new("area", 100, top, 200, row - 4)
    self.nameEntry:initialise()
    self:addChild(self.nameEntry)
    top = top + row + 4

    self.pickButton = ISButton:new(10, top, 140, row, "Pick on map", self, Window.onPickMap)
    self.pickButton:initialise()
    self:addChild(self.pickButton)
    self.exportButton = ISButton:new(160, top, 140, row, "Export", self, Window.onExport)
    self.exportButton:initialise()
    self:addChild(self.exportButton)
    top = top + row + 6

    self.status = ISRichTextPanel:new(10, top, self.width - 20, self.height - top - 8)
    self.status.background = false
    self.status.border = false
    self.status.clip = true
    self.status.autosetheight = false
    self.status.marginLeft = 0
    self.status.marginTop = 2
    self.status:initialise()
    self:addChild(self.status)
    self:refreshCorners()
    self:setStatus("Pick two corners: on the world map, or right-click tiles in the world > PZ2Blender.")
end

function Window:setStatus(text)
    self.status:setText(text or "")
    self.status:paginate()
end

function Window:refreshCorners()
    local text
    if self.corner1 and self.corner2 then
        local b = bounds(self.corner1, self.corner2)
        text = string.format("Area %d,%d to %d,%d (%d x %d tiles)", b.x1, b.y1, b.x2, b.y2,
            b.x2 - b.x1 + 1, b.y2 - b.y1 + 1)
    elseif self.corner1 or self.corner2 then
        local c = self.corner1 or self.corner2
        text = string.format("Corner %d: %d,%d - pick the other corner", self.corner1 and 1 or 2, c.x, c.y)
    else
        text = "No area picked yet"
    end
    self.cornerLabel:setName(text)
end

function Window:setCorner(which, x, y)
    self["corner" .. which] = { x = math.floor(x), y = math.floor(y) }
    self:refreshCorners()
end

function Window:onPickMap()
    local map = self.map
    if not map or not map:isVisible() then
        self:setStatus("Open the world map (M) and press Pick on map again, or right-click tiles in the world > PZ2Blender.")
        return
    end
    map.fmgP2BPicking = true
    map.fmgP2BCursor = nil
    self.corner1, self.corner2 = nil, nil
    self:refreshCorners()
    self:setStatus("Click two opposite corners on the map.")
end

function Window:onExport()
    if not self.corner1 or not self.corner2 then
        self:setStatus("Pick both corners first.")
        return
    end
    local b = bounds(self.corner1, self.corner2)
    local args = {
        x1 = b.x1, y1 = b.y1, x2 = b.x2, y2 = b.y2,
        z1 = tonumber(self.zFrom:getText()), z2 = tonumber(self.zTo:getText()),
        name = self.nameEntry:getText(),
    }
    local spec, err = M.validate(args)
    if not spec then
        self:setStatus(err)
        return
    end
    if isClient() then
        local player = getSpecificPlayer(0)
        if not player then return end
        sendClientCommand(player, MODULE, "export", args)
        self.pendingAt = getTimestampMs()
        self:setStatus("Sent to the server...")
        return
    end
    local ok, message = M.start(spec, function(kind, text)
        if window then window:setStatus(text) end
    end)
    self:setStatus(message)
end

function Window:render()
    ISCollapsableWindow.render(self)
    local player = getSpecificPlayer(0)
    local a = self.corner1 or self.corner2
    local b = self.corner2 or self.corner1
    if player and a then
        local area = bounds(a, b or a)
        addAreaHighlightForPlayer(0, area.x1, area.y1, area.x2 + 1, area.y2 + 1, math.floor(player:getZ()),
            0.1, 0.5, 1.0, 0.35)
    end
end

function Window:close()
    ISCollapsableWindow.close(self)
    if self.map then self.map.fmgP2BPicking = false end
    self:removeFromUIManager()
    window = nil
end

function Window:new(x, y)
    local o = ISCollapsableWindow.new(self, x, y, 320, 230)
    o.title = "PZ2Blender Area Export"
    o.resizable = false
    return o
end

local function openWindow()
    if not window then
        window = Window:new(80, 120)
        window:initialise()
        window:addToUIManager()
        window:setAlwaysOnTop(true)
    end
    window:setVisible(true)
    return window
end

-- World map: right-click > PZ2Blender: export area (starts picking), click two corners, rectangle drawn on the map.
local function drawMapArea(map)
    if not window or window.map ~= map then return end
    local a = window.corner1
    local b = window.corner2 or (map.fmgP2BPicking and map.fmgP2BCursor)
    if not a or not b then return end
    local area = bounds(a, b)
    local pts = { { area.x1, area.y1 }, { area.x2 + 1, area.y1 }, { area.x2 + 1, area.y2 + 1 }, { area.x1, area.y2 + 1 } }
    local ui = {}
    for i, p in ipairs(pts) do
        ui[i] = { map.mapAPI:worldToUIX(p[1], p[2]), map.mapAPI:worldToUIY(p[1], p[2]) }
    end
    map:drawPolygon(nil, ui[1][1], ui[1][2], ui[2][1], ui[2][2], ui[3][1], ui[3][2], ui[4][1], ui[4][2],
        0.1, 0.5, 1.0, 0.25)
    for i = 1, 4 do
        local n = ui[i % 4 + 1]
        map.javaObject:DrawLine(nil, ui[i][1], ui[i][2], n[1], n[2], 4, 0.1, 0.5, 1.0, 0.95)
    end
end

local function installMapHooks()
    if ISWorldMap.fmgP2BHooksInstalled then return end
    ISWorldMap.fmgP2BHooksInstalled = true

    local originalMouseDown = ISWorldMap.onMouseDown
    local originalMouseUp = ISWorldMap.onMouseUp
    local originalMouseMove = ISWorldMap.onMouseMove
    local originalPrerender = ISWorldMap.prerender
    local originalRightMouseUp = ISWorldMap.onRightMouseUp
    local originalContextGet = ISContextMenu.get
    local lastContextMenu

    ISContextMenu.get = function(...)
        lastContextMenu = originalContextGet(...)
        return lastContextMenu
    end
    ISWorldMap.onMouseDown = function(self, x, y)
        if self.fmgP2BPicking then return true end
        return originalMouseDown(self, x, y)
    end
    ISWorldMap.onMouseUp = function(self, x, y)
        if self.fmgP2BPicking and window then
            local wx, wy = self.mapAPI:uiToWorldX(x, y), self.mapAPI:uiToWorldY(x, y)
            if not window.corner1 then
                window:setCorner(1, wx, wy)
                window:setStatus("First corner set. Click the opposite corner.")
            else
                window:setCorner(2, wx, wy)
                self.fmgP2BPicking = false
                window:setStatus("Area picked. Set floors and a name, then Export. Stand in or next to the area: only loaded tiles are written.")
            end
            return true
        end
        return originalMouseUp(self, x, y)
    end
    ISWorldMap.onMouseMove = function(self, dx, dy)
        if self.fmgP2BPicking then
            local mx, my = self:getMouseX(), self:getMouseY()
            self.fmgP2BCursor = { x = math.floor(self.mapAPI:uiToWorldX(mx, my)), y = math.floor(self.mapAPI:uiToWorldY(mx, my)) }
        end
        return originalMouseMove(self, dx, dy)
    end
    ISWorldMap.prerender = function(self)
        originalPrerender(self)
        drawMapArea(self)
    end
    ISWorldMap.onRightMouseUp = function(self, x, y)
        lastContextMenu = nil
        local result = originalRightMouseUp(self, x, y)
        if allowed() and lastContextMenu then
            lastContextMenu:addOption("PZ2Blender: export area", self, function(map)
                local w = openWindow()
                w.map = map
                w:onPickMap()
            end)
        end
        return result
    end
end

Events.OnGameStart.Add(installMapHooks)

-- In the world: right-click a tile > PZ2Blender > corner 1 / corner 2 / open the window.
Events.OnFillWorldObjectContextMenu.Add(function(playerNum, context, worldobjects, test)
    if test or not allowed() then return end
    local square
    for _, obj in ipairs(worldobjects) do
        square = obj:getSquare()
        if square then break end
    end
    if not square then return end
    local x, y = square:getX(), square:getY()
    local parent = context:addOption("PZ2Blender area export")
    local sub = ISContextMenu:getNew(context)
    context:addSubMenu(parent, sub)
    sub:addOption(string.format("Corner 1 here (%d,%d)", x, y), nil, function()
        local w = openWindow()
        w:setCorner(1, x, y)
    end)
    sub:addOption(string.format("Corner 2 here (%d,%d)", x, y), nil, function()
        local w = openWindow()
        w:setCorner(2, x, y)
    end)
    sub:addOption("Open export window", nil, openWindow)
end)

Events.OnServerCommand.Add(function(module, command, args)
    if module ~= MODULE or not window or type(args) ~= "table" then return end
    window.pendingAt = nil
    window:setStatus(args.message or "")
end)

Events.OnTick.Add(function()
    if window and window.pendingAt and getTimestampMs() - window.pendingAt > 15000 then
        window.pendingAt = nil
        window:setStatus("No server reply after 15 seconds. Check the server console for FMGPZ2BlenderAreaExport lines.")
    end
end)
