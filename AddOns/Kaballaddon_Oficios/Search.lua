-- Plan de Oficios: buscador en el mapa.
-- Una caja en el mapa del mundo donde escribes una hierba, una mena, un cuero/escama o un bicho.
-- Al elegirlo:
--   * en el mapa y el minimapa se remarcan los sitios (más grandes, con brillo) y lo demás se apaga
--   * sale la lista de zonas donde hay más (clic: abre esa zona en el mapa)
--   * en el mapa de un continente, cada zona con sitios lleva su número
--   * "Flecha al más cercano" pone la flecha en el sitio más cercano
-- La búsqueda sigue activa (también en el minimapa) hasta que la quitas con la X.
local ADDON, ns = ...

ns.search = nil   -- { kind = "node" | "leather" | "mob" | "cloth" | "de" | "greens", key, name, icon }

-- Tipos de búsqueda que se ven como sitios de bichos (no como nodos): de desuello o de botín
local SKIN_KINDS = { mob = true, leather = true }
local FARM_KINDS = { cloth = true, de = true, greens = true }

---------------------------------------------------------------------------
-- Cueros y escamas: de qué bichos salen (aproximado, del WoW clásico)
---------------------------------------------------------------------------
local function NameHas(m, ...)
    for _, w in ipairs({ ... }) do if m.name:find(w, 1, true) then return true end end
    return false
end
ns.LEATHER = {
    { id = 2934, es = "Restos de cuero estropeados", en = "Ruined Leather Scraps", min = 1, max = 15 },
    { id = 2318, es = "Cuero ligero", en = "Light Leather", min = 5, max = 24 },
    { id = 783, es = "Pellejo ligero", en = "Light Hide", min = 10, max = 24 },
    { id = 2319, es = "Cuero medio", en = "Medium Leather", min = 18, max = 34 },
    { id = 4232, es = "Pellejo medio", en = "Medium Hide", min = 20, max = 34 },
    { id = 4234, es = "Cuero pesado", en = "Heavy Leather", min = 28, max = 44 },
    { id = 4235, es = "Pellejo pesado", en = "Heavy Hide", min = 30, max = 44 },
    { id = 4304, es = "Cuero grueso", en = "Thick Leather", min = 38, max = 52 },
    { id = 8169, es = "Pellejo grueso", en = "Thick Hide", min = 40, max = 52 },
    { id = 8170, es = "Cuero basto", en = "Rugged Leather", min = 48, max = 63 },
    { id = 8171, es = "Pellejo basto", en = "Rugged Hide", min = 50, max = 63 },
    { id = 8154, es = "Escama de escórpido", en = "Scorpid Scale", min = 30, max = 63, fn = function(m) return m.fam == 20 end },
    { id = 15408, es = "Escama de escórpido pesada", en = "Heavy Scorpid Scale", min = 48, max = 63, fn = function(m) return m.fam == 20 end },
    { id = 8167, es = "Escama de tortuga", en = "Turtle Scale", min = 30, max = 63, fn = function(m) return m.fam == 21 end },
    { id = 7287, es = "Escama de vástago rojo", en = "Red Whelp Scale", min = 15, max = 35,
        fn = function(m) return m.type == 2 and NameHas(m, "Red Whelp", "Crimson Whelp", "Lost Whelp", "Flamesnorting Whelp") end },
    { id = 7286, es = "Escama de vástago negro", en = "Black Whelp Scale", min = 15, max = 35,
        fn = function(m) return m.type == 2 and NameHas(m, "Black Dragon Whelp", "Black Whelp") end },
    { id = 7392, es = "Escama de vástago verde", en = "Green Whelp Scale", min = 25, max = 45,
        fn = function(m) return m.type == 2 and NameHas(m, "Adolescent Whelp", "Dreaming Whelp") end },
    { id = 8165, es = "Escama de dragón gastada", en = "Worn Dragonscale", min = 38, max = 63, fn = function(m) return m.type == 2 end },
    { id = 15412, es = "Escama de dragón verde", en = "Green Dragonscale", min = 40, max = 63,
        fn = function(m) return m.type == 2 and NameHas(m, "Green", "Dreamwalker", "Elder Dragonkin", "Scalebane Captain", "Sprite") end },
    { id = 15416, es = "Escama de dragón negro", en = "Black Dragonscale", min = 45, max = 63,
        fn = function(m) return m.type == 2 and NameHas(m, "Black") end },
    { id = 15415, es = "Escama de dragón azul", en = "Blue Dragonscale", min = 45, max = 63,
        fn = function(m) return m.type == 2 and NameHas(m, "Blue", "Cobalt") end },
    { id = 15414, es = "Escama de dragón roja", en = "Red Dragonscale", min = 45, max = 63,
        fn = function(m) return m.type == 2 and NameHas(m, "Red", "Flamescale", "Scalding", "Searing", "Firemane") end },
    { id = 15423, es = "Cuero de quimera", en = "Chimera Leather", min = 40, max = 63,
        fn = function(m) return NameHas(m, "Chimaera", "Chimaerok") end },
    { id = 15419, es = "Cuero de oso de guerra", en = "Warbear Leather", min = 47, max = 63, fn = function(m) return m.fam == 4 end },
    { id = 15422, es = "Cuero de sable de hielo", en = "Frostsaber Leather", min = 50, max = 63,
        fn = function(m) return NameHas(m, "Frostsaber") end },
}
local LEATHER_BY_ID = {}
for _, l in ipairs(ns.LEATHER) do LEATHER_BY_ID[l.id] = l end

