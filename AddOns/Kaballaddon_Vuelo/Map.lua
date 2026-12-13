-- Plan de Vuelo: en el mapa del mundo, los puntos de vuelo de tu facción que aún no has descubierto
-- (con el icono del maestro de vuelo). Se activa y desactiva en la página del módulo o con /kb vuelo mapa.
local ADDON, ns = ...
local K = Kaballaddon
local L = function(s) return ns.L(s) end

local overlay, pins = nil, {}
local PIN_SIZE = 20

local function Canvas()
    local wm = WorldMapFrame
    return wm and wm.ScrollContainer and wm.ScrollContainer.Child
end

local function Pin(i)
    local p = pins[i]
    if p then return p end
    p = CreateFrame("Frame", nil, overlay)
    p:SetSize(PIN_SIZE, PIN_SIZE)
    p:EnableMouse(true)
    p.icon = p:CreateTexture(nil, "OVERLAY")
    p.icon:SetAllPoints()
    p.icon:SetTexture(ns.ICON)
    p.icon:SetVertexColor(0.75, 0.75, 0.75)
    p.icon:SetDesaturated(true)
    p:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(ns.Place(self.name), 1, 0.82, 0)
        GameTooltip:AddLine(self.name, 0.8, 0.8, 0.8)
        GameTooltip:AddLine(L("Punto de vuelo sin descubrir"), 1, 0.4, 0.4)
        GameTooltip:AddLine(L("Habla con su maestro de vuelo para poder volar aquí."), 1, 1, 1, true)
        GameTooltip:Show()
    end)
    p:SetScript("OnLeave", function() GameTooltip:Hide() end)
    pins[i] = p
    return p
end

-- Puntos de este mapa: los que da el juego para él o, si no da ninguno (continentes), proyectados
local function NodesOn(mapID)
    local list = ns.MapNodes(mapID)
    if #list > 0 then return list end
    if not (C_Map and C_Map.GetMapPosFromWorldPos and CreateVector2D) then return list end
    for _, n in ipairs(ns.AllNodes().list) do
        if n.wx and n.cont then
            local ok, _, pos = pcall(C_Map.GetMapPosFromWorldPos, n.cont, CreateVector2D(n.wx, n.wy), mapID)
            local x, y
            if ok and type(pos) == "table" then
                x, y = pos.x, pos.y
                if (x == nil or y == nil) and pos.GetXY then x, y = pos:GetXY() end
            end
            if x and y and x > 0 and x < 1 and y > 0 and y < 1 then
                list[#list + 1] = { name = n.name, key = n.key, x = x, y = y }
            end
        end
    end
    return list
end

function ns.RefreshMap()
    if not overlay then return end
    for _, p in ipairs(pins) do p:Hide() end
    local wm = WorldMapFrame
    if not (ns.db and ns.db.opts.unknown and wm and wm:IsShown() and ns.Scanned()) then return end
    local mapID = wm.GetMapID and wm:GetMapID()
    if not mapID then return end
    local w, h = overlay:GetWidth(), overlay:GetHeight()
    if not (w and h) or w <= 0 or h <= 0 then return end
    local scale = 1
    if wm.GetCanvasScale then
        local ok, s = pcall(wm.GetCanvasScale, wm)
        if ok and s and s > 0 then scale = 1 / s end
    end
    local i = 0
    for _, n in ipairs(NodesOn(mapID)) do
        if not ns.Known(n.name) then
            i = i + 1
            local p = Pin(i)
            p.name = n.name
            p:SetScale(scale)
            p:ClearAllPoints()
            p:SetPoint("CENTER", overlay, "TOPLEFT", n.x * w / scale, -n.y * h / scale)
            p:Show()
        end
    end
end

function ns.InitMap()
    local canvas = Canvas()
    if not canvas then return end
    overlay = CreateFrame("Frame", nil, canvas)
    overlay:SetAllPoints(canvas)
    overlay:SetFrameLevel(canvas:GetFrameLevel() + 2000)
    local wm = WorldMapFrame
    local function Later() K.After(0, function() ns.RefreshMap() end) end
    wm:HookScript("OnShow", Later)
    if wm.OnMapChanged then hooksecurefunc(wm, "OnMapChanged", Later) end
    if wm.OnCanvasScaleChanged then hooksecurefunc(wm, "OnCanvasScaleChanged", function() ns.RefreshMap() end) end
    overlay:SetScript("OnSizeChanged", Later)
end
