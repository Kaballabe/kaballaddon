-- Plan de Oficios: filtro de recolección. Un botón de Kaballaddon (la caballa) en el mapa grande y otro,
-- pequeño, en el borde del minimapa. Abren el mismo menú: qué se ve en cada sitio (todo, solo lo
-- descubierto, solo lo que puedes recoger, solo lo que te interesa o nada), tipos de nodo, estilo de los
-- iconos del minimapa, tamaño y ruta. También está en el menú del botón de la caballa de Kaballaddon.
local ADDON, ns = ...

local LOGO = "Interface\\AddOns\\Kaballaddon\\Media\\logo"

local VIEW_TEXT = {
    all = "Todo (también los puntos posibles)",
    found = "Solo lo descubierto",
    gather = "Solo lo que puedo recoger",
    wanted = "Solo lo que me interesa ahora",
    none = "Nada",
}
local VIEW_SHORT = { all = "todo", found = "descubierto", gather = "lo que puedo recoger", wanted = "lo que me interesa", none = "nada" }

local function SetView(where, v)
    if v ~= "none" and not ns.char.showNodes then ns.char.showNodes = true end
    if where == "mini" then ns.char.viewMini = v else ns.char.viewMap = v end
    -- con los dos en "nada", los nodos se apagan del todo (como antes)
    if (ns.char.viewMini or "all") == "none" and (ns.char.viewMap or "all") == "none" then ns.char.showNodes = false end
    ns.RequestMapRedraw()
    ns.RequestRefresh(0.1)
end

local function ViewItems(where)
    local items = {}
    for _, v in ipairs(ns.VIEWS) do
        items[#items + 1] = { radio = true, text = ns.L(VIEW_TEXT[v]),
            checked = function() return ns.NodeView(where) == v end,
            func = function() SetView(where, v) end }
    end
    return items
end

local function Check(text, key, after)
    return { text = ns.L(text), checked = function() return ns.SettingOn(key) end,
        func = function() ns.ToggleSetting(key); if after then after() end end }
end

local SIZES = { { 0.8, "Pequeños" }, { 1, "Normales" }, { 1.3, "Grandes" } }