-- ¿Este bicho puede dar este cuero? (que se pueda despellejar ya lo dice la base)
function ns.LeatherFromMob(l, m)
    if not (l and m) then return false end
    if m.max < l.min or m.min > l.max then return false end
    if l.fn then return l.fn(m) and true or false end
    -- los cueros normales salen de bestias y bichos parecidos, no de dragonantes
    return m.type ~= 2
end

---------------------------------------------------------------------------
-- Texto: minúsculas y sin acentos, para que "flor de paz" encuentre "Flor de paz"
---------------------------------------------------------------------------
local ACCENTS = {
    ["á"] = "a", ["é"] = "e", ["í"] = "i", ["ó"] = "o", ["ú"] = "u", ["ü"] = "u", ["ñ"] = "n",
    ["Á"] = "a", ["É"] = "e", ["Í"] = "i", ["Ó"] = "o", ["Ú"] = "u", ["Ü"] = "u", ["Ñ"] = "n",
}
function ns.Fold(s)
    s = tostring(s or "")
    for a, b in pairs(ACCENTS) do s = s:gsub(a, b) end
    return s:lower()
end

---------------------------------------------------------------------------
-- Qué se puede buscar
---------------------------------------------------------------------------
local function Catalog()
    local out = {}
    local seen = {}
    local function Node(k, info)
        if seen["n" .. k] or not info then return end
        seen["n" .. k] = true
        local name = ns.ItemName(k, ns.Loc(info))
        local prof = ns.PROFS[info.prof]
        out[#out + 1] = { kind = "node", key = k, name = name, icon = ns.ItemIcon(k), order = 1,
            words = ns.Fold(name .. " " .. (info.es or "") .. " " .. (info.en or "")),
            sub = prof and ("%s %d"):format(ns.Loc(prof), info.skill or 1) or "" }
    end
    for k, info in pairs(ns.NODES) do Node(k, info) end
    for k in pairs(ns.db.nodeSkill or {}) do Node(k, ns.NodeInfo(k)) end
    for _, l in ipairs(ns.LEATHER) do
        local name = ns.ItemName(l.id, ns.Loc(l))
        out[#out + 1] = { kind = "leather", key = l.id, name = name, icon = ns.ItemIcon(l.id), order = 2,
            words = ns.Fold(name .. " " .. l.es .. " " .. l.en),
            sub = (ns.L("%s · bichos de nivel %d-%d")):format(ns.ProfName(ns.SKIN_LINE), l.min, l.max) }
    end
    for id, c in pairs(ns.CLOTH or {}) do
        local name = ns.ItemName(id, ns.Loc(c))
        out[#out + 1] = { kind = "cloth", key = id, name = name, icon = ns.ItemIcon(id), order = 2,
            words = ns.Fold(name .. " " .. c.es .. " " .. c.en .. " tela cloth"),
            sub = (ns.L("tela · humanoides de nivel %d-%d")):format(c.min, c.max) }
    end
    for id, d in pairs(ns.DE_MATS or {}) do
        local name = ns.ItemName(id, ns.Loc(d))
        out[#out + 1] = { kind = "de", key = id, name = name, icon = ns.ItemIcon(id), order = 2,
            words = ns.Fold(name .. " " .. d.es .. " " .. d.en),
            sub = (ns.L("desencantar %s de nivel %d-%d")):format(d.blue and ns.L("azules") or ns.L("verdes"), d.il1, d.il2) }
    end
    for i, b in ipairs(ns.GREEN_BANDS or {}) do
        local name = (ns.L("Verdes y azules de nivel %d-%d")):format(b[1], b[2])
        out[#out + 1] = { kind = "greens", key = i, name = name, icon = "Interface\\Icons\\INV_Chest_Chain_03", order = 2,
            words = ns.Fold(name .. " verdes azules objetos green blue items desencantar disenchant " .. b[1] .. "-" .. b[2]),
            sub = ns.L("para desencantar o vender") }
    end
    for e, m in pairs(ns.skinMobs or {}) do
        local name = ns.SkinMobName(e)
        out[#out + 1] = { kind = "mob", key = e, name = name, icon = ns.SKIN_ICON, order = 3,
            words = ns.Fold(name .. " " .. m.name),
            sub = (ns.L("bicho de nivel %s")):format(m.min == m.max and tostring(m.min) or (m.min .. "-" .. m.max)) }
    end
    return out
