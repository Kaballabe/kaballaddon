-- Plan de Oficios: todas las recetas de las profesiones que fabrican (no solo las que sabes),
-- dónde se aprende cada una y dónde están los instructores. Los datos vienen de SeedCraft.lua.
--   ns.CraftData()            las tablas ya leídas (se leen la primera vez que hacen falta)
--   ns.RecipeColor(rec, s)     color de una receta con tu habilidad s (nil si aún no puedes aprenderla)
--   ns.KnowsRecipe(line, rec)  si ya la sabes (por su número o por su nombre)
--   ns.RecipeSource(rec)       dónde se consigue: instructor, vendedor, misión, botín o subasta
--   ns.TrainerFor(line, rank)  el instructor más cercano de tu bando que enseña ese rango
local ADDON, ns = ...

local data

-- Instructores que Forever tiene y la base clásica no (Seladrin aprendió Herboristería Artesano con Edward Egan)
ns.EXTRA_TRAINERS = {
    { e = 0, n = "Edward Egan", s = "Herboristería Artesano", f = "C", map = 1416, x = 18.4, y = 63.2, lines = { [182] = 4 } },
}

local function Split(s, sep)
    local out = {}
    if not s or s == "" then return out end
    for part in (s .. sep):gmatch("(.-)" .. sep) do out[#out + 1] = part end
    return out
end

local function Pairs(s)
    local out = {}
    for a, b in (s or ""):gmatch("([%d%.]+):([%d%.]+)") do out[#out + 1] = { tonumber(a), tonumber(b) } end
    return out
end

local function Load()
    local seed = ns.CRAFT_SEED
    data = { byLine = {}, bySpell = {}, items = {}, npcs = {}, trainers = {}, rankCost = {}, vendor = {} }
    if not seed then return data end
    for _, t in ipairs(seed.recipes) do
        local rec = { l = t[1], s = t[2], k = t[3], y = t[4], g = t[5], p = t[6] ~= 0 and t[6] or nil, m = t[7] > 0 and t[7] or 1,
            r = {}, t = t[9] >= 0 and t[9] or nil, tr = {}, i = {}, a = t[12], en = t[13] }
        for _, g in ipairs(Pairs(t[8])) do rec.r[#rec.r + 1] = { id = g[1], n = g[2] } end
        for _, e in ipairs(Split(t[10], ",")) do rec.tr[#rec.tr + 1] = tonumber(e) end
        for _, e in ipairs(Split(t[11], ",")) do rec.i[#rec.i + 1] = tonumber(e) end
        data.byLine[rec.l] = data.byLine[rec.l] or {}
        table.insert(data.byLine[rec.l], rec)
        data.bySpell[rec.s] = rec
    end
    for id, t in pairs(seed.items) do
        local it = { q = t[1], buy = t[2], rep = t[3] ~= 0 and t[3] or nil, bop = t[5] == 1, v = Pairs(t[6]), d = Pairs(t[7]),
            dw = t[8], qu = {}, go = t[10], en = t[11] }
        for _, q in ipairs(Split(t[9], ";")) do
            local qid, lv, giver, title = q:match("^(%d+):(%d+):(%d+)|(.*)$")
            if qid then it.qu[#it.qu + 1] = { id = tonumber(qid), lv = tonumber(lv), giver = tonumber(giver), title = title } end
        end
        data.items[id] = it
    end
    for e, t in pairs(seed.npcs) do
        data.npcs[e] = { e = e, n = t[1], s = t[2], f = t[3], lv = t[4], map = t[5], x = t[6], y = t[7], am = t[8], ax = t[9], ay = t[10] }
    end
    for _, t in ipairs(seed.trainers) do
        local tr = { e = t[1], n = t[2], s = t[3], f = t[4], map = t[5], x = t[6], y = t[7], lines = {}, am = t[9], ax = t[10], ay = t[11] }
        for line, max in (t[8] or ""):gmatch("(%d+):(%d+)") do tr.lines[tonumber(line)] = tonumber(max) end
        data.trainers[#data.trainers + 1] = tr
    end
    -- instructores de Forever que no están en la base clásica (vistos en el juego)
    for _, t in ipairs(ns.EXTRA_TRAINERS or {}) do data.trainers[#data.trainers + 1] = t end
    for k, v in pairs(seed.rankCost or {}) do data.rankCost[k] = v end
    for k, v in pairs(seed.vendor or {}) do data.vendor[k] = v end
    return data
end

function ns.CraftData()
    if not data then
        local ok, res = pcall(Load)
        if not ok then
            ns.Log("datos de recetas", res)
            data = { byLine = {}, bySpell = {}, items = {}, npcs = {}, trainers = {}, rankCost = {}, vendor = {} }
        end
    end
    return data
end

-- Precio al que lo vende cualquier vendedor (hilo, viales, fundente...): sirve aunque no hayas visitado ninguno
function ns.SeedVendorPrice(id)
    local d = ns.CraftData()
    return d.vendor[id]
end

---------------------------------------------------------------------------
-- Recetas
---------------------------------------------------------------------------
local spellNames = {}
function ns.RecipeName(rec)
    local n = spellNames[rec.s]
    if n then return n end
    if C_Spell and C_Spell.GetSpellName then
        local ok, v = pcall(C_Spell.GetSpellName, rec.s)
        if ok and type(v) == "string" and v ~= "" and not ns.IsSecret(v) then n = v end
    end
    if not n and GetSpellInfo then
        local ok, v = pcall(GetSpellInfo, rec.s)
        if ok and type(v) == "string" and v ~= "" and not ns.IsSecret(v) then n = v end
    end
    if n then spellNames[rec.s] = n end
    return n or rec.en or ("#" .. rec.s)
end

-- Colores como en la ventana del juego: naranja hasta la amarilla, amarilla hasta la mitad, verde hasta la gris
function ns.RecipeColor(rec, s)
    if s < (rec.k or 1) then return nil end
    local y, g = rec.y or 0, rec.g or 0
    if g <= 0 then return "optimal" end
    if y <= 0 then y = g end
    if s < y then return "optimal" end
    if s < (y + g) / 2 then return "medium" end
    if s < g then return "easy" end
    return "trivial"
end

-- ¿Ya la sabes? Por el número de la receta (ventana moderna) o por su nombre
local knownCache = {}
function ns.KnowsRecipe(line, rec)
    if rec.a then return true end
    local book = ns.char and ns.char.recipes and ns.char.recipes[line]
    if not book then return false end
    local c = knownCache[line]
    if not c or c.book ~= book or c.at ~= (ns.char.recipesAt and ns.char.recipesAt[line]) then
        c = { book = book, at = ns.char.recipesAt and ns.char.recipesAt[line], ids = {} }
        for _, r in pairs(book) do if r.id then c.ids[r.id] = true end end
        knownCache[line] = c
    end
    if c.ids[rec.s] then return true end
    return book[ns.RecipeName(rec)] ~= nil
end

---------------------------------------------------------------------------
-- PNJ: posición, bando y distancia
---------------------------------------------------------------------------
-- Los de las capitales: la base da la capital por un recuadro que a veces se sale de la ciudad (Ventormenta
-- llega hasta las afueras). El propio mapa del juego dice si ese punto de la zona es ya la ciudad.
local function Resolve(npc)
    if npc.resolved then return end
    npc.resolved = true
    if not (npc.am and C_Map and C_Map.GetMapInfoAtPosition) then return end
    local ok, info = pcall(C_Map.GetMapInfoAtPosition, npc.am, npc.ax / 100, npc.ay / 100)
    if ok and type(info) == "table" and info.mapID == npc.am then
        npc.map, npc.x, npc.y = npc.am, npc.ax, npc.ay
    end
end

local function NpcPoint(npc, label)
    if not npc or not npc.map or npc.map == 0 then return nil end
    Resolve(npc)
    return { map = npc.map, x = npc.x, y = npc.y,
        name = npc.n .. (label and label ~= "" and (" (" .. label .. ")") or "") }
end
ns.NpcPoint = NpcPoint

local function SideOK(f)
    if f == "X" then return false end
    return ns.SideOK(f or "C")
end

-- El más cercano de una lista de PNJ; los de otro continente, después (y antes las capitales)
local CAPITALS = { [1453] = true, [1455] = true, [1457] = true, [1454] = true, [1456] = true, [1458] = true }
local function Nearest(list, label)
    local best, bestD, bestNpc
    for _, npc in ipairs(list) do
        local pt = NpcPoint(npc, label and label(npc))
        if pt then
            local d = ns.Distance(pt)
            local score = d or (CAPITALS[npc.map] and 1e7 or 2e7)
            if not bestD or score < bestD then best, bestD, bestNpc = pt, score, npc end
        end
    end
    return best, bestNpc, (bestD and bestD < 1e7) and bestD or nil
end
ns.NearestNpc = Nearest

-- Dónde está (zona y coordenadas) para el texto
-- Nombre de una zona para la línea «Zona:» de la tarjeta; apunta su mapa para poner delante el
-- iconito que abre el mapa del juego en esa zona
ns.zoneByName = {}
function ns.ZoneTag(map)
    local name = ns.MapName(map)
    if name and map and not ns.zoneByName[name] then
        ns.zoneByName[name] = map
        ns.linkDirty = true
    end
    return name
end

-- (apunta cada sitio para que la tarjeta le ponga detrás el botón del mapa)
ns.placeByText = {}
function ns.PlaceText(pt)
    if not pt then return "" end
    local text = ("%s (%.0f, %.0f)"):format(ns.MapName(pt.map), pt.x, pt.y)
    if not ns.placeByText[text] then ns.linkDirty = true end
    ns.placeByText[text] = { map = pt.map, x = pt.x, y = pt.y, name = pt.name or text }
    return text
end

---------------------------------------------------------------------------
-- Instructores
---------------------------------------------------------------------------
local RANK_MIN = { 1, 50, 125, 200 } -- habilidad que pide cada rango

-- El instructor más cercano de tu bando que enseña el rango "rank" (1 aprendiz ... 4 artesano)
-- Si no se conoce ninguno con ese rango, nil (y el segundo valor dice si hay alguno de la profesión)
function ns.TrainerFor(line, rank)
    local d = ns.CraftData()
    local list, any = {}, false
    for _, t in ipairs(d.trainers) do
        local max = t.lines[line]
        if max and SideOK(t.f) then
            any = true
            if max >= (rank or 1) then list[#list + 1] = t end
        end
    end
    local pt, npc, dist = Nearest(list, function(t) return t.s end)
    if pt then pt.name = (ns.L("%s, instructor de %s")):format(npc.n, ns.ProfName(line)) end
    return pt, any, npc, dist
end

-- Cuánto cuesta aprender el rango y qué habilidad pide
function ns.RankCost(line, rank)
    local d = ns.CraftData()
    return d.rankCost[line .. ":" .. rank], RANK_MIN[rank]
end

---------------------------------------------------------------------------
-- De dónde sale una receta que aún no sabes
---------------------------------------------------------------------------
-- Devuelve { text, pt, cost, kind, ok } o nil. ok = se puede conseguir sin suerte (instructor, vendedor,
-- misión o subasta con precio).
function ns.RecipeSource(rec)
    local d = ns.CraftData()
    -- instructor
    if rec.t and #rec.tr > 0 then
        local list = {}
        for _, e in ipairs(rec.tr) do
            local npc = d.npcs[e]
            if npc and SideOK(npc.f) then list[#list + 1] = npc end
        end
        local pt, npc, dist = Nearest(list)
        if pt then
            return { kind = "trainer", ok = true, cost = rec.t, pt = pt,
                text = (ns.L("se aprende con el instructor %s, %s, por %s")):format(npc.n, ns.PlaceText(pt), ns.Money(rec.t)),
                short = ns.L("instructor") }
        end
    end
    -- objeto de receta
    local best
    for _, id in ipairs(rec.i or {}) do
        local it = d.items[id]
        if it then
            local itemName = ns.ItemName(id, it.en)
            -- vendedor de tu bando
            local vendors = {}
            local limited = false
            for _, v in ipairs(it.v) do
                local npc = d.npcs[v[1]]
                if npc and SideOK(npc.f) then vendors[#vendors + 1] = npc; if v[2] > 0 then limited = true end end
            end
            local pt, npc = Nearest(vendors)
            local rep = it.rep and ns.L(" (pide reputación)") or ""
            if pt then
                local cand = { kind = "vendor", ok = not it.rep, cost = it.buy, pt = pt, item = id,
                    text = (ns.L("%s: la vende %s, %s, por %s%s%s")):format(itemName, npc.n, ns.PlaceText(pt), ns.Money(it.buy),
                        limited and ns.L(" (pocas unidades, vuelve a salir con el tiempo)") or "", rep),
                    short = ns.L("vendedor") }
                if not best or (not best.ok and cand.ok) then best = cand end
            end
            -- subasta
            local ah = ns.Price(id)
            if ah and not it.bop and (not best or not best.ok or (best.kind ~= "trainer" and ah < (best.cost or 0) * 0.8)) then
                best = { kind = "ah", ok = true, cost = ah, item = id, pt = ns.AuctionPoint(),
                    text = (ns.L("%s: cómprala en la subasta (unos %s)")):format(itemName, ns.Money(ah)), short = ns.L("subasta") }
            end
            -- misión
            if not best and it.qu[1] then
                local q = it.qu[1]
                local giver = q.giver and d.npcs[q.giver]
                local qpt = giver and SideOK(giver.f) and NpcPoint(giver) or nil
                best = { kind = "quest", ok = qpt ~= nil, cost = 0, pt = qpt, item = id,
                    text = (ns.L("%s: recompensa de la misión «%s» (nivel %d)%s")):format(itemName, q.title, q.lv,
                        qpt and ((ns.L(", la da %s en %s")):format(giver.n, ns.PlaceText(qpt))) or "") , short = ns.L("misión") }
            end
            -- botín
            if not best or not best.ok then
                local drops = {}
                for _, dr in ipairs(it.d) do
                    local npc = d.npcs[dr[1]]
                    if npc then drops[#drops + 1] = npc end
                end
                local txt
                if it.dw and it.dw > 25 then
                    txt = (ns.L("%s: botín al azar de bichos (rara); mírala en la subasta")):format(itemName)
                elseif drops[1] then
                    local pt2 = NpcPoint(drops[1])
                    txt = (ns.L("%s: la suelta %s (nivel %d)%s")):format(itemName, drops[1].n, drops[1].lv,
                        pt2 and (" " .. ns.L("en") .. " " .. ns.PlaceText(pt2)) or "")
                    if not best then best = { kind = "drop", ok = false, pt = pt2, item = id, text = txt, short = ns.L("botín") } end
                elseif it.go then
                    txt = (ns.L("%s: sale en cofres; mírala en la subasta")):format(itemName)
                end
                if txt and not best then best = { kind = "drop", ok = false, item = id, text = txt, short = ns.L("botín") } end
            end
        end
    end
    return best
end

---------------------------------------------------------------------------
-- Todas las recetas de una profesión que podrías hacer con tu habilidad (sepas o no)
---------------------------------------------------------------------------
function ns.RecipesFor(line, s)
    local d = ns.CraftData()
    local out = {}
    for _, rec in ipairs(d.byLine[line] or {}) do
        if (rec.k or 1) <= s then out[#out + 1] = rec end
    end
    return out
end

---------------------------------------------------------------------------
-- Para Plan de Equipo: piezas de equipo que puedes fabricar tú, porque ya sabes la receta o porque la
-- puedes aprender (instructor, vendedor, misión, botín, subasta...). De todas tus profesiones y a cualquier
-- habilidad (skill > rank = aún te falta subir). Sin fuente conocida, source = nil.
-- Plan de Equipo decide cuáles mejoran lo que llevas.
-- { { item, line, prof, name, known, skill, rank, cost, canMake, missing = { {id, n, name} },
--     source = { kind, short, text, cost } , go = función (flecha a donde se aprende) } }
---------------------------------------------------------------------------
local NOT_GEAR = { [""] = true, INVTYPE_AMMO = true, INVTYPE_BAG = true, INVTYPE_QUIVER = true,
    INVTYPE_TABARD = true, INVTYPE_BODY = true }

-- GetItemInfoInstant: en clientes nuevos solo existe como C_Item.GetItemInfoInstant (sin él, Plan de Equipo
-- no veía ninguna pieza fabricada)
local function InstantFn()
    local ci = rawget(_G, "C_Item")
    if type(ci) == "table" and type(ci.GetItemInfoInstant) == "function" then return ci.GetItemInfoInstant end
    return rawget(_G, "GetItemInfoInstant")
end
ns.ItemInfoInstantFn = InstantFn

-- El hueco del objeto si es una pieza de equipo (nil si no lo es o no se sabe)
function ns.IsGearItem(id)
    local instant = InstantFn()
    if not (instant and id) then return nil end
    local ok, _, _, _, loc = pcall(instant, id)
    if ok and loc and not NOT_GEAR[loc] then return loc end
    return nil
end

-- accept(objeto, hueco): opcional, para descartar pronto lo que no va en el hueco que se mira
function ns.GearRecipes(accept)
    local d = ns.CraftData()
    local instant = InstantFn()
    local out = {}
    if not instant then return out end
    for line, p in pairs(ns.profs or {}) do
        local meta = ns.PROFS[line]
        if meta and meta.kind == "craft" then
            local rank = p.rank or 0
            for _, rec in ipairs(d.byLine[line] or {}) do
                local loc
                if rec.p then
                    local ok, _, _, _, l = pcall(instant, rec.p)
                    loc = ok and l or nil
                end
                if loc and not NOT_GEAR[loc] and (not accept or accept(rec.p, loc)) then
                    local known = ns.KnowsRecipe(line, rec) and true or false
                    local src = (not known) and ns.RecipeSource(rec) or nil
                    do
                        local cost, unknown, canMake, missing = ns.Mats(rec.r)
                        local miss = {}
                        for _, m in ipairs(missing or {}) do
                            miss[#miss + 1] = { id = m.id, n = m.n, name = ns.ItemName(m.id) }
                        end
                        local c = { item = rec.p, line = line, prof = ns.ProfName(line), name = ns.RecipeName(rec),
                            known = known, skill = rec.k or 1, rank = rank, cost = (not unknown) and cost or nil,
                            costText = (not unknown and cost > 0) and ns.Money(cost) or nil,
                            canMake = canMake, missing = miss }
                        if src then
                            c.source = { kind = src.kind, short = src.short, text = src.text, cost = src.cost, ok = src.ok }
                            if src.pt then c.go = function() ns.SetWaypoint(src.pt) end end
                        end
                        out[#out + 1] = c
                    end
                end
            end
        end
    end
    return out
end

-- Para Plan de Equipo («Nadie aún»): todas las piezas de equipo que se fabrican en el juego, de cualquier
-- profesión, con su precio en la subasta (si se ha visto) y lo que cuestan sus materiales.
-- accept(objeto, hueco) opcional. { { item, line, prof, skill, price, priceText, cost, costText } }
function ns.AllGearRecipes(accept)
    local d = ns.CraftData()
    local out, seen = {}, {}
    for line, meta in pairs(ns.PROFS) do
        if meta.kind == "craft" then
            for _, rec in ipairs(d.byLine[line] or {}) do
                if rec.p and not seen[rec.p] then
                    local loc = ns.IsGearItem(rec.p)
                    if loc and (not accept or accept(rec.p, loc)) then
                        seen[rec.p] = true
                        local price = ns.Price(rec.p)
                        local cost, unknown = ns.Mats(rec.r)
                        out[#out + 1] = { item = rec.p, line = line, prof = ns.ProfName(line), skill = rec.k or 1,
                            price = price, priceText = price and ns.Money(price) or nil,
                            cost = (not unknown) and cost or nil,
                            costText = (not unknown and cost and cost > 0) and ns.Money(cost) or nil }
                    end
                end
            end
        end
    end
    return out
end
