-- Plan de Oficios · pestaña «Oficio en Zona»: zonas donde subir Minería, Herboristería, Desuello y Pesca
-- con tu habilidad de ahora, y las misiones que puedes hacer allí a la vez (de Plan de Misiones, si está).
--   arriba, en pequeño: qué profesiones cuentan (solo las que tienes) y «Ocultar grises»
--   izquierda: el mapa de la zona elegida con lo que recoges y las misiones; debajo, qué se ve en el mapa
--   derecha: las zonas («+ Zona (nivel)»), cada una con sus secciones «Oficios» y «Misiones» plegables
-- Clic en una misión: se marca en el mapa (aunque esté en otra zona). Clic derecho: punto en TomTom.
-- El tamaño de la ventana es el de las tres pestañas (UI.lua).
local ADDON, ns = ...

ns.ZONE_LINES = { 186, 182, 393, 356 }

local NODE_SIZE, NODE_ALPHA = 8, 0.55   -- lo que se recoge: pequeño y medio transparente, para que se lean las misiones
local QUEST_SIZE, FOCUS_SIZE = 16, 22
local ROW_H = 20
local MAX_ZONES = 10
local MAX_QUESTS = 8
local QUEST_ICON = "Interface\\GossipFrame\\AvailableQuestIcon"
local ACTIVE_ICON = "Interface\\GossipFrame\\ActiveQuestIcon"
local CHILD_ICON = "|TInterface\\ChatFrame\\ChatFrameExpandArrow:10:10|t"   -- paso de una cadena
local MAX_REWARDS = 3
local PLUS = "Interface\\Buttons\\UI-PlusButton-Up"
local MINUS = "Interface\\Buttons\\UI-MinusButton-Up"

local function S()
    local c = ns.char
    c.zones = c.zones or {}
    local z = c.zones
    z.off = z.off or {}       -- [línea] = true: no cuenta
    z.open = z.open or {}     -- [mapa] = true | false: desplegada o plegada (nil: solo la primera)
    z.show = z.show or {}     -- qué se ve en el mapa
    for _, k in ipairs({ "n186", "n182", "skin", "quests" }) do if z.show[k] == nil then z.show[k] = true end end
    z.closed = z.closed or {} -- ["mapa:oficios" | "mapa:misiones"] = true: sección plegada
    z.hide = z.hide or {}     -- filtro del mapa: ["n:objeto" | "m:bicho" | "q:log" | "q:avail"] = true: no se ve
    z.fopen = z.fopen or {}   -- secciones del filtro del mapa: [clave] = true | false (nil: según cuántas cosas tenga)
    z.left = nil             -- (la columna de ajustes ya no existe: van arriba en línea)
    z.size = nil -- (el tamaño ya es el de toda la ventana)
    return z
end
ns.ZoneSettings = S

local function Misiones()
    local M = rawget(_G, "PlanDeMisiones")
    if type(M) == "table" and M.ZoneQuests and M.HasQuestie and M.HasQuestie() then return M end
    return nil
end

---------------------------------------------------------------------------
-- Datos: zonas puntuadas
---------------------------------------------------------------------------
-- Color de una misión como el del juego
local function QuestColor(ql, level, green)
    local d = ql - level
    if d >= 5 then return "RED" end
    if d >= 3 then return "ORANGE" end
    if d >= -2 then return "YELLOW" end
    if -d <= (green or 8) then return "GREEN" end
    return "GRAY"
end

-- Lo que vale una misión para la zona: las que llevas, más; las amarillas y naranjas, más que las verdes
local function QuestWeight(r, level, green)
    if r.onQuest then return 0.6 end
    local c = QuestColor(r.questLevel or level, level, green)
    if c == "YELLOW" or c == "ORANGE" then return 0.5 end
    if c == "GREEN" then return 0.3 end
    return 0.1
end

-- Cuánto pierde una zona en la lista (modo seguro) si es solo EN PARTE de más nivel que tú (sale con su aviso),
-- y una zona que ya se te queda muy baja (en los dos modos, como en el plan: allí ya no hay lo de tu nivel).
-- Antes las peligrosas iban todas detrás y, con 10 zonas, nunca salían: con nivel 40 y Minería 233
-- Tanaris (40-50) quedaba por debajo de Dun Morogh o Páramos de Poniente.
local PARTLY_HIGH, TOO_LOW, LOW_MARGIN = 0.75, 0.5, 6

-- zones: lo de ns.LevelZones; quests: { [mapa] = { r, ... } } (o vacío).
-- Devuelve la lista ordenada { zone, pts, profPts, questPts, quests, danger }, sin zonas muy por encima de tu nivel.
function ns.ScoreLevelZones(zones, quests, level, green)
    local list = {}
    local safeMode = ns.ZoneMode() == "seguro"
    for map, z in pairs(zones) do
        local profPts = 0
        for _, p in pairs(z.profs) do profPts = profPts + (p.pts or 0) end
        if profPts > 0 and not (z.min and z.min > level + 3) then
            local qs = {}
            for k, r in ipairs(quests[map] or {}) do qs[k] = r end
            local qPts = 0
            for _, r in ipairs(qs) do qPts = qPts + QuestWeight(r, level, green) end
            qPts = math.min(4, qPts)
            table.sort(qs, function(a, b)
                if (a.onQuest or false) ~= (b.onQuest or false) then return a.onQuest and true or false end
                if (a.questLevel or 0) ~= (b.questLevel or 0) then return (a.questLevel or 0) > (b.questLevel or 0) end
                return (a.qid or 0) < (b.qid or 0)
            end)
            -- peligrosa: empieza por encima de ti o alguna parte pasa de 4 niveles por encima (Tierras del
            -- Interior, 40-50, con nivel 39: leones de 47)
            local above = (z.min and z.min > level) and true or false
            local danger = above or (z.max and not ns.ZoneSafe(z, level))
            local pts = profPts + qPts
            if safeMode and danger and not above then pts = pts * PARTLY_HIGH end
            if z.max and z.max < level - LOW_MARGIN then pts = pts * TOO_LOW end
            list[#list + 1] = { zone = z, pts = pts, profPts = profPts, questPts = qPts, quests = qs,
                danger = danger and true or false, above = above }
        end
    end
    -- en modo seguro, al final solo las que empiezan por encima de tu nivel
    table.sort(list, function(a, b)
        if safeMode and a.above ~= b.above then return not a.above end
        if a.pts ~= b.pts then return a.pts > b.pts end
        return a.zone.map < b.zone.map
    end)
    for i = MAX_ZONES + 1, #list do list[i] = nil end
    return list
end

-- Tus profesiones de recoger: { [línea] = habilidad }
function ns.GatherRanksNow()
    local out = {}
    for _, line in ipairs(ns.ZONE_LINES) do
        local p = ns.profs and ns.profs[line]
        if p then out[line] = p.rank or 0 end
    end
    return out
end

local data = { at = 0 }
local ZoneGroups -- (más abajo: las misiones de una zona en cadenas, ya filtradas)
ns.zonesData = data -- (para las pruebas)