end

-- Lo que encaja con lo escrito, lo más parecido primero
function ns.SearchQuery(text, limit)
    local q = ns.Fold(text):gsub("^%s+", ""):gsub("%s+$", "")
    if #q < 2 then return {} end
    local res = {}
    local tokens = {}
    for w in q:gmatch("%S+") do tokens[#tokens + 1] = w end
    for _, c in ipairs(Catalog()) do
        local p = c.words:find(q, 1, true)
        local loose = false
        if not p and #tokens > 1 then
            -- todas las palabras, en cualquier orden ("verdes 25", "lana paño")
            local all = true
            for _, w in ipairs(tokens) do if not c.words:find(w, 1, true) then all = false; break end end
            if all then p = c.words:find(tokens[1], 1, true); loose = true end
        end
        if p then
            -- primero los objetos (hierbas y menas, luego cueros) y después los bichos;
            -- dentro de cada grupo: empieza igual > empieza una palabra igual > está dentro
            local word = p == 1 or c.words:sub(p - 1, p - 1) == " " or c.words:sub(p - 1, p - 1) == "("
            c.score = c.order * 10 + (p == 1 and 0 or (word and 1 or 2)) + (loose and 3 or 0)
            res[#res + 1] = c
        end
    end
    table.sort(res, function(a, b)
        if a.score ~= b.score then return a.score < b.score end
        return a.name < b.name
    end)
    local out = {}
    for i = 1, math.min(limit or 8, #res) do out[i] = res[i] end
    return out
end

---------------------------------------------------------------------------
-- Qué casa con la búsqueda
---------------------------------------------------------------------------
function ns.SearchMatchNode(n, S)
    S = S or ns.search
    return S and S.kind == "node" and n.k == S.key or false
end

function ns.SearchMatchSpot(sp, S)
    S = S or ns.search
    if not S then return false end
    if S.kind == "mob" then return sp.src ~= "farm" and sp.e == S.key end
    if S.kind == "leather" then return sp.src ~= "farm" and ns.LeatherFromMob(LEATHER_BY_ID[S.key], ns.skinMobs[sp.e]) end
    if FARM_KINDS[S.kind] then return sp.src == "farm" and ns.FarmMobFits(ns.farmMobs[sp.e], S) end
    return false
end

-- ¿La búsqueda es de sitios de bichos (huellas o botín) en vez de nodos?
function ns.SearchIsSkin(S)
    S = S or ns.search
    return S and (SKIN_KINDS[S.kind] or FARM_KINDS[S.kind]) and true or false
end

local function SpotTable(S)
    if FARM_KINDS[S.kind] then return ns.farmSpots end
    return ns.skinSpots
end

function ns.SearchSpotsFor(map, S)
    S = S or ns.search
    local out = {}
    if not S then return out end
    for _, sp in ipairs(SpotTable(S)[map] or {}) do
        if ns.SearchMatchSpot(sp, S) then out[#out + 1] = sp end
    end
    return out
end

-- Zonas con sitios, de mejor a peor: { map, count (sitios), units (bichos), score, pct, min, max }
function ns.SearchZones(S)
    S = S or ns.search
    if not S then return {} end
    local byMap = {}
    if S.kind == "node" then
        for map, list in pairs(ns.db.nodes) do
            local c = 0
            for _, n in pairs(list) do if n.k == S.key then c = c + 1 end end
            if c > 0 then byMap[map] = { map = map, count = c, units = c, score = c } end
        end
    else
        local farm = FARM_KINDS[S.kind]
        for map, list in pairs(SpotTable(S)) do
            for _, sp in ipairs(list) do
                if ns.SearchMatchSpot(sp, S) then
                    local z = byMap[map] or { map = map, count = 0, units = 0, score = 0 }
                    z.count, z.units = z.count + 1, z.units + sp.n
                    z.score = z.score + (farm and ns.FarmSpotValue(sp, S) or sp.n)
                    byMap[map] = z
                end
            end
        end
        if farm then
            -- % medio de lo que se busca por bicho
            for _, z in pairs(byMap) do z.pct = z.units > 0 and (z.score / z.units * 100) or 0 end
        end
    end
    local zinfo = {}
    for _, z in ipairs(ns.ZONES) do zinfo[z.map] = z end
    local out = {}
    for map, z in pairs(byMap) do
        local zi = zinfo[map]
        if zi then z.min, z.max, z.side = zi.min, zi.max, zi.side end
        out[#out + 1] = z
    end
    table.sort(out, function(a, b)
        local ao, bo = ns.SideOK(a.side or "C"), ns.SideOK(b.side or "C")
        if ao ~= bo then return ao end
        return a.score > b.score
    end)
    return out
end

-- El sitio más cercano: en tu zona si hay; si no, el mejor de la primera zona de la lista
function ns.SearchNearest()
    local S = ns.search
    if not S then return nil end
    local function Points(map)
        local pts = {}
        if S.kind == "node" then
            for _, n in pairs(ns.db.nodes[map] or {}) do
                if n.k == S.key then pts[#pts + 1] = { x = n.x, y = n.y, w = 1 } end
            end
        else
            for _, sp in ipairs(ns.SearchSpotsFor(map)) do pts[#pts + 1] = { x = sp.x, y = sp.y, w = sp.n, e = sp.e } end
        end
        return pts
    end
    local here = ns.PlayerZone()
    local pts = here and Points(here) or {}
    local map = here
    if #pts == 0 then
        local zones = ns.SearchZones()
        if not zones[1] then return nil end
        map = zones[1].map
        pts = Points(map)
        table.sort(pts, function(a, b) return a.w > b.w end)
    else
        local px, py = ns.PlayerXY(here)
        if px then
            px, py = px * 10000, py * 10000
            table.sort(pts, function(a, b)
                return (a.x - px) ^ 2 + (a.y - py) ^ 2 < (b.x - px) ^ 2 + (b.y - py) ^ 2
            end)
        end
    end
    local p = pts[1]
    if not p then return nil end
    local name = S.name
    if p.e then name = FARM_KINDS[S.kind] and ns.FarmMobName(p.e) or ns.SkinMobName(p.e) end
    return { map = map, x = p.x / 100, y = p.y / 100, name = ns.MapName(map) .. ": " .. name }
end

function ns.SetSearch(entry)
    if entry then
        ns.search = { kind = entry.kind, key = entry.key, name = entry.name, icon = entry.icon }
    else
        ns.search = nil
    end
    if ns.RequestMapRedraw then ns.RequestMapRedraw() end
    if ns.PaintSearch then ns.Safe("buscador", ns.PaintSearch) end
end

---------------------------------------------------------------------------
-- La caja en el mapa
---------------------------------------------------------------------------
local box, drop, where
local ROWS, ZROWS = 8, 6

local function RowButton(parent, w)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(w, 18)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetSize(16, 16)
    b.icon:SetPoint("LEFT", 2, 0)
    b.text = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    b.text:SetPoint("LEFT", b.icon, "RIGHT", 4, 0)
    b.text:SetPoint("RIGHT", -2, 0)
    b.text:SetJustifyH("LEFT")
    b:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
    return b
end

local function Backdrop(f)
    if f.SetBackdrop then
        f:SetBackdrop({ bgFile = "Interface\\Tooltips\\UI-Tooltip-Background", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
            tile = true, tileSize = 16, edgeSize = 12, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
        f:SetBackdropColor(0.04, 0.04, 0.06, 0.92)
        f:SetBackdropBorderColor(0.75, 0.6, 0.2, 0.9)
    end
end

local function Choose(entry)
    if not entry then return end
    ns.SetSearch(entry)
    box:SetText(entry.name)
    box:ClearFocus()
    drop:Hide()
end

local function FillDrop()
    local text = box:GetText() or ""
    local res = ns.SearchQuery(text, ROWS)
    drop.res = res
    if #res == 0 then
        drop:SetShown(#text >= 2)
        drop.rows[1]:Show()
        drop.rows[1].icon:SetTexture(nil)
        drop.rows[1].text:SetText("|cff888888" .. ns.L("Nada con ese nombre") .. "|r")
        drop.rows[1].entry = nil
        for i = 2, ROWS do drop.rows[i]:Hide() end
        drop:SetHeight(18 + 10)
        return
    end
    for i = 1, ROWS do
        local r, e = drop.rows[i], res[i]
        if e then
            r.entry = e
            r.icon:SetTexture(e.icon)
            r.text:SetText(e.name .. "  |cff999999" .. (e.sub or "") .. "|r")
            r:Show()
        else
            r.entry = nil
            r:Hide()
        end
    end
    drop:SetHeight(#res * 18 + 10)
    drop:Show()
end

function ns.PaintSearch()
    if not box then return end
    local S = ns.search
    box.clear:SetShown(S ~= nil or (box:GetText() or "") ~= "")
    box.hint:SetShown((box:GetText() or "") == "" and not box:HasFocus())
    if not S then where:Hide(); return end
    if (box:GetText() or "") == "" and not box:HasFocus() then box:SetText(S.name) end
    local zones = ns.SearchZones()
    where.title:SetText(("|T%s:16|t %s"):format(S.icon or ns.SKIN_ICON, S.name))
    local n = 0
    for i = 1, ZROWS do
        local r, z = where.rows[i], zones[i]
        if z then
            n = n + 1
            r.map = z.map
            local lv = z.min and (" |cff999999(%d-%d)|r"):format(z.min, z.max) or ""
            local what = S.kind == "node" and (ns.L("%d sitios")):format(z.count)
                or (ns.L("%d sitios, unos %d bichos")):format(z.count, z.units)
            if z.pct then
                what = what .. (" |cff40ff40%.1f%%|r"):format(z.pct)
            end
            local side = ns.SideOK(z.side or "C") and "" or (" |cffff6060" .. ns.L("(otro bando)") .. "|r")
            r.icon:SetTexture(nil)
            r.text:SetText(("%s%s · %s%s"):format(ns.MapName(z.map), lv, what, side))
            r:Show()
        else
            r:Hide()
        end
    end
    if n == 0 then
        where.empty:SetText(S.kind == "node" and ns.L("Aún no hay sitios conocidos: se apuntan al recogerla.")
            or ns.L("No hay bichos conocidos que la den."))
        where.empty:Show()
        n = 1
    else
        where.empty:Hide()
    end
    if #zones > ZROWS then
        where.more:SetText((ns.L("y %d zonas más")):format(#zones - ZROWS))
        where.more:Show()
    else
        where.more:Hide()
    end
    where:SetHeight(28 + n * 18 + (where.more:IsShown() and 14 or 0) + 32)
    where:Show()
end

local function BuildBox()
    if box or not (WorldMapFrame and WorldMapFrame.ScrollContainer) then return end
    local sc = WorldMapFrame.ScrollContainer
    box = CreateFrame("EditBox", "KbOficiosMapSearch", WorldMapFrame, "InputBoxTemplate")
    box:SetSize(190, 20)
    box:SetPoint("TOPRIGHT", sc, "TOPRIGHT", -14, -10)
    box:SetFrameStrata(WorldMapFrame:GetFrameStrata() or "HIGH")
    box:SetFrameLevel((sc:GetFrameLevel() or 1) + 500)
    box:SetAutoFocus(false)
    box:SetMaxLetters(40)
    box:SetTextInsets(16, 18, 0, 0)
    local mag = box:CreateTexture(nil, "OVERLAY")
    mag:SetTexture("Interface\\Common\\UI-Searchbox-Icon")
    mag:SetSize(14, 14)
    mag:SetPoint("LEFT", 2, -1)
    box.hint = box:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    box.hint:SetPoint("LEFT", 18, 0)
    box.hint:SetText(ns.L("Buscar hierba, mena, cuero o bicho"))
    box.clear = CreateFrame("Button", nil, box, "UIPanelCloseButton")
    box.clear:SetSize(20, 20)
    box.clear:SetPoint("RIGHT", 2, 0)
    box.clear:SetScript("OnClick", function()
        box:SetText("")
        box:ClearFocus()
        drop:Hide()
        ns.SetSearch(nil)
    end)
    box:SetScript("OnTextChanged", function(self, user)
        if user then ns.Safe("buscador", FillDrop) end
        ns.Safe("buscador", ns.PaintSearch)
    end)
    box:SetScript("OnEditFocusGained", function(self)
        self:HighlightText()
        box.hint:Hide()
        if (self:GetText() or "") ~= "" then ns.Safe("buscador", FillDrop) end
    end)
    box:SetScript("OnEditFocusLost", function(self)
        self:HighlightText(0, 0)
        ns.Safe("buscador", ns.PaintSearch)
    end)
    box:SetScript("OnEnterPressed", function(self)
        local first = drop.res and drop.res[1]
        if first then Choose(first) else self:ClearFocus() end
    end)
    box:SetScript("OnEscapePressed", function(self)
        self:ClearFocus()
        drop:Hide()
    end)

    drop = CreateFrame("Frame", nil, box, BackdropTemplateMixin and "BackdropTemplate" or nil)
    drop:SetPoint("TOPRIGHT", box, "BOTTOMRIGHT", 4, -2)
    drop:SetSize(300, 40)
    drop:SetFrameLevel(box:GetFrameLevel() + 5)
    Backdrop(drop)
    drop:Hide()
    drop.rows = {}
    for i = 1, ROWS do
        local r = RowButton(drop, 290)
        r:SetPoint("TOPLEFT", 5, -5 - (i - 1) * 18)
        r:SetScript("OnClick", function(self) Choose(self.entry) end)
        drop.rows[i] = r
    end

    where = CreateFrame("Frame", nil, box, BackdropTemplateMixin and "BackdropTemplate" or nil)
    where:SetPoint("TOPRIGHT", box, "BOTTOMRIGHT", 4, -2)
    where:SetSize(300, 100)
    where:SetFrameLevel(box:GetFrameLevel() + 2)
    Backdrop(where)
    where:Hide()
    where.title = where:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    where.title:SetPoint("TOPLEFT", 8, -7)
    where.title:SetPoint("RIGHT", -8, 0)
    where.title:SetJustifyH("LEFT")
    where.rows = {}
    for i = 1, ZROWS do
        local r = RowButton(where, 288)
        r:SetPoint("TOPLEFT", 6, -26 - (i - 1) * 18)
        r:SetScript("OnClick", function(self)
            if self.map and WorldMapFrame.SetMapID then pcall(WorldMapFrame.SetMapID, WorldMapFrame, self.map) end
        end)
        r:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_LEFT")
            GameTooltip:AddLine(ns.L("Clic: ver esta zona en el mapa"), 1, 1, 1)
            GameTooltip:Show()
        end)
        r:SetScript("OnLeave", function() GameTooltip:Hide() end)
        where.rows[i] = r
    end
    where.empty = where:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    where.empty:SetPoint("TOPLEFT", 10, -28)
    where.empty:SetPoint("RIGHT", -8, 0)
    where.empty:SetJustifyH("LEFT")
    where.more = where:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    where.more:SetPoint("BOTTOMLEFT", 10, 34)
    where.arrow = CreateFrame("Button", nil, where, "UIPanelButtonTemplate")
    where.arrow:SetSize(170, 22)
    where.arrow:SetPoint("BOTTOMLEFT", 6, 7)
    where.arrow:SetText(ns.L("Flecha al más cercano"))
    where.arrow:SetScript("OnClick", function()
        local pt = ns.SearchNearest()
        if pt then
            ns.SetWaypoint(pt)
            if WorldMapFrame.SetMapID then pcall(WorldMapFrame.SetMapID, WorldMapFrame, pt.map) end
        end
    end)
    where.hint = where:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    where.hint:SetPoint("LEFT", where.arrow, "RIGHT", 6, 0)
    where.hint:SetPoint("RIGHT", -6, 0)
    where.hint:SetJustifyH("LEFT")
    where.hint:SetText(ns.L("Sigue marcado en el minimapa hasta que lo quites (X)."))

    WorldMapFrame:HookScript("OnShow", function()
        box:SetShown(ns.SettingOn("mapSearch"))
        ns.Safe("buscador", ns.PaintSearch)
    end)
    box:SetShown(ns.SettingOn("mapSearch"))
    ns.searchBox, ns.searchDrop, ns.searchWhere = box, drop, where
    ns.Safe("buscador", ns.PaintSearch)
end

function ns.InitSearch()
    ns.Safe("buscador", BuildBox)
end

function ns.ToggleMapSearch()
    ns.ToggleSetting("mapSearch")
    if box then box:SetShown(ns.SettingOn("mapSearch")) end
    if ns.UpdateFilterButtons then ns.UpdateFilterButtons() end
end

-- /oficios buscar flor de paz
function ns.SearchCommand(text)
    if not text or text == "" then
        ns.SetSearch(nil)
        ns.Print(ns.L("búsqueda quitada."))
        return
    end
    local res = ns.SearchQuery(text, 1)
    if not res[1] then
        ns.Print((ns.L("no encuentro nada que se llame \"%s\".")):format(text))
        return
    end
    ns.SetSearch(res[1])
    if box then box:SetText(res[1].name) end
    local zones = ns.SearchZones()
    local parts = {}
    for i = 1, math.min(3, #zones) do parts[i] = ("%s (%d)"):format(ns.MapName(zones[i].map), zones[i].count) end
    ns.Print((ns.L("buscando %s: %s. Marcado en el mapa y el minimapa.")):format(res[1].name,
        #parts > 0 and table.concat(parts, ", ") or ns.L("aún no hay sitios conocidos")))
end