function ns.FilterItems()
    local items = {
        { title = true, text = ns.L("Kaballaddon · Recolección") },
        { title = true, text = ns.L("En el mapa grande") },
    }
    for _, it in ipairs(ViewItems("map")) do items[#items + 1] = it end
    items[#items + 1] = { title = true, text = ns.L("En el minimapa") }
    for _, it in ipairs(ViewItems("mini")) do items[#items + 1] = it end
    items[#items + 1] = { divider = true }
    items[#items + 1] = Check("Hierbas", "showHerbNodes")
    items[#items + 1] = Check("Menas", "showMineNodes")
    items[#items + 1] = Check("Solo de mis profesiones", "nodesOnlyMine")
    items[#items + 1] = Check("Puntos posibles (base clásica) en «Todo»", "showClassic", function() ns.BuildRoute() end)
    items[#items + 1] = Check("Ocultar lo recogido hace poco", "hideGathered")
    items[#items + 1] = Check("Zonas de desuello", "showSkin")
    local f = ns.NodeFilterItems and ns.NodeFilterItems() or {}
    for _, it in ipairs(f) do
        if it.sub then items[#items + 1] = it end
    end
    items[#items + 1] = { divider = true }
    items[#items + 1] = Check("Minimapa: anillos (deja ver el punto del juego)", "miniRing")
    local sizes = {}
    for _, sz in ipairs(SIZES) do
        sizes[#sizes + 1] = { radio = true, text = ns.L(sz[2]),
            checked = function() return math.abs((ns.char.iconScale or 1) - sz[1]) < 0.01 end,
            func = function() ns.char.iconScale = sz[1] ~= 1 and sz[1] or nil; ns.RequestMapRedraw() end }
    end
    items[#items + 1] = { text = ns.L("Tamaño de los iconos"), sub = sizes }
    items[#items + 1] = { divider = true }
    items[#items + 1] = { text = ns.L("Ruta en el mapa"), checked = function() return ns.char.routeMap end, func = function() ns.ToggleSetting("routeMap") end }
    items[#items + 1] = { text = ns.L("Ruta en el minimapa"), checked = function() return ns.char.routeMini end, func = function() ns.ToggleSetting("routeMini") end }
    items[#items + 1] = { text = ns.L("Rehacer la ruta desde aquí"), func = function() ns.BuildRoute(); ns.Print(ns.L("ruta rehecha.")) end }
    items[#items + 1] = { divider = true }
    items[#items + 1] = { text = ns.L("Ocultar estos botones (vuelven desde las opciones)"),
        func = function() ns.char.filterButtons = false; ns.UpdateFilterButtons() end }
    return items
end

function ns.FilterMenu(owner)
    if not (ns.char and ns.ShowMenu) then return end
    ns.ShowMenu(owner or UIParent, ns.FilterItems())
end

local function Tip(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:AddLine(ns.L("Kaballaddon · Filtro de recolección"), 1, 0.82, 0)
    GameTooltip:AddLine((ns.L("Mapa: %s · Minimapa: %s")):format(ns.L(VIEW_SHORT[ns.NodeView("map")]), ns.L(VIEW_SHORT[ns.NodeView("mini")])), 1, 1, 1, true)
    GameTooltip:AddLine(ns.L("Clic: qué ver en el mapa y el minimapa"), 0.6, 0.8, 1)
    if self.isMini then GameTooltip:AddLine(ns.L("Arrastra para moverlo por el borde"), 0.6, 0.8, 1) end
    GameTooltip:Show()
end

local function MakeButton(parent, size, isMini)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(size, size)
    b.isMini = isMini
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    local bg = b:CreateTexture(nil, "BACKGROUND")
    bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
    bg:SetPoint("TOPLEFT", 2, -2)
    bg:SetPoint("BOTTOMRIGHT", -2, 2)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetTexture(LOGO)
    b.icon:SetPoint("TOPLEFT", 3, -3)
    b.icon:SetPoint("BOTTOMRIGHT", -3, 3)
    -- embudo pequeño encima: es un filtro
    b.badge = b:CreateTexture(nil, "OVERLAY")
    b.badge:SetTexture("Interface\\Common\\UI-Searchbox-Icon")
    b.badge:SetSize(size * 0.42, size * 0.42)
    b.badge:SetPoint("BOTTOMRIGHT", 1, -1)
    local border = b:CreateTexture(nil, "OVERLAY", nil, 1)
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    border:SetSize(size * 1.85, size * 1.85)
    border:SetPoint("TOPLEFT", -size * 0.08, size * 0.08)
    b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight", "ADD")
    b:SetScript("OnClick", function(self) ns.FilterMenu(self) end)
    b:SetScript("OnEnter", Tip)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return b
end

ns.MakeRoundButton = MakeButton -- (el botón de rutas del mapa, Rutas.lua)

local mapButton, miniButton

local function PlaceMini()
    if not miniButton then return end
    local angle = math.rad(ns.char.filterAngle or 232)
    local r = (Minimap:GetWidth() or 140) / 2 + 5
    miniButton:ClearAllPoints()
    miniButton:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * r, math.sin(angle) * r)
end

-- ¿Hay otro botón (la caballa de Kaballaddon, otro addon o el juego) en ese ángulo del minimapa?
local function Occupied(angle)
    local r = (Minimap:GetWidth() or 140) / 2 + 5
    local x, y = math.cos(math.rad(angle)) * r, math.sin(math.rad(angle)) * r
    local mx, my = Minimap:GetCenter()
    local ms = Minimap:GetEffectiveScale()
    if not (mx and my and ms) then return false end
    local parents = { Minimap }
    if MinimapCluster then parents[#parents + 1] = MinimapCluster end
    for _, parent in ipairs(parents) do
        for _, child in ipairs({ parent:GetChildren() }) do
            if child ~= miniButton and child ~= Minimap and child ~= ns.miniFrame and child.IsShown and child:IsShown() then
                local w, h = child:GetWidth(), child:GetHeight()
                if w and h and w >= 14 and w <= 48 and h >= 14 and h <= 48 then
                    local cx, cy = child:GetCenter()
                    local cs = child:GetEffectiveScale()
                    if cx and cy and cs then
                        cx, cy = cx * cs / ms - mx, cy * cs / ms - my
                        if (cx - x) ^ 2 + (cy - y) ^ 2 < 20 ^ 2 then return true end
                    end
                end
            end
        end
    end
    return false
end

-- Si cae encima de otro botón y no lo has movido tú, busca un hueco libre en el borde
local function AvoidOverlap()
    if not miniButton or ns.char.filterMoved or not miniButton:IsShown() then return end
    local start = ns.char.filterAngle or 232
    if not ns.Safe("filtro minimapa", Occupied, start) then return end
    for k = 1, 14 do
        local a = (start + math.ceil(k / 2) * 22 * ((k % 2 == 1) and 1 or -1)) % 360
        if not ns.Safe("filtro minimapa", Occupied, a) then
            ns.char.filterAngle = a
            PlaceMini()
            return
        end
    end
end

local function PlaceMap()
    if not mapButton then return end
    local sc = WorldMapFrame.ScrollContainer
    mapButton:ClearAllPoints()
    local box = _G.KbOficiosMapSearch
    if box and box:IsShown() then
        mapButton:SetPoint("RIGHT", box, "LEFT", -8, 0)
    else
        mapButton:SetPoint("TOPRIGHT", sc, "TOPRIGHT", -12, -6)
    end
    if ns.PlaceRouteButton then ns.PlaceRouteButton() end
end

function ns.UpdateFilterButtons()
    local on = ns.char and ns.SettingOn("filterButtons")
    if mapButton then mapButton:SetShown(on); PlaceMap() end
    if miniButton then miniButton:SetShown(on); PlaceMini() end
end

function ns.InitFilter()
    if WorldMapFrame and WorldMapFrame.ScrollContainer and not mapButton then
        mapButton = MakeButton(WorldMapFrame, 26, false)
        mapButton:SetFrameStrata(WorldMapFrame:GetFrameStrata() or "HIGH")
        mapButton:SetFrameLevel((WorldMapFrame.ScrollContainer:GetFrameLevel() or 1) + 500)
        if WorldMapFrame.HookScript then WorldMapFrame:HookScript("OnShow", PlaceMap) end
    end
    if Minimap and not miniButton then
        miniButton = MakeButton(Minimap, 20, true)
        miniButton:SetFrameStrata("MEDIUM")
        miniButton:SetFrameLevel((Minimap:GetFrameLevel() or 1) + 8)
        miniButton:RegisterForDrag("LeftButton")
        miniButton:SetScript("OnDragStart", function(self)
            self:SetScript("OnUpdate", function()
                local cx, cy = Minimap:GetCenter()
                local x, y = GetCursorPosition()
                local sc = Minimap:GetEffectiveScale()
                if cx and sc and sc > 0 then
                    ns.char.filterAngle = math.floor(math.deg((math.atan2 or math.atan)(y / sc - cy, x / sc - cx)) + 0.5) % 360
                    PlaceMini()
                end
            end)
        end)
        miniButton:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil); ns.char.filterMoved = true end)
    end
    ns.UpdateFilterButtons()
    -- los botones de los demás addons aparecen al entrar (y la caballa de Kaballaddon se recoloca): se mira después
    ns.After(6, AvoidOverlap)
    ns.After(18, AvoidOverlap)
end