-- Rehace los datos (zonas de aquí + misiones de Plan de Misiones) y repinta. force: aunque sean recientes.
function ns.RefreshZones(force, done)
    if not ns.char then return end
    local now = GetTime and GetTime() or 0
    if not force and data.list and now - data.at < 20 then
        if done then done() end
        return
    end
    local ranks = ns.GatherRanksNow()
    local lines = {}
    for line in pairs(ranks) do if not S().off[line] then lines[line] = true end end
    data.ranks = ranks
    if not next(ranks) then data.problem, data.list = "noprofs", {} ; data.at = now; if done then done() end; return end
    if not next(lines) then data.problem, data.list = "none", {} ; data.at = now; if done then done() end; return end
    local zones, loading = ns.LevelZones(lines)
    local level = UnitLevel("player") or 1
    local M = Misiones()
    local green = (M and M.GreenRange and M.GreenRange()) or 8
    data.busy = M ~= nil
    local function Finish(quests)
        data.busy = false
        data.problem = nil
        data.loading = loading
        data.noQuests = (quests == nil)
        data.lines = lines
        data.level = level
        data.list = ns.ScoreLevelZones(zones, quests or {}, level, green)
        data.at = GetTime and GetTime() or 0
        data.points = {}
        data.green = green
        data.chains = {}   -- las cadenas se vuelven a mirar (puede que hayas entregado un paso)
        if loading and ns.After then
            -- los bichos de Desuello se cargan al entrar: se vuelve a mirar en un momento
            ns.After(4, function() data.at = 0; if ns.PaintJournal then ns.PaintJournal() end end)
        end
        if done then done() end
    end
    if M then M.ZoneQuests(Finish) else Finish(nil) end
end

---------------------------------------------------------------------------
-- La ventana
---------------------------------------------------------------------------
local tab, journalRef

-- La zona que se ve en el mapa: la elegida si sigue en la lista, si no la primera
-- La misión elegida manda: se busca su zona aunque la lista cambie de orden (p. ej. al desmarcar un oficio).
-- La zona que se ve se queda fija (S().sel) para que no salte a otra cuando se reordena la lista.
local function SelectedZone()
    local list = data.list or {}
    local sel = S().sel
    local selIt
    for _, it in ipairs(list) do if it.zone.map == sel then selIt = it end end
    if data.focus then
        local function Has(it)
            for _, r in ipairs(it.quests) do if r.qid == data.focus then return true end end
        end
        if selIt and Has(selIt) then return selIt end
        for _, it in ipairs(list) do
            if Has(it) then S().sel = it.zone.map; return it end
        end
    end
    if selIt then return selIt end
    if list[1] then S().sel = list[1].zone.map end
    return list[1]
end

local function IsOpen(it, i)
    local v = S().open[it.zone.map]
    if v == nil then
        local cur = SelectedZone()
        return cur ~= nil and cur.zone.map == it.zone.map
    end
    return v
end

local function ProfName(line)
    return ns.ProfName and ns.ProfName(line) or ns.Loc(ns.PROFS[line]) or "?"
end

-- Flecha de TomTom si lo tienes; si no, un punto (pin) en el mapa del juego.
-- Con Plan de Misiones se usa el suyo, que también sabe poner el pin en el mapa de arriba si en este no se puede.
local function Waypoint(pt)
    if not (pt and pt.map) then return end
    local M = rawget(_G, "PlanDeMisiones")
    if type(M) == "table" and M.SetWaypoint and not rawget(_G, "TomTom") then
        local ok = pcall(M.SetWaypoint, pt.map, pt.x, pt.y, pt.name or ns.MapName(pt.map), true)
        if ok then return end
    end
    ns.SetWaypoint(pt)
end

---------------------------------------------------------------------------
-- Mapa
---------------------------------------------------------------------------
-- Llama sin que un error pare la ventana; devuelve todo lo que devuelva fn (o nada si falla)
local function Call(fn, ...)
    if type(fn) ~= "function" then return nil end
    local res = { pcall(fn, ...) }
    if not res[1] then return nil end
    return unpack(res, 2, table.maxn(res))
end

