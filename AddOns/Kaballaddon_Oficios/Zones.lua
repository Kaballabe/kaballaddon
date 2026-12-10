-- Plan de Oficios · pestaña «Oficio en Zona»: zonas donde subir Minería, Herboristería, Desuello y Pesca
-- con tu habilidad de ahora, y las misiones que puedes hacer allí a la vez (de Plan de Misiones, si está).
--   izquierda (se puede esconder): qué profesiones cuentan
--   centro: el mapa de la zona elegida con lo que recoges y las misiones; debajo, qué se ve en el mapa
--   derecha: las zonas («+ Zona (nivel)»), que se despliegan y se pliegan con un clic
-- Clic en una misión: se marca en el mapa (aunque esté en otra zona). Clic derecho: punto en TomTom.
-- El tamaño de la ventana es el de las tres pestañas (UI.lua).
local ADDON, ns = ...

ns.ZONE_LINES = { 186, 182, 393, 356 }

local LEFT_W = 200
local NODE_SIZE, NODE_ALPHA = 8, 0.55   -- lo que se recoge: pequeño y medio transparente, para que se lean las misiones
local QUEST_SIZE, FOCUS_SIZE = 16, 22
local ROW_H = 20
local MAX_ZONES = 10
local MAX_QUESTS = 8
local QUEST_ICON = "Interface\\GossipFrame\\AvailableQuestIcon"
local ACTIVE_ICON = "Interface\\GossipFrame\\ActiveQuestIcon"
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
    if z.left == nil then z.left = true end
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