-- Las texturas del mapa de la zona (como el mapa del mundo), recortadas al tamaño del mapa
local function DrawTiles(m, map, w)
    for _, t in ipairs(m.tiles) do t:Hide() end
    local layers = C_Map and Call(C_Map.GetMapArtLayers, map)
    local L1 = type(layers) == "table" and layers[1]
    local files = L1 and C_Map and Call(C_Map.GetMapArtLayerTextures, map, 1)
    if not (L1 and type(files) == "table" and #files > 0 and (L1.layerWidth or 0) > 0) then
        m.noMap:Show()
        return math.floor(w * 2 / 3)
    end
    m.noMap:Hide()
    local lw, lh = L1.layerWidth, L1.layerHeight
    local tw, th = L1.tileWidth or 256, L1.tileHeight or 256
    local scale = w / lw
    local cols = math.max(1, math.ceil(lw / tw))
    for i, file in ipairs(files) do
        local col, row = (i - 1) % cols, math.floor((i - 1) / cols)
        local vw, vh = math.min(tw, lw - col * tw), math.min(th, lh - row * th)
        if vw > 0 and vh > 0 then
            local t = m.tiles[i]
            if not t then
                t = m.canvas:CreateTexture(nil, "BACKGROUND")
                m.tiles[i] = t
            end
            t:SetTexture(file)
            t:SetSize(vw * scale, vh * scale)
            t:SetTexCoord(0, vw / tw, 0, vh / th)
            t:ClearAllPoints()
            t:SetPoint("TOPLEFT", m.canvas, "TOPLEFT", col * tw * scale, -row * th * scale)
            t:Show()
        end
    end
    return math.floor(lh * scale)
end

local function Dot(m, i, kind)
    local pool = m.dots
    local d = pool[i]
    if not d then
        d = CreateFrame("Button", nil, m.canvas)
        d.tex = d:CreateTexture(nil, "OVERLAY")
        d.tex:SetAllPoints()
        d:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        d:SetScript("OnEnter", function(self)
            self:SetAlpha(1)
            if self.quest and self.M and self.M.UIKit and self.M.UIKit.ShowQuestTooltip then
                self.result = self.quest
                self.hint = ns.L("|cff00ff00Clic|r: marcarla y poner un punto en el mapa (o flecha de TomTom)")
                self.M.UIKit.ShowQuestTooltip(self)
                return
            end
            if not self.tip then return end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:AddLine(self.tip, 1, 0.82, 0)
            if self.sub then GameTooltip:AddLine(self.sub, 1, 1, 1, true) end
            GameTooltip:AddLine(ns.L("Clic: punto en el mapa (o flecha de TomTom)."), 0.7, 0.7, 0.7)
            GameTooltip:Show()
        end)
        d:SetScript("OnLeave", function(self)
            self:SetAlpha(self.baseAlpha or 1)
            GameTooltip_Hide()
        end)
        d:SetScript("OnClick", function(self, button)
            if self.quest then
                ns.QuestToTomTom(self.quest) -- la marca y pone la flecha de TomTom o el pin del mapa
            elseif self.pt then Waypoint(self.pt) end
        end)
        pool[i] = d
    end
    d.quest, d.M, d.tip, d.sub, d.pt = nil, nil, nil, nil, nil
    d:SetFrameLevel(m.canvas:GetFrameLevel() + (kind == "quest" and 6 or 3))
    d.baseAlpha = kind == "quest" and 1 or NODE_ALPHA
    d:SetAlpha(d.baseAlpha)
    return d
end

local function PlaceDot(m, d, x, y, size, w, h)
    d:SetSize(size, size)
    d:ClearAllPoints()
    d:SetPoint("CENTER", m.canvas, "TOPLEFT", x / 100 * w, -y / 100 * h)
    d:Show()
end

-- Dónde está una misión en el mapa (lo pregunta a Plan de Misiones y lo guarda): { map, x, y } o false
local function QuestPoint(M, r)
    data.points = data.points or {}
    local p = data.points[r.qid]
    if p == nil then
        local qm, qx, qy = Call(M.QuestMapPoint, r)
        if qm and qx then p = { map = qm, x = qx, y = qy } else p = false end
        data.points[r.qid] = p
    end
    return p
end

local function DrawMap(t, it, w)
    local m = t.map
    local map = it and it.zone.map
    for _, d in ipairs(m.dots) do d:Hide() end
    m.player:Hide()
    m.focus:Hide()
    -- la misión elegida: si está en otra zona, se ve ese mapa
    local M = Misiones()
    local focusR, focusP
    if it and M and M.QuestMapPoint and data.focus then
        for _, r in ipairs(it.quests) do if r.qid == data.focus then focusR = r end end
        if focusR then focusP = QuestPoint(M, focusR) end
    end
    t.mapStats = {}
    local away = focusP and map and focusP.map ~= map
    if away then map = focusP.map end
    if not map then
        m.canvas:SetSize(w, math.floor(w * 2 / 3))
        for _, tx in ipairs(m.tiles) do tx:Hide() end
        m.noMap:Show()
        m.title:SetText("")
        return math.floor(w * 2 / 3)
    end
    local h = DrawTiles(m, map, w)
    m.canvas:SetSize(w, h)
    local z = it.zone
    if away then
        m.title:SetText(ns.MapName(map) .. "  |cff9d9d9d" .. (ns.L("(la misión está fuera de %s)")):format(z.name) .. "|r")
    elseif focusR and not focusP then
        m.title:SetText(z.name .. "  |cff9d9d9d" .. ns.L("(no sé dónde está esa misión en el mapa)") .. "|r")
    else
        m.title:SetText(z.name .. (z.min and (ns.L(" (nivel %d-%d)")):format(z.min, z.max) or ""))
    end
    local show, hide = S().show, S().hide
    local lines = data.lines or {}
    local n = 0
    -- lo que hay en este mapa, para el filtro de debajo (aunque esté oculto)
    local stats = { [186] = {}, [182] = {}, skin = {}, qlog = 0, qavail = 0, map = map }
    t.mapStats = stats
    -- nodos que te dan puntos
    for _, node in pairs(ns.db.nodes[map] or {}) do
        local info = ns.NodeInfo(node.k)
        local prof = info and info.prof
        local rank = prof and data.ranks and data.ranks[prof] or 0
        local skill = info and info.skill or 1
        if prof and lines[prof] and stats[prof] and rank >= skill and ns.Chance(skill, rank) > 0 then
            local st = stats[prof][node.k]
            if not st then st = { n = 0, skill = skill, ch = ns.Chance(skill, rank) }; stats[prof][node.k] = st end
            st.n = st.n + 1
            if show["n" .. prof] and not hide["n:" .. node.k] and n < 500 then
                n = n + 1
                local d = Dot(m, n, "node")
                d.tex:SetTexture(ns.ItemIcon(node.k))
                d.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
                d.tip = ns.ItemName(node.k, ns.Loc(info))
                d.sub = (ns.L("Requiere %s %d")):format(ProfName(prof), skill)
                d.pt = { map = map, x = node.x / 100, y = node.y / 100, name = z.name .. ": " .. d.tip }
                PlaceDot(m, d, node.x / 100, node.y / 100, NODE_SIZE, w, h)
            end
        end
    end
    -- sitios de Desuello
    if lines[393] and ns.SkinRange and ns.skinSpots then
      if show.skin then
        local R = ns.SkinRange()
        for _, sp in ipairs(ns.skinSpots[map] or {}) do
            if R and ns.SkinMobFits(sp.e, R) then stats.skin[sp.e] = (stats.skin[sp.e] or 0) + 1 end
            if R and ns.SkinMobFits(sp.e, R) and not hide["m:" .. sp.e] and n < 650 then
                n = n + 1
                local d = Dot(m, n, "node")
                d.tex:SetTexture(ns.SKIN_ICON)
                d.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
                local mob = ns.skinMobs[sp.e]
                d.tip = ns.SkinMobName(sp.e)
                d.sub = mob and (ns.L("Nivel %s · %d juntos")):format(mob.min == mob.max and tostring(mob.min) or (mob.min .. "-" .. mob.max), sp.n or 1) or nil
                d.pt = { map = map, x = sp.x / 100, y = sp.y / 100, name = z.name .. ": " .. d.tip }
                PlaceDot(m, d, sp.x / 100, sp.y / 100, NODE_SIZE, w, h)
            end
        end
      else
        -- oculto: solo se cuentan, para el filtro
        local R = ns.SkinRange()
        for _, sp in ipairs(ns.skinSpots[map] or {}) do
            if R and ns.SkinMobFits(sp.e, R) then stats.skin[sp.e] = (stats.skin[sp.e] or 0) + 1 end
        end
      end
    end
    -- misiones (la elegida se ve siempre, más grande y con un aro que late)
    if M and M.QuestMapPoint then
        local vis = ZoneGroups(it).visible or {}
        for _, r in ipairs(it.quests) do
            local focused = focusR == r
            local qp = vis[r.qid] and QuestPoint(M, r)
            if qp and qp.map == map then
                if r.onQuest then stats.qlog = stats.qlog + 1 else stats.qavail = stats.qavail + 1 end
            end
            local qkey = r.onQuest and "q:log" or "q:avail"
            local p = ((show.quests and not hide[qkey]) or focused) and (vis[r.qid] or focused) and QuestPoint(M, r)
            if p and p.map == map and n < 700 then
                n = n + 1
                local d = Dot(m, n, "quest")
                d.tex:SetTexture(r.onQuest and ACTIVE_ICON or QUEST_ICON)
                d.tex:SetTexCoord(0, 1, 0, 1)
                d.quest, d.M = r, M
                if focused then d:SetFrameLevel(m.canvas:GetFrameLevel() + 8) end
                PlaceDot(m, d, p.x, p.y, focused and FOCUS_SIZE or QUEST_SIZE, w, h)
                if focused then
                    m.focus:ClearAllPoints()
                    m.focus:SetPoint("CENTER", m.canvas, "TOPLEFT", p.x / 100 * w, -p.y / 100 * h)
                    m.focus:Show()
                end
            end
        end
    end
    -- tú
    if C_Map and C_Map.GetPlayerMapPosition then
        local pos = Call(C_Map.GetPlayerMapPosition, map, "player")
        local px, py
        if pos and pos.GetXY then px, py = pos:GetXY() end
        if px and py and px > 0 and py > 0 then
            m.player:ClearAllPoints()
            m.player:SetPoint("CENTER", m.canvas, "TOPLEFT", px * w, -py * h)
            m.player:Show()
        end
    end
    return h
end

---------------------------------------------------------------------------
-- Lista de zonas (derecha)
---------------------------------------------------------------------------
local function RowTooltip(row)
    local e = row.entry
    if not e then return end
    if e.kind == "quest" and e.M and e.M.UIKit and e.M.UIKit.ShowQuestTooltip then
        row.result = e.r
        row.hint = ns.L("|cff00ff00Clic|r: marcarla en el mapa   |cff00ff00Clic derecho|r: flecha hasta ella")
        e.M.UIKit.ShowQuestTooltip(row)
        return
    end
    GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
    if e.kind == "zone" then
        local z = e.it.zone
        GameTooltip:AddLine(z.name, 1, 0.82, 0)
        GameTooltip:AddLine((ns.L("Profesiones: %.1f · misiones: %.1f")):format(e.it.profPts, e.it.questPts), 1, 1, 1)
        GameTooltip:AddLine(ns.L("Clic: desplegar o plegar, y verla en el mapa."), 0.7, 0.7, 0.7, true)
        GameTooltip:AddLine(ns.L("Clic derecho: flecha a la zona."), 0.7, 0.7, 0.7, true)
    elseif e.kind == "prof" then
        GameTooltip:AddLine(ProfName(e.line), 1, 0.82, 0)
        if e.p.point then GameTooltip:AddLine(e.p.point.name or "", 1, 1, 1, true) end
        GameTooltip:AddLine(ns.L("Clic: flecha al mejor sitio."), 0.7, 0.7, 0.7)
    else
        return
    end
    GameTooltip:Show()
end

-- Clic: marca la misión en el mapa de la ventana (map: la zona de la lista donde está)
function ns.FocusQuest(r, map)
    data.focus = r.qid
    if map then S().sel = map end
    ns.RenderZones()
end

-- Clic derecho: la marca y pone un punto en TomTom justo donde sale en el mapa
-- (sin TomTom, el punto del mapa del juego)
function ns.QuestToTomTom(r, map)
    ns.FocusQuest(r, map)
    local M = Misiones()
    if not M then return end
    local p = QuestPoint(M, r)
    if p and M.SetWaypoint then
        M.SetWaypoint(p.map, p.x, p.y, r.rec and r.rec.name or "?", true)
    elseif M.GoTo then
        M.GoTo(r.qid, "start")
    end
end

local function RowClick(row, button)
    local e = row.entry
    if not e then return end
    if e.kind == "zone" then
        local map = e.it.zone.map
        if button == "RightButton" then
            Waypoint(e.point)
            return
        end
        S().open[map] = not e.open
        S().sel = map
        data.focus = nil
        ns.RenderZones()
    elseif e.kind == "prof" then
        S().sel = e.map
        data.focus = nil
        Waypoint(e.p.point)
        ns.RenderZones()
    elseif e.kind == "quest" then
        if button == "RightButton" then ns.QuestToTomTom(e.r, e.map) else ns.FocusQuest(e.r, e.map) end
    elseif e.kind == "section" then
        S().closed[e.key] = not S().closed[e.key] or nil
        ns.RenderZones()
    elseif e.kind == "more" then
        data.showAll = data.showAll or {}
        data.showAll[e.map] = not data.showAll[e.map]
        ns.RenderZones()
    end
end

-- Iconos de recompensa de la línea (son enlaces): ficha del objeto al pasar el ratón, Mayús+clic al chat
local function RowLinkEnter(row, link)
    local id = link:match("^item:(%d+)")
    if not id then return end
    GameTooltip:SetOwner(row, "ANCHOR_CURSOR")
    pcall(GameTooltip.SetHyperlink, GameTooltip, "item:" .. id)
    GameTooltip:Show()
end

local function RowLinkLeave(row)
    GameTooltip:Hide()
    if row:IsMouseOver() then RowTooltip(row) end
end

local function RowLinkClick(row, link, _, button)
    local id = link:match("^item:(%d+)")
    if id and IsModifiedClick and IsModifiedClick("CHATLINK") and ChatEdit_InsertLink and GetItemInfo then
        local _, full = GetItemInfo(tonumber(id))
        if full then ChatEdit_InsertLink(full) end
        return
    end
    RowClick(row, button)
end

local function NewRow(parent)
    local Kit = ns.Kit
    local row = CreateFrame("Button", nil, parent)
    row:SetHeight(ROW_H)
    row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    row.bg = row:CreateTexture(nil, "BACKGROUND")
    row.bg:SetAllPoints()
    local hl = row:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(1, 1, 1, 0.08)
    row.toggle = row:CreateTexture(nil, "ARTWORK")
    row.toggle:SetSize(14, 14)
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(14, 14)
    row.text = Kit.Text(row, 12)
    row.text:SetJustifyV("MIDDLE")
    row.text:SetWordWrap(false)
    row.right = Kit.Text(row, 11, 0.8, 0.8, 0.8)
    row.right:SetJustifyH("RIGHT")
    row.right:SetJustifyV("MIDDLE")
    row.right:SetPoint("RIGHT", -4, 0)
    row:SetScript("OnClick", RowClick)
    row:SetScript("OnEnter", RowTooltip)
    row:SetScript("OnLeave", GameTooltip_Hide)
    if row.SetHyperlinksEnabled then
        row:SetHyperlinksEnabled(true)
        row:SetScript("OnHyperlinkEnter", RowLinkEnter)
        row:SetScript("OnHyperlinkLeave", RowLinkLeave)
        row:SetScript("OnHyperlinkClick", RowLinkClick)
    end
    return row
end

-- Cadenas: cada misión cuelga del paso anterior de su cadena si ese paso también está en la lista de la
-- zona. Devuelve la lista en orden de árbol: { r, depth, chain } (chain = es parte de una cadena).
local function NestQuests(M, quests)
    data.chains = data.chains or {}
    local inZone = {}
    for _, r in ipairs(quests) do inZone[r.qid] = r end
    local parent, kids, inChain = {}, {}, {}
    for _, r in ipairs(quests) do
        local steps = data.chains[r.qid]
        if steps == nil then
            local ok, list = pcall(M.QuestChain, r.qid)
            steps = ok and type(list) == "table" and list or {}
            data.chains[r.qid] = steps
        end
        if #steps >= 2 then inChain[r.qid] = true end
        for k = #steps - 1, 1, -1 do
            local pre = steps[k].qid
            if inZone[pre] and pre ~= r.qid then
                parent[r.qid] = pre
                kids[pre] = kids[pre] or {}
                table.insert(kids[pre], r)
                inChain[pre] = true
                break
            end
        end
    end
    local roots, seen = {}, {}
    local function Walk(r, depth, out)
        if seen[r.qid] then return end
        seen[r.qid] = true
        out[#out + 1] = { r = r, depth = depth, chain = inChain[r.qid] }
        for _, c in ipairs(kids[r.qid] or {}) do Walk(c, math.min(depth + 1, 3), out) end
    end
    for _, r in ipairs(quests) do
        if not parent[r.qid] then
            local group = {}
            Walk(r, 0, group)
            roots[#roots + 1] = group
        end
    end
    -- lo que quedara suelto (cadenas raras que se cierran sobre sí mismas)
    for _, r in ipairs(quests) do
        if not seen[r.qid] then local g = {}; Walk(r, 0, g); roots[#roots + 1] = g end
    end
    return roots
end

-- ¿Es gris para ti? (como el color del juego: más niveles por debajo que tu margen de verdes)
-- (el mismo color con el que se pinta la línea: el del juego, GetQuestDifficultyColor)
local function IsGray(r, level)
    local ql = r.questLevel or level
    if GetQuestDifficultyColor then
        local ok, c = pcall(GetQuestDifficultyColor, ql)
        if ok and type(c) == "table" and c.r then
            local trivial = QuestDifficultyColors and QuestDifficultyColors.trivial
            if trivial and c == trivial then return true end
            return math.abs(c.r - c.g) < 0.06 and math.abs(c.g - c.b) < 0.06
        end
    end
    local M = Misiones()
    local green = (M and M.GreenRange and M.GreenRange()) or data.green or 8
    return (level - ql) > green
end

-- Las misiones de una zona en grupos de cadena, ya filtradas: con «Ocultar grises», fuera los grupos
-- en los que todo es gris (una cadena que tenga algún paso no gris se queda entera).
-- Se guarda mientras se pinta (data.groups se vacía en cada RenderZones).
function ZoneGroups(it)
    data.groups = data.groups or {}
    local g = data.groups[it.zone.map]
    if g then return g end
    local M = Misiones()
    g = {}
    if M and #it.quests > 0 then
        if M.QuestChain then g = NestQuests(M, it.quests)
        else for _, r in ipairs(it.quests) do g[#g + 1] = { { r = r, depth = 0 } } end end
        if S().hideGray then
            local level = data.level or UnitLevel("player") or 1
            local keep = {}
            for _, group in ipairs(g) do
                local any = false
                for _, q in ipairs(group) do if not IsGray(q.r, level) then any = true break end end
                if any then keep[#keep + 1] = group end
            end
            g = keep
        end
    end
    local n, vis = 0, {}
    for _, group in ipairs(g) do
        for _, q in ipairs(group) do n = n + 1; vis[q.r.qid] = true end
    end
    g.count, g.visible = n, vis
    data.groups[it.zone.map] = g
    return g
end

local function Entries()
    local out = {}
    local M = Misiones()
    local level = data.level or UnitLevel("player") or 1
    for i, it in ipairs(data.list or {}) do
        local z = it.zone
        local open = IsOpen(it, i)
        local point
        for _, line in ipairs(ns.ZONE_LINES) do
            local p = z.profs[line]
            if p and p.point and not point then point = p.point end
        end
        out[#out + 1] = { kind = "zone", it = it, open = open, point = point, index = i }
        if open then
            if it.danger then
                local warn = (z.min and z.min > level + 2)
                    and (ns.L("Ojo: la zona es de nivel %d-%d y tú eres %d. Ve con cuidado o acompañado.")):format(z.min, z.max, level)
                    or (ns.L("Ojo: en partes de la zona hay bichos de hasta nivel %d (tú eres %d): quédate donde son de tu nivel.")):format(z.max or 0, level)
                out[#out + 1] = { kind = "note", text = "|cffff7040" .. warn .. "|r" }
            end
            -- sección «Oficios»
            local kO = z.map .. ":oficios"
            local nProf = 0
            for _, line in ipairs(ns.ZONE_LINES) do if z.profs[line] then nProf = nProf + 1 end end
            out[#out + 1] = { kind = "section", key = kO, open = not S().closed[kO], text = ns.L("Oficios"), count = nProf }
            if not S().closed[kO] then
                for _, line in ipairs(ns.ZONE_LINES) do
                    local p = z.profs[line]
                    if p then out[#out + 1] = { kind = "prof", line = line, p = p, map = z.map } end
                end
            end
            -- sección «Misiones»
            local kM = z.map .. ":misiones"
            local groups = ZoneGroups(it)
            out[#out + 1] = { kind = "section", key = kM, open = not S().closed[kM], text = ns.L("Misiones"),
                count = M and groups.count or nil }
            if not S().closed[kM] then
                if not M then
                    out[#out + 1] = { kind = "note", text = "|cff9d9d9d" .. ns.L("Sin Plan de Misiones (y Questie) no veo las misiones de la zona.") .. "|r" }
                elseif #it.quests == 0 then
                    out[#out + 1] = { kind = "note", text = "|cff9d9d9d" .. ns.L("Aquí no hay misiones para ti ahora mismo: vas solo por la profesión.") .. "|r" }
                elseif #groups == 0 then
                    out[#out + 1] = { kind = "note", text = "|cff9d9d9d" .. ns.L("Solo hay misiones grises (desmarca «Ocultar grises» para verlas).") .. "|r" }
                else
                    -- primero las MAX_QUESTS primeras cadenas (con sus pasos); el resto, al pulsar «ver más»
                    local all = data.showAll and data.showAll[z.map]
                    local hidden = 0
                    for gi, group in ipairs(groups) do
                        if all or gi <= MAX_QUESTS then
                            for _, q in ipairs(group) do
                                out[#out + 1] = { kind = "quest", r = q.r, M = M, map = z.map, depth = q.depth, chain = q.chain }
                            end
                        else
                            hidden = hidden + #group
                        end
                    end
                    if hidden > 0 then
                        out[#out + 1] = { kind = "more", map = z.map,
                            text = "|cff80c0ff" .. (ns.L("... y %d misiones más en esta zona (clic para verlas)")):format(hidden) .. "|r" }
                    elseif all and #groups > MAX_QUESTS then
                        out[#out + 1] = { kind = "more", map = z.map, text = "|cff80c0ff" .. ns.L("Ver menos") .. "|r" }
                    end
                end
            end
        end
    end
    return out
end
ns.ZoneEntries = Entries -- (para las pruebas)

local function QuestHex(level)
    if GetQuestDifficultyColor then
        local ok, c = pcall(GetQuestDifficultyColor, level)
        if ok and c then return ("%02x%02x%02x"):format(math.floor(c.r * 255), math.floor(c.g * 255), math.floor(c.b * 255)) end
    end
    return "ffd100"
end

local function PaintRow(row, e, i, w)
    row.entry = e
    row:SetWidth(w)
    row:ClearAllPoints()
    row:SetPoint("TOPLEFT", 0, -(i - 1) * ROW_H)
    row.bg:SetColorTexture(1, 1, 1, (i % 2 == 0) and 0.03 or 0)
    row.toggle:Hide()
    row.icon:Hide()
    row.right:SetText("")
    row.text:ClearAllPoints()
    row.text:SetPoint("RIGHT", row.right, "LEFT", -4, 0)
    if e.kind == "zone" then
        local z = e.it.zone
        local sel = SelectedZone()
        if sel and sel.zone.map == z.map then row.bg:SetColorTexture(0.83, 0.63, 0.09, 0.22)
        else row.bg:SetColorTexture(0.2, 0.6, 1, 0.12) end
        row.toggle:SetTexture(e.open and MINUS or PLUS)
        row.toggle:ClearAllPoints()
        row.toggle:SetPoint("LEFT", 4, 0)
        row.toggle:Show()
        row.text:SetPoint("LEFT", row.toggle, "RIGHT", 4, 0)
        row.text:SetText(("|cffffd100%d. %s|r%s"):format(e.index, z.name or "?",
            z.min and ("|cffcccccc" .. (ns.L(" (nivel %d-%d)")):format(z.min, z.max) .. "|r") or ""))
        row.right:SetText(data.noQuests and "" or (ns.L("%d misiones")):format(ZoneGroups(e.it).count or #e.it.quests))
    elseif e.kind == "section" then
        row.bg:SetColorTexture(1, 1, 1, 0.05)
        row.toggle:SetTexture(e.open and MINUS or PLUS)
        row.toggle:ClearAllPoints()
        row.toggle:SetPoint("LEFT", 22, 0)
        row.toggle:Show()
        row.text:SetPoint("LEFT", row.toggle, "RIGHT", 4, 0)
        row.text:SetText("|cffe6cc80" .. e.text .. "|r")
        row.right:SetText(e.count and ("|cff9d9d9d" .. e.count .. "|r") or "")
    elseif e.kind == "prof" then
        row.icon:SetTexture(ns.PROFS[e.line] and ns.PROFS[e.line].icon or "")
        row.icon:ClearAllPoints()
        row.icon:SetPoint("LEFT", 40, 0)
        row.icon:Show()
        row.text:SetPoint("LEFT", row.icon, "RIGHT", 4, 0)
        -- entre qué habilidades conviene esta zona (en verde si estás dentro)
        local range = ""
        if e.p.from and e.p.to then
            local inside = (e.p.rank or 0) >= e.p.from and (e.p.rank or 0) <= e.p.to
            range = (" %s[%d-%d]|r"):format(inside and "|cff40ff40" or "|cffcccccc", e.p.from, e.p.to)
        end
        local what = table.concat(e.p.names or {}, ", ")
        row.text:SetText(("|cffffd100%s|r%s%s"):format(ProfName(e.line), range, what ~= "" and ("|cffffd100:|r " .. what) or ""))
    elseif e.kind == "quest" then
        local r, M = e.r, e.M
        local depth = e.depth or 0
        row.text:SetPoint("LEFT", 58 + depth * 14, 0)
        -- etiquetas: mazmorra (calavera), cadena, en registro
        local tags = ""
        local dungeon = M and M.QuestDungeon and r.qid and r.qid > 0 and M.QuestDungeon(r.qid, r.rec)
        if dungeon then
            tags = tags .. " " .. (M.DungeonIconText and M.DungeonIconText(12) or "|TInterface\\Icons\\INV_Misc_Bone_HumanSkull_01:12|t")
        end
        if e.chain then tags = tags .. " |cffff8800(" .. ns.L("cadena") .. ")|r" end
        if r.onQuest then tags = tags .. " |cff33ff33(" .. ns.L("en registro") .. ")|r" end
        row.text:SetText(("%s|cff%s[%d]|r %s%s"):format(depth > 0 and (CHILD_ICON .. " ") or "",
            QuestHex(r.questLevel or 1), r.questLevel or 0, r.rec and r.rec.name or "?", tags))
        if data.focus == r.qid then row.bg:SetColorTexture(0.83, 0.63, 0.09, 0.18) end
        -- recompensas: iconos a la derecha (los primeros MAX_REWARDS)
        local ids = M and M.index and M.index.rewardsByQuest and M.index.rewardsByQuest[r.qid]
        if ids and #ids > 0 then
            local parts = {}
            for k = 1, math.min(MAX_REWARDS, #ids) do
                local info = M.GetItem and M.GetItem(ids[k])
                local icon = info and info.icon or (GetItemIcon and GetItemIcon(ids[k])) or 134400
                parts[#parts + 1] = ("|Hitem:%d|h|T%s:16:16:0:0:64:64:5:59:5:59|t|h"):format(ids[k], tostring(icon))
            end
            if #ids > MAX_REWARDS then parts[#parts + 1] = "|cff9d9d9d+" .. (#ids - MAX_REWARDS) .. "|r" end
            row.right:SetText(table.concat(parts, " "))
        end
    else
        row.text:SetPoint("LEFT", e.kind == "more" and 58 or 40, 0)
        row.text:SetText(e.text or "")
    end
    row:Show()
end

---------------------------------------------------------------------------
-- Colocar las columnas (al abrir, al estirar la ventana y al esconder la izquierda)
---------------------------------------------------------------------------
---------------------------------------------------------------------------
-- Filtro del mapa (debajo): secciones Menas / Hierbas / Desuello / Misiones, con lo que hay en este mapa
---------------------------------------------------------------------------
local F_ROW = 18
local function ChanceHex(ch)
    if ch >= 1 then return "ff8040" end
    if ch >= 0.5 then return "ffff00" end
    if ch > 0 then return "40c040" end
    return "808080"
end

local function FilterSections(t)
    local st = t.mapStats or {}
    local lines = data.lines or {}
    local out = {}
    local function Nodes(prof, key, label)
        if not lines[prof] then return end
        local kids = {}
        for k, v in pairs(st[prof] or {}) do
            local name = ns.ItemName(k) or "?"
            kids[#kids + 1] = { id = "n:" .. k, icon = ns.ItemIcon(k), count = v.n, sort = v.skill,
                label = ("|cff%s%s|r"):format(ChanceHex(v.ch), name),
                tip = name, sub = (ns.L("Requiere %s %d")):format(ProfName(prof), v.skill) }
        end
        table.sort(kids, function(a, b) if a.sort ~= b.sort then return a.sort > b.sort end return a.tip < b.tip end)
        out[#out + 1] = { key = key, icon = ns.PROFS[prof].icon, label = label, kids = kids }
    end
    Nodes(186, "n186", ns.L("Menas"))
    Nodes(182, "n182", ns.L("Hierbas"))
    if lines[393] then
        local kids = {}
        for e, c in pairs(st.skin or {}) do
            local mob = ns.skinMobs and ns.skinMobs[e]
            local lv = mob and (mob.min == mob.max and tostring(mob.min) or (mob.min .. "-" .. mob.max)) or "?"
            local name = ns.SkinMobName(e) or "?"
            kids[#kids + 1] = { id = "m:" .. e, icon = ns.SKIN_ICON, count = c, sort = mob and mob.max or 0,
                label = ("%s |cff9d9d9d(%s)|r"):format(name, lv), tip = name }
        end
        table.sort(kids, function(a, b) if a.sort ~= b.sort then return a.sort > b.sort end return a.tip < b.tip end)
        out[#out + 1] = { key = "skin", icon = ns.PROFS[393].icon, label = ns.L("Bichos de Desuello"), kids = kids }
    end
    if Misiones() then
        out[#out + 1] = { key = "quests", icon = QUEST_ICON, label = ns.L("Misiones"), kids = {
            { id = "q:log", icon = ACTIVE_ICON, label = ns.L("En el registro"), count = st.qlog or 0 },
            { id = "q:avail", icon = QUEST_ICON, label = ns.L("Por coger"), count = st.qavail or 0 },
        } }
    end
    return out
end

local function FilterRow(t, i)
    local r = t.fRows[i]
    if r then return r end
    r = CreateFrame("Button", nil, t.fScroll.child)
    r:SetHeight(F_ROW)
    r.bg = r:CreateTexture(nil, "BACKGROUND")
    r.bg:SetAllPoints()
    r.hl = r:CreateTexture(nil, "HIGHLIGHT")
    r.hl:SetAllPoints()
    r.hl:SetColorTexture(1, 1, 1, 0.06)
    r.toggle = r:CreateTexture(nil, "ARTWORK")
    r.toggle:SetSize(12, 12)
    r.toggle:SetPoint("LEFT", 2, 0)
    r.check = CreateFrame("CheckButton", nil, r, "UICheckButtonTemplate")
    r.check:SetSize(16, 16)
    r.icon = r:CreateTexture(nil, "ARTWORK")
    r.icon:SetSize(14, 14)
    r.icon:SetPoint("LEFT", r.check, "RIGHT", 2, 0)
    r.text = ns.Kit.Text(r, 11, 0.9, 0.9, 0.9)
    r.text:SetPoint("LEFT", r.icon, "RIGHT", 4, 0)
    r.text:SetJustifyH("LEFT")
    r.text:SetWordWrap(false)
    r.count = ns.Kit.Text(r, 11, 0.6, 0.6, 0.6)
    r.count:SetPoint("RIGHT", -4, 0)
    r.text:SetPoint("RIGHT", r.count, "LEFT", -4, 0)
    local function Flip()
        local e = r.entry
        if not e then return end
        if e.section then
            S().show[e.key] = not S().show[e.key]
        else
            S().hide[e.id] = (not S().hide[e.id]) or nil
        end
        ns.RenderZones()
    end
    r.check:SetScript("OnClick", Flip)
    r:SetScript("OnClick", function()
        local e = r.entry
        if not e then return end
        if e.section then
            S().fopen[e.key] = not e.open
            ns.RenderZones()
        else
            Flip()
        end
    end)
    r:SetScript("OnEnter", function(self)
        local e = self.entry
        if not (e and e.tip) then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine(e.tip, 1, 0.82, 0)
        if e.sub then GameTooltip:AddLine(e.sub, 1, 1, 1) end
        GameTooltip:Show()
    end)
    r:SetScript("OnLeave", GameTooltip_Hide)
    t.fRows[i] = r
    return r
end

local function RenderFilters(t, height)
    local w = t.mapW or 300
    t.filters:SetSize(w, math.max(40, height))
    t.fScroll.child:SetWidth(w - 26)
    local rows, i = {}, 0
    for _, sec in ipairs(FilterSections(t)) do
        local total = 0
        for _, k in ipairs(sec.kids) do total = total + (k.count or 0) end
        local open = S().fopen[sec.key]
        if open == nil then open = #sec.kids <= 4 end
        local on = S().show[sec.key] and true or false
        rows[#rows + 1] = { section = true, key = sec.key, icon = sec.icon, label = sec.label, count = total,
            open = open, on = on, empty = #sec.kids == 0 }
        if open then
            for _, k in ipairs(sec.kids) do
                rows[#rows + 1] = { id = k.id, icon = k.icon, label = k.label, count = k.count, tip = k.tip, sub = k.sub,
                    on = not S().hide[k.id], parentOn = on }
            end
        end
    end
    for _, e in ipairs(rows) do
        i = i + 1
        local r = FilterRow(t, i)
        r.entry = e
        r:ClearAllPoints()
        r:SetPoint("TOPLEFT", 0, -(i - 1) * F_ROW)
        r:SetPoint("RIGHT", t.fScroll.child, "RIGHT", 0, 0)
        r.check:ClearAllPoints()
        if e.section then
            r.bg:SetColorTexture(1, 1, 1, 0.05)
            r.toggle:SetTexture(e.open and MINUS or PLUS)
            r.toggle:SetShown(not e.empty)
            r.check:SetPoint("LEFT", 16, 0)
            r.icon:SetSize(16, 16)
            r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
            r.text:SetText("|cffffd100" .. e.label .. "|r")
            r.check:Enable()
        else
            r.bg:SetColorTexture(0, 0, 0, 0)
            r.toggle:Hide()
            r.check:SetPoint("LEFT", 34, 0)
            r.icon:SetSize(14, 14)
            r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
            r.text:SetText(e.label)
            if e.parentOn then r.check:Enable() else r.check:Disable() end
        end
        if e.icon == QUEST_ICON or e.icon == ACTIVE_ICON then r.icon:SetTexCoord(0, 1, 0, 1) end
        r.icon:SetTexture(e.icon)
        r.icon:SetDesaturated(not e.on or (e.parentOn == false))
        r.check:SetChecked(e.on)
        r.text:SetAlpha((e.on and e.parentOn ~= false) and 1 or 0.5)
        r.count:SetText(e.count and e.count > 0 and tostring(e.count) or "")
        r:Show()
    end
    for k = i + 1, #t.fRows do t.fRows[k]:Hide() end
    t.fScroll.child:SetHeight(math.max(10, i * F_ROW))
end

local function Layout()
    local t = tab
    local journal = journalRef
    if not (t and journal) then return end
    local W, H = journal:GetWidth(), journal:GetHeight()
    local top, bottom = ns.Kit.CONTENT_TOP, ns.Kit.CONTENT_BOTTOM
    local ch = math.max(100, H - top - bottom)
    local x = 12
    local rest = W - x - 12
    local midW = math.floor(rest * 0.5)
    local mapW = math.max(200, math.min(midW, math.floor((ch - 70) * 1.5)))
    t.mid:ClearAllPoints()
    t.mid:SetPoint("TOPLEFT", x, -top)
    t.mid:SetSize(mapW, ch)
    t.mapW = mapW
    local rx = x + mapW + 12
    t.right:ClearAllPoints()
    t.right:SetPoint("TOPLEFT", rx, -top)
    t.right:SetSize(math.max(150, W - rx - 12), ch)
    t.listW = math.max(120, W - rx - 12 - 28)
    t.scroll.child:SetWidth(t.listW)
end

function ns.RenderZones()
    local t = tab
    if not (t and t:IsShown()) then return end
    data.groups = nil -- se rehacen al pintar (cadenas y filtro de grises)
    Layout()
    -- textos (siguen al idioma)
    t.filtersHead:SetText(ns.L("En el mapa:"))
    t.map.noMap:SetText(ns.L("Mapa no disponible"))
    -- barra de arriba: «Nivel 36» y, en pequeño, las profesiones que tienes (marca las que cuentan)
    local ranks = data.ranks or ns.GatherRanksNow()
    t.summary:SetText((ns.L("Nivel %d")):format(UnitLevel("player") or 1) .. "  ·")
    local prev = t.summary
    for _, line in ipairs(ns.ZONE_LINES) do
        local cb = t.profChecks[line]
        if ranks[line] then
            cb:ClearAllPoints()
            cb:SetPoint("LEFT", prev, "RIGHT", prev == t.summary and 6 or 10, 0)
            cb:SetChecked(not S().off[line])
            cb.label:SetText(("%s %d"):format(ProfName(line), ranks[line]))
            cb:Show(); cb.icon:Show(); cb.label:Show()
            prev = cb.label
        else
            cb:Hide(); cb.icon:Hide(); cb.label:Hide()
        end
    end
    t.help:ClearAllPoints()
    t.help:SetPoint("LEFT", prev, "RIGHT", 12, 0)
    t.grayCheck:SetChecked(S().hideGray and true or false)
    t.grayCheck.label:SetText(ns.L("Ocultar grises"))
    -- mapa
    local it = SelectedZone()
    local mapH = DrawMap(t, it, t.mapW) or 0
    t.filters:ClearAllPoints()
    t.filters:SetPoint("TOPLEFT", t.map.canvas, "BOTTOMLEFT", 0, -8)
    RenderFilters(t, (t.mid:GetHeight() or 300) - 18 - mapH - 10)
    -- lista
    local entries = Entries()
    for i, e in ipairs(entries) do
        local row = t.rows[i] or NewRow(t.scroll.child)
        t.rows[i] = row
        PaintRow(row, e, i, t.listW)
    end
    for i = #entries + 1, #t.rows do t.rows[i]:Hide() end
    t.scroll.child:SetHeight(math.max(10, #entries * ROW_H))
    local empty = ""
    if data.problem == "noprofs" then
        empty = ns.L("Aún no tienes Minería, Herboristería, Desuello ni Pesca (o no las he leído: abre tus profesiones una vez).")
    elseif data.problem == "none" then
        empty = ns.L("Marca al menos una profesión arriba.")
    elseif data.busy and not data.list then
        empty = ns.L("Buscando misiones...")
    elseif data.list and #data.list == 0 then
        empty = ns.L("No encuentro ninguna zona para tus profesiones y tu nivel.")
    end
    t.empty:SetText(empty)
    t.empty:SetShown(#entries == 0)
    -- resumen
    if journalRef and journalRef.status then
        local st = (ns.L("%d zonas para tus profesiones")):format(#(data.list or {}))
        if data.loading then st = st .. "  ·  " .. ns.L("cargando los bichos de desuello...") end
        if data.busy then st = st .. "  ·  " .. ns.L("buscando misiones...") end
        journalRef.status:SetText(st)
    end
end

function ns.PaintZonesTab(journal)
    journalRef = journal
    if not tab then return end
    ns.RenderZones()
    ns.RefreshZones(false, ns.RenderZones)
end

-- Cambia algo de los ajustes: rehace los datos
local function Changed()
    data.at = 0
    ns.RefreshZones(true, ns.RenderZones)
    ns.RenderZones()
end

function ns.BuildZonesTab(journal)
    journalRef = journal
    local Kit = ns.Kit
    local t = CreateFrame("Frame", nil, journal)
    t:SetAllPoints()
    t:Hide()
    tab = t

    -- barra de arriba: «Nivel 36 ·» y casillas pequeñas en línea (las profesiones que tienes)
    t.summary = Kit.Text(t, 12, 0.85, 0.85, 0.85)
    -- a la derecha de las pestañas (Plan · Oficio en Zona), en la misma fila
    if journal.tabs and journal.tabs.zonas then
        t.summary:SetPoint("LEFT", journal.tabs.zonas, "RIGHT", 18, 0)
    else
        t.summary:SetPoint("TOPLEFT", 14, -42)
    end
    t.summary:SetJustifyV("MIDDLE")
    local function SmallCheck(parent, labelLeft)
        local cb = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
        cb:SetSize(18, 18)
        cb.label = Kit.Text(parent, 11, 0.9, 0.9, 0.9)
        cb.label:SetJustifyV("MIDDLE")
        if labelLeft then cb.label:SetPoint("RIGHT", cb, "LEFT", -1, 0)
        else cb.label:SetPoint("LEFT", cb, "RIGHT", 1, 0) end
        return cb
    end
    t.profChecks = {}
    for _, line in ipairs(ns.ZONE_LINES) do
        local cb = SmallCheck(t)
        cb.icon = cb:CreateTexture(nil, "ARTWORK")
        cb.icon:SetSize(14, 14)
        cb.icon:SetPoint("LEFT", cb, "RIGHT", 1, 0)
        cb.icon:SetTexture(ns.PROFS[line].icon)
        cb.label:ClearAllPoints()
        cb.label:SetPoint("LEFT", cb.icon, "RIGHT", 3, 0)
        cb:SetScript("OnClick", function(self)
            S().off[line] = (not self:GetChecked()) and true or nil
            Changed()
        end)
        cb:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
            GameTooltip:AddLine(ProfName(line), 1, 0.82, 0)
            GameTooltip:AddLine(ns.L("Marcada: cuenta para elegir las zonas."), 1, 1, 1, true)
            GameTooltip:Show()
        end)
        cb:SetScript("OnLeave", GameTooltip_Hide)
        cb:Hide()
        t.profChecks[line] = cb
    end
    -- «?»: la ayuda que antes iba en la columna de ajustes
    t.help = CreateFrame("Button", nil, t)
    t.help:SetSize(16, 16)
    t.help.text = Kit.Text(t.help, 12, 0.5, 0.75, 1)
    t.help.text:SetPoint("CENTER")
    t.help.text:SetText("(?)")
    t.help:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:AddLine(ns.L("Oficio en Zona"), 1, 0.82, 0)
        GameTooltip:AddLine(ns.L("Zonas donde subir tus profesiones de recoger con tu habilidad de ahora, y las misiones que puedes hacer allí a la vez.\n\nClic en una zona: se despliega o se pliega y sale en el mapa.\nClic en una profesión o en el mapa: flecha a ese sitio.\nClic en una misión: se marca en el mapa.\nClic derecho en una misión: punto en TomTom."), 1, 1, 1, true)
        GameTooltip:Show()
    end)
    t.help:SetScript("OnLeave", GameTooltip_Hide)

    -- centro: mapa y qué se ve en él
    t.mid = CreateFrame("Frame", nil, t)
    local m = { tiles = {}, dots = {} }
    t.map = m
    m.canvas = CreateFrame("Frame", nil, t.mid)
    m.canvas:SetPoint("TOPLEFT", 0, -18)
    local cbg = m.canvas:CreateTexture(nil, "BACKGROUND", nil, -8)
    cbg:SetAllPoints()
    cbg:SetColorTexture(0, 0, 0, 0.5)
    m.title = Kit.Text(t.mid, 12, 1, 0.82, 0)
    m.title:SetPoint("TOPLEFT", 2, 0)
    m.noMap = Kit.Text(m.canvas, 12, 0.6, 0.6, 0.6)
    m.noMap:SetPoint("CENTER")
    m.player = m.canvas:CreateTexture(nil, "OVERLAY", nil, 7)
    m.player:SetSize(18, 18)
    m.player:SetTexture("Interface\\Minimap\\MinimapArrow")
    m.player:Hide()
    -- aro dorado que late alrededor de la misión elegida
    m.focus = CreateFrame("Frame", nil, m.canvas)
    m.focus:SetSize(40, 40)
    m.focus:SetFrameLevel(m.canvas:GetFrameLevel() + 7)
    local ring = m.focus:CreateTexture(nil, "OVERLAY")
    ring:SetAllPoints()
    ring:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
    ring:SetBlendMode("ADD")
    ring:SetVertexColor(1, 0.82, 0.1)
    if m.focus.CreateAnimationGroup then
        pcall(function()
            local ag = m.focus:CreateAnimationGroup()
            local a = ag:CreateAnimation("Alpha")
            a:SetFromAlpha(1)
            a:SetToAlpha(0.25)
            a:SetDuration(0.6)
            ag:SetLooping("BOUNCE")
            m.focus:SetScript("OnShow", function() ag:Play() end)
            m.focus:SetScript("OnHide", function() ag:Stop() end)
        end)
    end
    m.focus:Hide()

    t.filters = CreateFrame("Frame", nil, t.mid)
    t.filters:SetSize(300, 60)
    t.filtersHead = Kit.Text(t.filters, 12, 1, 0.82, 0)
    t.filtersHead:SetPoint("TOPLEFT", 2, 0)
    t.fScroll = CreateFrame("ScrollFrame", nil, t.filters, "UIPanelScrollFrameTemplate")
    t.fScroll:SetPoint("TOPLEFT", 0, -16)
    t.fScroll:SetPoint("BOTTOMRIGHT", -22, 0)
    t.fScroll.child = CreateFrame("Frame", nil, t.fScroll)
    t.fScroll.child:SetSize(270, 10)
    t.fScroll:SetScrollChild(t.fScroll.child)
    t.fRows = {}

    -- derecha: las zonas
    t.right = Kit.Inset(t)
    t.scroll = CreateFrame("ScrollFrame", nil, t.right, "UIPanelScrollFrameTemplate")
    t.scroll:SetPoint("TOPLEFT", 4, -4)
    t.scroll:SetPoint("BOTTOMRIGHT", -24, 4)
    t.scroll.child = CreateFrame("Frame", nil, t.scroll)
    t.scroll.child:SetSize(300, 10)
    t.scroll:SetScrollChild(t.scroll.child)
    t.rows = {}
    -- «Ocultar grises», en pequeño encima de la lista (las cadenas con algún paso no gris se quedan)
    local gc = CreateFrame("CheckButton", nil, t, "UICheckButtonTemplate")
    gc:SetSize(18, 18)
    gc:SetPoint("BOTTOMRIGHT", t.right, "TOPRIGHT", -2, 1)
    gc.label = Kit.Text(t, 11, 0.9, 0.9, 0.9)
    gc.label:SetPoint("RIGHT", gc, "LEFT", -1, 0)
    gc:SetScript("OnClick", function(self)
        S().hideGray = self:GetChecked() and true or nil
        ns.RenderZones()
    end)
    gc:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine(ns.L("Ocultar grises"), 1, 0.82, 0)
        GameTooltip:AddLine(ns.L("Quita las misiones grises (ya no dan casi experiencia). Si una cadena tiene algún paso que no es gris, se queda entera."), 1, 1, 1, true)
        GameTooltip:Show()
    end)
    gc:SetScript("OnLeave", GameTooltip_Hide)
    t.grayCheck = gc
    t.empty = Kit.Text(t.right, 12, 0.7, 0.7, 0.7)
    t.empty:SetPoint("TOPLEFT", 10, -10)
    t.empty:SetPoint("RIGHT", -10, 0)

    return t
end