-- zones: lo de ns.LevelZones; quests: { [mapa] = { r, ... } } (o vacío).
-- Devuelve la lista ordenada { zone, pts, profPts, questPts, quests, danger }, sin zonas muy por encima de tu nivel.
function ns.ScoreLevelZones(zones, quests, level, green)
    local list = {}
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
            list[#list + 1] = { zone = z, pts = profPts + qPts, profPts = profPts, questPts = qPts, quests = qs,
                danger = (z.min and z.min > level) and true or false }
        end
    end
    table.sort(list, function(a, b)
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
local function SelectedZone()
    local list = data.list or {}
    local sel = S().sel
    for _, it in ipairs(list) do if it.zone.map == sel then return it end end
    return list[1]
end

local function IsOpen(it, i)
    local v = S().open[it.zone.map]
    if v == nil then return i == 1 end
    return v
end

local function ProfName(line)
    return ns.ProfName and ns.ProfName(line) or ns.Loc(ns.PROFS[line]) or "?"
end

local function Waypoint(pt)
    if pt and pt.map then ns.SetWaypoint(pt) end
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
                self.hint = ns.L("|cff00ff00Clic|r: marcarla en el mapa   |cff00ff00Clic derecho|r: TomTom hasta ella")
                self.M.UIKit.ShowQuestTooltip(self)
                return
            end
            if not self.tip then return end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:AddLine(self.tip, 1, 0.82, 0)
            if self.sub then GameTooltip:AddLine(self.sub, 1, 1, 1, true) end
            GameTooltip:AddLine(ns.L("Clic: flecha hasta aquí."), 0.7, 0.7, 0.7)
            GameTooltip:Show()
        end)
        d:SetScript("OnLeave", function(self)
            self:SetAlpha(self.baseAlpha or 1)
            GameTooltip_Hide()
        end)
        d:SetScript("OnClick", function(self, button)
            if self.quest then
                if button == "RightButton" then ns.QuestToTomTom(self.quest) else ns.FocusQuest(self.quest) end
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
    local show = S().show
    local lines = data.lines or {}
    local n = 0
    -- nodos que te dan puntos
    for _, node in pairs(ns.db.nodes[map] or {}) do
        local info = ns.NodeInfo(node.k)
        local prof = info and info.prof
        if prof and lines[prof] and show["n" .. prof] then
            local rank = data.ranks and data.ranks[prof] or 0
            local skill = info.skill or 1
            if rank >= skill and ns.Chance(skill, rank) > 0 and n < 500 then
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
    if lines[393] and show.skin and ns.SkinRange and ns.skinSpots then
        local R = ns.SkinRange()
        for _, sp in ipairs(ns.skinSpots[map] or {}) do
            if R and ns.SkinMobFits(sp.e, R) and n < 650 then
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
    end
    -- misiones (la elegida se ve siempre, más grande y con un aro que late)
    if M and M.QuestMapPoint then
        for _, r in ipairs(it.quests) do
            local focused = focusR == r
            local p = (show.quests or focused) and QuestPoint(M, r)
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
        row.hint = ns.L("|cff00ff00Clic|r: marcarla en el mapa   |cff00ff00Clic derecho|r: TomTom hasta ella")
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
        M.SetWaypoint(p.map, p.x, p.y, r.rec and r.rec.name or "?")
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
    end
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
    return row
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
            for _, line in ipairs(ns.ZONE_LINES) do
                local p = z.profs[line]
                if p then out[#out + 1] = { kind = "prof", line = line, p = p, map = z.map } end
            end
            if it.danger then
                out[#out + 1] = { kind = "note", text = "|cffff7040" .. (ns.L("Ojo: la zona es de nivel %d-%d y tú eres %d. Ve con cuidado o acompañado.")):format(z.min, z.max, level) .. "|r" }
            end
            if not M then
                out[#out + 1] = { kind = "note", text = "|cff9d9d9d" .. ns.L("Sin Plan de Misiones (y Questie) no veo las misiones de la zona.") .. "|r" }
            elseif #it.quests == 0 then
                out[#out + 1] = { kind = "note", text = "|cff9d9d9d" .. ns.L("Aquí no hay misiones para ti ahora mismo: vas solo por la profesión.") .. "|r" }
            end
            for k = 1, math.min(MAX_QUESTS, #it.quests) do out[#out + 1] = { kind = "quest", r = it.quests[k], M = M, map = z.map } end
            if #it.quests > MAX_QUESTS then
                out[#out + 1] = { kind = "note", text = "|cff9d9d9d" .. (ns.L("... y %d misiones más en esta zona")):format(#it.quests - MAX_QUESTS) .. "|r" }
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
        row.right:SetText(data.noQuests and "" or (ns.L("%d misiones")):format(#e.it.quests))
    elseif e.kind == "prof" then
        row.icon:SetTexture(ns.PROFS[e.line] and ns.PROFS[e.line].icon or "")
        row.icon:ClearAllPoints()
        row.icon:SetPoint("LEFT", 22, 0)
        row.icon:Show()
        row.text:SetPoint("LEFT", row.icon, "RIGHT", 4, 0)
        local what
        if e.line == 356 then what = (ns.L("zona para Pesca %d-%d")):format(e.p.from or 1, e.p.to or 300)
        else what = table.concat(e.p.names or {}, ", ") end
        row.text:SetText(("|cffffd100%s %d:|r %s"):format(ProfName(e.line), e.p.rank or 0, what))
    elseif e.kind == "quest" then
        local r = e.r
        row.text:SetPoint("LEFT", 40, 0)
        row.text:SetText(("|cff%s[%d]|r %s"):format(QuestHex(r.questLevel or 1), r.questLevel or 0, r.rec and r.rec.name or "?"))
        if data.focus == r.qid then row.bg:SetColorTexture(0.83, 0.63, 0.09, 0.18) end
        if r.onQuest then row.right:SetText("|cff33ff33" .. ns.L("en registro") .. "|r") end
    else
        row.text:SetPoint("LEFT", 22, 0)
        row.text:SetText(e.text or "")
    end
    row:Show()
end

---------------------------------------------------------------------------
-- Colocar las columnas (al abrir, al estirar la ventana y al esconder la izquierda)
---------------------------------------------------------------------------
local function Layout()
    local t = tab
    local journal = journalRef
    if not (t and journal) then return end
    local W, H = journal:GetWidth(), journal:GetHeight()
    local top, bottom = ns.Kit.CONTENT_TOP, ns.Kit.CONTENT_BOTTOM
    local ch = math.max(100, H - top - bottom)
    local x = 12
    local leftOn = S().left
    t.left:SetShown(leftOn)
    if leftOn then
        t.left:ClearAllPoints()
        t.left:SetPoint("TOPLEFT", x, -top)
        t.left:SetSize(LEFT_W, ch)
        x = x + LEFT_W + 10
    end
    t.toggleLeft:SetText(leftOn and ns.L("« Ocultar ajustes") or ns.L("» Mostrar ajustes"))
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
    Layout()
    -- textos (siguen al idioma)
    t.leftHead:SetText(ns.L("Profesiones que cuentan:"))
    t.leftHelp:SetText(ns.L("Zonas donde subir tus profesiones de recoger con tu habilidad de ahora, y las misiones que puedes hacer allí a la vez.\n\nClic en una zona: se despliega o se pliega y sale en el mapa.\nClic en una profesión o en el mapa: flecha a ese sitio.\nClic en una misión: se marca en el mapa.\nClic derecho en una misión: punto en TomTom."))
    t.filtersHead:SetText(ns.L("En el mapa:"))
    t.map.noMap:SetText(ns.L("Mapa no disponible"))
    -- profesiones de la izquierda
    local ranks = data.ranks or ns.GatherRanksNow()
    for line, cb in pairs(t.profChecks) do cb:Update() end
    -- mapa
    local it = SelectedZone()
    DrawMap(t, it, t.mapW)
    t.filters:ClearAllPoints()
    t.filters:SetPoint("TOPLEFT", t.map.canvas, "BOTTOMLEFT", 0, -8)
    for _, cb in ipairs(t.showChecks) do cb:Update() end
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
        empty = ns.L("Marca al menos una profesión en los ajustes.")
    elseif data.busy and not data.list then
        empty = ns.L("Buscando misiones...")
    elseif data.list and #data.list == 0 then
        empty = ns.L("No encuentro ninguna zona para tus profesiones y tu nivel.")
    end
    t.empty:SetText(empty)
    t.empty:SetShown(#entries == 0)
    -- resumen
    local parts = {}
    for _, line in ipairs(ns.ZONE_LINES) do
        if ranks[line] and not S().off[line] then parts[#parts + 1] = ("%s %d"):format(ProfName(line), ranks[line]) end
    end
    t.summary:SetText((ns.L("Nivel %d"):format(UnitLevel("player") or 1)) .. (#parts > 0 and ("  ·  " .. table.concat(parts, "  ·  ")) or ""))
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

    t.toggleLeft = Kit.Button(t, "", 140, 20)
    t.toggleLeft:SetPoint("TOPLEFT", 12, -38)
    t.toggleLeft:SetScript("OnClick", function()
        S().left = not S().left
        ns.RenderZones()
    end)
    t.summary = Kit.Text(t, 12, 0.85, 0.85, 0.85)
    t.summary:SetPoint("LEFT", t.toggleLeft, "RIGHT", 10, 0)
    t.summary:SetJustifyV("MIDDLE")

    -- izquierda: qué profesiones cuentan
    t.left = Kit.Inset(t)
    local head = Kit.Text(t.left, 12, 1, 0.82, 0)
    head:SetPoint("TOPLEFT", 8, -8)
    t.leftHead = head
    t.profChecks = {}
    for i, line in ipairs(ns.ZONE_LINES) do
        local cb = Kit.Check(t.left, function()
            local rank = (data.ranks or ns.GatherRanksNow())[line]
            if rank then return ("%s (%d)"):format(ProfName(line), rank) end
            return "|cff808080" .. (ns.L("%s (no la tienes)")):format(ProfName(line)) .. "|r"
        end, function()
            local rank = (data.ranks or ns.GatherRanksNow())[line]
            return rank and not S().off[line]
        end, function(v)
            S().off[line] = (not v) and true or nil
            Changed()
        end)
        cb:SetPoint("TOPLEFT", 6, -26 - (i - 1) * 24)
        local icon = cb:CreateTexture(nil, "ARTWORK")
        icon:SetSize(16, 16)
        icon:SetPoint("LEFT", cb, "RIGHT", 2, 0)
        icon:SetTexture(ns.PROFS[line].icon)
        cb.label:ClearAllPoints()
        cb.label:SetPoint("LEFT", icon, "RIGHT", 4, 0)
        cb.label:SetWidth(LEFT_W - 56)
        local upd = cb.Update
        function cb:Update()
            upd(self)
            if (data.ranks or ns.GatherRanksNow())[line] then self:Enable() else self:Disable() end
        end
        t.profChecks[line] = cb
    end
    t.leftHelp = Kit.Text(t.left, 11, 0.8, 0.8, 0.8)
    t.leftHelp:SetPoint("TOPLEFT", 8, -134)
    t.leftHelp:SetWidth(LEFT_W - 16)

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
    t.showChecks = {}
    local shows = {
        { key = "n186", label = function() return ns.L("Menas") end },
        { key = "n182", label = function() return ns.L("Hierbas") end },
        { key = "skin", label = function() return ns.L("Bichos de Desuello") end },
        { key = "quests", label = function() return ns.L("Misiones") end },
    }
    for i, sh in ipairs(shows) do
        local cb = Kit.Check(t.filters, sh.label, function() return S().show[sh.key] end, function(v)
            S().show[sh.key] = v and true or false
            ns.RenderZones()
        end)
        cb:SetPoint("TOPLEFT", ((i - 1) % 2) * 150, -16 - math.floor((i - 1) / 2) * 22)
        t.showChecks[i] = cb
    end

    -- derecha: las zonas
    t.right = Kit.Inset(t)
    t.scroll = CreateFrame("ScrollFrame", nil, t.right, "UIPanelScrollFrameTemplate")
    t.scroll:SetPoint("TOPLEFT", 4, -4)
    t.scroll:SetPoint("BOTTOMRIGHT", -24, 4)
    t.scroll.child = CreateFrame("Frame", nil, t.scroll)
    t.scroll.child:SetSize(300, 10)
    t.scroll:SetScrollChild(t.scroll.child)
    t.rows = {}
    t.empty = Kit.Text(t.right, 12, 0.7, 0.7, 0.7)
    t.empty:SetPoint("TOPLEFT", 10, -10)
    t.empty:SetPoint("RIGHT", -10, 0)

    return t
end
