-- Plan de Oficios: qué te conviene hacer ahora en cada profesión.
-- Objetivo (ns.char.mode):
--   subir: la forma más rápida y barata de ganar puntos
--   oro:   lo que más dinero te deja (recoger lo que más vale, fabricar con beneficio)
-- Zonas (ns.char.zoneMode), para recolección y desuello:
--   seguro:      lo mejor en zonas de tu nivel de personaje
--   max:         lo mejor para tu nivel de profesión, aunque la zona sea de más nivel que tú
local ADDON, ns = ...

ns.plan = {}

local function Level() return UnitLevel("player") or 1 end
local function Mode() return ns.char.mode == "oro" and "oro" or "subir" end
ns.Mode = Mode
local function ZoneMode() return ns.char and ns.char.zoneMode == "max" and "max" or "seguro" end
ns.ZoneMode = ZoneMode

-- Probabilidad de ganar un punto al recoger un nodo que pide req con tu habilidad s
local function Chance(req, s)
    if s < req then return 0 end
    if s < req + 25 then return 1 end
    return math.max(0, (req + 100 - s) / 75)
end
ns.Chance = Chance

local function ChanceColor(ch)
    if ch >= 1 then return "ff8040", "naranja" end
    if ch >= 0.5 then return "ffff00", "amarilla" end
    if ch > 0 then return "40c040", "verde" end
    return "808080", "gris"
end

---------------------------------------------------------------------------
-- Bolsas
---------------------------------------------------------------------------
function ns.BagItems()
    local out = {}
    local numSlots = (C_Container and C_Container.GetContainerNumSlots) or rawget(_G, "GetContainerNumSlots")
    local itemID = (C_Container and C_Container.GetContainerItemID) or rawget(_G, "GetContainerItemID")
    if not (numSlots and itemID) then return out end
    for _, bag in ipairs(ns.BagList()) do
        for slot = 1, (numSlots(bag) or 0) do
            local id = itemID(bag, slot)
            if id and not out[id] then out[id] = ns.Count(id) end
        end
    end
    return out
end

-- Ligado (soulbound / ligado a misión): no se puede vender en la subasta.
local scanTip
local function TooltipBound(bag, slot)
    if not scanTip then
        scanTip = CreateFrame("GameTooltip", "KbOficiosScanTip", nil, "GameTooltipTemplate")
        scanTip:SetOwner(WorldFrame, "ANCHOR_NONE")
    end
    scanTip:ClearLines()
    if not scanTip.SetBagItem then return false end
    local ok = pcall(scanTip.SetBagItem, scanTip, bag, slot)
    if not ok then return false end
    local bound = { [rawget(_G, "ITEM_SOULBOUND") or "Soulbound"] = true, [rawget(_G, "ITEM_BIND_QUEST") or "Quest Item"] = true,
        [rawget(_G, "ITEM_BNETACCOUNTBOUND") or "-"] = true, [rawget(_G, "ITEM_ACCOUNTBOUND") or "-"] = true }
    for i = 2, math.min(scanTip:NumLines(), 6) do
        local fs = _G["KbOficiosScanTipTextLeft" .. i]
        local t = fs and fs:GetText()
        if t and not ns.IsSecret(t) and bound[t] then return true end
    end
    return false
end

local function SlotBound(bag, slot)
    if C_Container and C_Container.GetContainerItemInfo then
        local ok, info = pcall(C_Container.GetContainerItemInfo, bag, slot)
        if ok and type(info) == "table" then
            if info.isBound ~= nil then return info.isBound, info.stackCount or 1 end
            return TooltipBound(bag, slot), info.stackCount or 1
        end
    end
    local get = rawget(_G, "GetContainerItemInfo")
    if get then
        local ok, _, count, _, _, _, _, _, _, _, _, isBound = pcall(get, bag, slot)
        if ok then
            if isBound ~= nil then return isBound, count or 1 end
            return TooltipBound(bag, slot), count or 1
        end
    end
    return false, 1
end

ns.SlotBound = SlotBound

-- Lo que llevas en las bolsas que se puede vender: { [id] = cuántos sin ligar }. Lo ligado no cuenta.
function ns.SellableBagItems()
    local out = {}
    local numSlots = (C_Container and C_Container.GetContainerNumSlots) or rawget(_G, "GetContainerNumSlots")
    local itemID = (C_Container and C_Container.GetContainerItemID) or rawget(_G, "GetContainerItemID")
    if not (numSlots and itemID) then return out end
    for _, bag in ipairs(ns.BagList()) do
        for slot = 1, (numSlots(bag) or 0) do
            local id = itemID(bag, slot)
            if id then
                local bound, count = SlotBound(bag, slot)
                if not bound then out[id] = (out[id] or 0) + (count or 1) end
            end
        end
    end
    return out
end

---------------------------------------------------------------------------
-- Zonas
---------------------------------------------------------------------------
local countsCache, countsAt = nil, 0
local function NodeCounts()
    if countsCache and GetTime() - countsAt < 10 then return countsCache end
    countsCache, countsAt = {}, GetTime()
    for map, list in pairs(ns.db.nodes) do
        local c = {}
        for _, n in pairs(list) do c[n.k] = (c[n.k] or 0) + 1 end
        countsCache[map] = c
    end
    return countsCache
end

local function AllZones()
    local list, known = {}, {}
    for _, z in ipairs(ns.ZONES) do list[#list + 1] = z; known[z.map] = true end
    for map in pairs(ns.db.nodes) do
        if not known[map] then list[#list + 1] = { map = map, learned = true, nodes = {}, side = "C" } end
    end
    return list
end

local function Weight(z, k, counts)
    local d = z.nodes[k] or 0
    local seen = counts and counts[k] or 0
    if seen >= 6 then return math.max(d, math.min(4, seen / 8)) end
    if d == 0 and seen > 0 then return 0.5 end
    return d
end

-- ¿Es segura la zona para tu nivel? Que ni su parte más alta pase de 4 niveles por encima de ti.
-- Antes bastaba con que la zona EMPEZARA cerca de tu nivel: Tierras del Interior (40-50) salía
-- «segura» con nivel 39, y tiene leones de 47.
local SAFE_MARGIN = 4
local function ZoneSafe(z, level)
    if not (z and z.max) then return true end
    return z.max <= level + SAFE_MARGIN
end
ns.ZoneSafe = function(z, level) return ZoneSafe(z, level or Level()) end
ns.SAFE_MARGIN = SAFE_MARGIN

local function LevelFit(z, level, mode)
    if z.learned then return z.map == ns.PlayerZone() end
    if ZoneMode() == "max" then return true end
    if not ZoneSafe(z, level) then return false end
    -- subir: tampoco zonas muy bajas, donde ya no hay lo de tu nivel de profesión
    if mode == "subir" then return z.max >= level - 6 end
    return true
end

-- Aviso si la zona (o parte de ella) es de más nivel que tú
local function DangerLine(z, level)
    if not (z and z.min and z.max) then return end
    if z.min > level + 2 then
        return (ns.L("|cffff7040Ojo:|r la zona es de nivel %d-%d y tú eres %d. Ve con cuidado o acompañado.")):format(z.min, z.max, level)
    elseif z.max > level + 2 then
        return (ns.L("|cffff7040Ojo:|r en partes de la zona hay bichos de hasta nivel %d (tú eres %d): quédate donde son de tu nivel.")):format(z.max, level)
    end
end

local function ZoneLevelText(z)
    if z.learned or not z.min then return "" end
    return (ns.L(" (nivel %d-%d)")):format(z.min, z.max)
end

-- Un punto de la zona para la flecha: el nodo conocido más útil, o el centro
local function ZonePoint(z, keys)
    for _, e in ipairs(keys or {}) do
        for _, n in pairs(ns.db.nodes[z.map] or {}) do
            if n.k == e.k then
                return { map = z.map, x = n.x / 100, y = n.y / 100, name = ns.MapName(z.map) .. ": " .. ns.ItemName(e.k) }
            end
        end
    end
    return { map = z.map, x = 50, y = 50, name = ns.MapName(z.map) }
end

---------------------------------------------------------------------------
-- La ficha del recuadro (e.tip): corta y con estructura. e.lines sigue siendo el texto de las tarjetas.
--   act    qué hacer, en una línea
--   warn   avisos (pocos y cortos)
--   facts  { etiqueta, valor, detalle en gris al lado }
--   lists  { title, right, color, items = { { text, right, icon, sub } } }
--   hint   un solo consejo corto, en gris
---------------------------------------------------------------------------
local function Tip(e)
    e.tip = e.tip or { warn = {}, facts = {}, lists = {} }
    return e.tip
end
local function Fact(e, label, value, dim)
    local t = Tip(e)
    t.facts[#t.facts + 1] = { label, value, dim }
end
local function Warn(e, text)
    local t = Tip(e)
    t.warn[#t.warn + 1] = text
end
local function List(e, title, right, color)
    local t = Tip(e)
    local l = { title = title, right = right, color = color, items = {} }
    t.lists[#t.lists + 1] = l
    return l
end
local function Item(l, text, right, icon, sub)
    l.items[#l.items + 1] = { text = text, right = right, icon = icon, sub = sub }
end
ns.Tip, ns.TipFact, ns.TipWarn, ns.TipList, ns.TipItem = Tip, Fact, Warn, List, Item

-- Peligro de la zona, corto
local function ShortDanger(z, level)
    if not (z and z.min and z.max) then return end
    if z.min > level + 2 then return (ns.L("Zona de nivel %d-%d (eres %d)")):format(z.min, z.max, level) end
    if z.max > level + 2 then return (ns.L("Hay bichos de hasta nivel %d (eres %d)")):format(z.max, level) end
end
local function LevelRange(z)
    if z and z.min and not z.learned then return (ns.L("nivel %d-%d")):format(z.min, z.max) end
end

---------------------------------------------------------------------------
-- Otras zonas: por si en la mejor hay mucha gente recogiendo lo mismo.
-- El plan guarda hasta ALT_MAX zonas buenas (la mejor primero). Con la rueda (o Ctrl+clic) en la
-- línea del recuadro, o el botón «Otra zona» del diario, el jugador elige otra:
--   ns.char.altZone[línea] = { map = mapa, t = hora }
-- La elección dura ALT_TTL (la gente va y viene). Si esa zona deja de estar entre las opciones
-- (subes de nivel, cambias de objetivo...), el plan vuelve solo a la mejor.
---------------------------------------------------------------------------
local ALT_MAX, ALT_TTL, ALT_MIN_SHARE = 4, 3 * 3600, 0.2
ns.ALT_TTL = ALT_TTL

local function ZoneByMap(map)
    for _, z in ipairs(ns.ZONES) do if z.map == map then return z end end
end

local function ChosenMap(line)
    local t = ns.char and ns.char.altZone and ns.char.altZone[line]
    if type(t) ~= "table" or not t.map then return nil end
    if time() - (t.t or 0) > ALT_TTL then ns.char.altZone[line] = nil; return nil end
    return t.map
end

-- opts: ya ordenadas (la mejor primero); mapOf(opción) = su mapa. Devuelve la opción que toca.
local function ChooseAlt(e, line, opts, mapOf)
    e.alts, e.altMaps = opts, {}
    for i, o in ipairs(opts) do e.altMaps[i] = mapOf(o) end
    local want, idx = ChosenMap(line), 1
    if want then
        for i, m in ipairs(e.altMaps) do if m == want then idx = i end end
    end
    e.altIdx = idx
    return opts[idx], idx
end

-- Cambia la zona de una línea del plan. step: 1 = la siguiente, -1 = la anterior.
function ns.CycleZone(e, step)
    if not (e and e.line and e.altMaps and #e.altMaps > 1) then return false end
    local n = #e.altMaps
    local idx = ((e.altIdx or 1) - 1 + (step or 1)) % n + 1
    ns.char.altZone = ns.char.altZone or {}
    if idx == 1 then
        ns.char.altZone[e.line] = nil
    else
        ns.char.altZone[e.line] = { map = e.altMaps[idx], t = time() }
    end
    local name = ns.ProfName and ns.ProfName(e.line) or e.name or ""
    if idx == 1 then
        ns.Print((ns.L("%s: vuelves a la mejor zona, %s.")):format(name, ns.MapName(e.altMaps[1])))
    else
        ns.Print((ns.L("%s: ahora te mando a %s (zona %d de %d). Con la rueda vuelves a la mejor.")):format(
            name, ns.MapName(e.altMaps[idx]), idx, n))
    end
    return true
end

-- ¿Merece la pena como alternativa? Que dé al menos una parte de lo que da la mejor.
local function GoodAlt(score, best)
    if (best or 0) <= 0 then return true end
    return (score or 0) >= best * ALT_MIN_SHARE
end

-- La ficha y el diario: las demás zonas. right(i) = texto a la derecha (su ritmo), o nil.
local function AltZones(e, right)
    if not (e.altMaps and #e.altMaps > 1) then return end
    local l = List(e, ns.L("Otras zonas, por si hay mucha gente"))
    local names = {}
    for i, map in ipairs(e.altMaps) do
        if i ~= e.altIdx then
            local lr = LevelRange(ZoneByMap(map))
            local txt = ns.MapName(map) .. (lr and ("  |cff999999" .. lr .. "|r") or "")
            if i == 1 then txt = txt .. " |cffffd100" .. ns.L("(la mejor)") .. "|r" end
            Item(l, txt, right and right(i) or nil)
            names[#names + 1] = ns.ZoneTag(map) .. (i == 1 and (" " .. ns.L("(la mejor)")) or "")
        end
    end
    e.lines[#e.lines + 1] = ns.L("|cffffd100Otras zonas:|r ") .. table.concat(names, ", ")
    if e.altIdx > 1 then
        e.lines[#e.lines + 1] = (ns.L("|cffaaaaaaHas elegido esta zona (la %d de %d). Se vuelve sola a la mejor en 3 horas.|r")):format(e.altIdx, #e.altMaps)
    end
end

-- Marca en la línea corta que vas a una zona elegida por ti
local function AltShort(e)
    if e.altIdx and e.altIdx > 1 and e.short then
        e.short = e.short .. ("  |cff999999(%d/%d)|r"):format(e.altIdx, #e.altMaps)
    end
end

-- La zona a la que el plan te manda ahora para una profesión (para medir el ritmo)
function ns.PlanZoneFor(line)
    for _, e in ipairs(ns.plan or {}) do
        if e.line == line then return e.zone end
    end
end

---------------------------------------------------------------------------
-- Recolección (Herboristería, Minería)
---------------------------------------------------------------------------
local function GatherPlan(e, line, mode)
    local s, level = e.rank, Level()
    local counts = NodeCounts()
    local cands = {}
    for _, z in ipairs(AllZones()) do
        if ns.SideOK(z.side) then
            local zc = counts[z.map]
            local keys, pts, val, rate, points = {}, 0, 0, 0, 0
            local seenKeys = {}
            for k in pairs(z.nodes) do seenKeys[k] = true end
            for k in pairs(zc or {}) do seenKeys[k] = true end
            for k in pairs(seenKeys) do
                local info = ns.NodeInfo(k)
                if info and info.prof == line and s >= (info.skill or 1) then
                    local w = Weight(z, k, zc)
                    if w > 0 then
                        -- puntos conocidos donde sale (o, sin ellos, lo que dice la tabla de la zona)
                        local pk = (zc and zc[k]) or 0
                        if pk == 0 then pk = (z.nodes[k] or 0) * 5 end
                        points = points + pk
                        keys[#keys + 1] = { k = k, ch = Chance(info.skill or 1, s), price = ns.SellValue(k) or 0, pk = pk, w = w }
                    end
                end
            end
            -- Por HORA, no por nodo: cuántos se recogen de verdad (medido por ti y la hermandad, o
            -- estimado: la zona entera con un tope, y a cada tipo su parte por sus puntos). Muchos
            -- puntos de Invernalia dan más que pocos de Gromsanguina, aunque cada una valga más.
            local prior = ns.RatePrior and ns.RatePrior(points) or 0
            for _, kk in ipairs(keys) do
                local r = kk.w
                if ns.NodeRate then r = ns.NodeRate(z.map, kk.k, line, points > 0 and prior * kk.pk / points or 0) end
                kk.w = r
                pts = pts + r * kk.ch
                val = val + r * kk.price * (ns.YIELD[line] or 2)
                rate = rate + r
            end
            if #keys > 0 then
                cands[#cands + 1] = { z = z, fits = LevelFit(z, level, mode), pts = pts, val = val, keys = keys,
                    rate = rate, points = points, hours = ns.RateHours and ns.RateHours(z.map, line) or 0 }
            end
        end
    end
    local key = mode == "subir" and "pts" or "val"
    table.sort(cands, function(a, b)
        if a.fits ~= b.fits then return a.fits end
        if a[key] ~= b[key] then return a[key] > b[key] end
        return (a.z.min or 99) < (b.z.min or 99)
    end)
    -- en modo subir, si en tu nivel nada da puntos, la mejor zona que sí dé
    local note
    if mode == "subir" and ZoneMode() == "seguro" and cands[1] and cands[1].pts == 0 then
        local best
        for _, c in ipairs(cands) do
            if c.pts > 0 and ZoneSafe(c.z, level) and (not best or c.pts > best.pts) then best = c end
        end
        if best then
            note = ns.L("En las zonas de tu nivel ya no ganas puntos: te conviene una zona más baja.")
            table.insert(cands, 1, best)
        end
    end
    -- las opciones: la mejor y otras que también te vengan bien (sin repetir zona)
    local opts, used = {}, {}
    local first = cands[1]
    for _, c in ipairs(cands) do
        if #opts >= ALT_MAX then break end
        if not used[c.z.map] then
            local ok = c == first
            if not ok and GoodAlt(c[key], first[key]) then
                if c.fits then ok = true
                elseif not first.fits and not c.z.learned and ZoneSafe(c.z, level) then ok = true end
            end
            if ok then opts[#opts + 1] = c; used[c.z.map] = true end
        end
    end
    local pick = ChooseAlt(e, line, opts, function(c) return c.z.map end)
    -- lo siguiente que se desbloquea
    local nextReq
    for k, info in pairs(ns.NODES) do
        if info.prof == line and info.skill > s and (not nextReq or info.skill < nextReq.skill) then
            nextReq = { skill = info.skill, k = k }
        end
    end
    e.lines = {}
    if not pick then
        e.short = ns.L("no sé dónde recoger aún")
        e.lines[#e.lines + 1] = ns.L("Recoge lo que veas: el addon aprende los nodos de cada zona.")
        Tip(e).act = ns.L("Recoge lo que veas: así aprendo dónde están los nodos.")
        return
    end
    table.sort(pick.keys, function(a, b)
        if mode == "subir" and a.ch ~= b.ch then return a.ch > b.ch end
        return a.price * a.w > b.price * b.w
    end)
    local z = pick.z
    e.zone = z.map
    e.short = ns.MapName(z.map)
    if pick.keys[1] then e.short = e.short .. " · " .. ns.ItemName(pick.keys[1].k) end
    AltShort(e)
    e.lines[#e.lines + 1] = (ns.L("|cffffd100Zona:|r %s%s")):format(ns.ZoneTag(z.map), ZoneLevelText(z))
    Tip(e).act = (ns.L("Recoge en %s")):format(ns.MapName(z.map)) .. (LevelRange(z) and ("  |cff999999" .. LevelRange(z) .. "|r") or "")
    Tip(e).hint = note
    if ZoneMode() == "seguro" and not pick.fits and not z.learned then
        Warn(e, ns.L("No hay zona segura de tu nivel: esta es la menos mala"))
    end
    if ShortDanger(z, level) then Warn(e, ShortDanger(z, level)) end
    if note then e.lines[#e.lines + 1] = "|cffffa040" .. note .. "|r" end
    if ZoneMode() == "seguro" and not pick.fits and not z.learned then
        e.lines[#e.lines + 1] = ns.L("|cffff7040No hay ninguna zona segura de tu nivel para esto:|r esta es la menos mala. Sube algún nivel o ve acompañado.")
    end
    local danger = DangerLine(z, level)
    if danger then e.lines[#e.lines + 1] = danger end
    local parts = {}
    for i = 1, math.min(6, #pick.keys) do
        local k = pick.keys[i]
        local code = ChanceColor(k.ch)
        local price = k.price > 0 and (" " .. ns.Money(k.price, true)) or ""
        parts[#parts + 1] = ("|cff%s%s|r%s"):format(code, ns.ItemName(k.k), mode == "oro" and price or "")
    end
    e.lines[#e.lines + 1] = ns.L("Recoge: ") .. table.concat(parts, ", ")
    if mode == "oro" then
        Fact(e, ns.L("Ritmo"), "~" .. ns.Money(pick.val, true) .. ns.L("/h"))
    else
        Fact(e, ns.L("Ritmo"), ("~%d %s"):format(math.floor((pick.pts or 0) + 0.5), ns.L("puntos/h")))
    end
    local nodesList = List(e, ns.L("Nodos"))
    for i = 1, math.min(5, #pick.keys) do
        local k = pick.keys[i]
        Item(nodesList, ("|cff%s%s|r"):format(ChanceColor(k.ch), ns.ItemName(k.k)),
            (mode == "oro" and k.price > 0) and ns.Money(k.price, true) or nil, ns.ItemIcon(k.k))
    end
    AltZones(e, function(i)
        local c = e.alts[i]
        if mode == "oro" then return (c.val or 0) > 0 and ("~" .. ns.Money(c.val, true) .. ns.L("/h")) or nil end
        return ("~%d %s"):format(math.floor((c.pts or 0) + 0.5), ns.L("puntos/h"))
    end)
    -- ritmo: por hora, medido o estimado
    if mode == "oro" then
        e.lines[#e.lines + 1] = (ns.L("|cffffd100Ritmo:|r ~%s por hora (unos %d nodos/h).")):format(ns.Money(pick.val, true), math.floor((pick.rate or 0) + 0.5))
    else
        e.lines[#e.lines + 1] = (ns.L("|cffffd100Ritmo:|r unos %d nodos/h, ~%d puntos por hora.")):format(math.floor((pick.rate or 0) + 0.5), math.floor((pick.pts or 0) + 0.5))
    end
    if (pick.hours or 0) >= 0.5 then
        e.lines[#e.lines + 1] = (ns.L("|cff999999Medido: %.1f h recogiendo aquí (tú y la hermandad).|r")):format(pick.hours)
    else
        e.lines[#e.lines + 1] = (ns.L("|cff999999Estimado por los %d puntos de recogida conocidos en la zona; se afina solo al recoger aquí.|r")):format(pick.points or 0)
    end
    e.rate, e.rateHours = pick.rate, pick.hours
    local known = 0
    for _, n in pairs(ns.db.nodes[z.map] or {}) do
        local info = ns.NodeInfo(n.k)
        if info and info.prof == line then known = known + 1 end
    end
    e.lines[#e.lines + 1] = known > 0 and (ns.L("Nodos conocidos en la zona: %d (tuyos y de tus compañeros).")):format(known)
        or ns.L("Aún no hay nodos apuntados en esta zona: se marcan solos al recoger.")
    if ns.route and ns.route.map == z.map and (ns.route.skipped or 0) > 0 then
        e.lines[#e.lines + 1] = (ns.L("|cffaaaaaa%d nodos sueltos quedan fuera de la ruta: obligaban a un desvío muy largo.|r")):format(ns.route.skipped)
    end
    if nextReq then
        e.lines[#e.lines + 1] = (ns.L("A %d podrás recoger %s.")):format(nextReq.skill, ns.ItemName(nextReq.k))
        Fact(e, (ns.L("A %d")):format(nextReq.skill), ns.ItemName(nextReq.k))
    end
    -- la flecha: el siguiente nodo de la ruta si ya estás allí
    if ns.PlayerZone() == z.map and ns.route and ns.route.map == z.map then
        local nxt = ns.NextNode()
        if nxt then e.target = ns.NodePoint(nxt, z.map) end
    end
    e.target = e.target or ZonePoint(z, pick.keys)
    e.action = "route"
end

-- Para la pestaña «Oficio en Zona»: por zona, lo que te da cada profesión de recoger
-- (Minería, Herboristería, Desuello y Pesca) para SUBIRLA con tu habilidad de ahora.
-- lines: { [línea] = true } con las que cuentan (nil = todas las que tienes).
-- Devuelve { [mapa] = { map, name, min, max, side, profs = { [línea] = { pts (0-3), rank, names = {...},
--   from, to (pesca), point = { map, x, y, name } } } }, y true si los bichos de Desuello aún se están cargando.
function ns.LevelZones(lines)
    local out = {}
    if not (ns.char and ns.db) then return out, false end
    local zinfo = {}
    for _, z in ipairs(ns.ZONES) do zinfo[z.map] = z end
    local function Zone(map)
        local e = out[map]
        if not e then
            local z = zinfo[map]
            e = { map = map, name = ns.MapName(map), min = z and z.min, max = z and z.max, side = z and z.side or "C", profs = {} }
            out[map] = e
        end
        return e
    end
    local function Want(line) return ns.profs[line] and (not lines or lines[line]) and true or false end
    -- recolección: cada nodo que te da puntos (naranja, amarillo, verde), por lo que abunda
    local counts = NodeCounts()
    for _, line in ipairs({ 186, 182 }) do
        if Want(line) then
            local s = ns.profs[line].rank or 1
            local cands, top = {}, 0
            for _, z in ipairs(ns.ZONES) do
                if ns.SideOK(z.side) then
                    local zc = counts[z.map]
                    local keys, pts, seen = {}, 0, {}
                    local reqs, topW = {}, 0 -- todos los nodos de la zona (también los que aún no puedes): el rango
                    for k in pairs(z.nodes) do seen[k] = true end
                    for k in pairs(zc or {}) do seen[k] = true end
                    for k in pairs(seen) do
                        local info = ns.NodeInfo(k)
                        if info and info.prof == line then
                            local w = Weight(z, k, zc)
                            if w > 0 then
                                reqs[#reqs + 1] = { req = info.skill or 1, w = w }
                                if w > topW then topW = w end
                            end
                        end
                        if info and info.prof == line and s >= (info.skill or 1) then
                            local w, ch = Weight(z, k, zc), Chance(info.skill or 1, s)
                            if w > 0 and ch > 0 then
                                pts = pts + w * ch
                                keys[#keys + 1] = { k = k, ch = ch, w = w }
                            end
                        end
                    end
                    if pts > 0 then
                        -- entre qué habilidades conviene estar aquí: desde lo más bajo que se recoge hasta que
                        -- lo principal (lo que abunda) se queda en verde (50 puntos por encima)
                        local lo, hi = nil, nil
                        for _, q in ipairs(reqs) do
                            if not lo or q.req < lo then lo = q.req end
                            if q.w >= topW * 0.2 and (not hi or q.req > hi) then hi = q.req end
                        end
                        cands[#cands + 1] = { z = z, pts = pts, keys = keys, from = lo, to = hi and math.min(300, hi + 50) }
                        if pts > top then top = pts end
                    end
                end
            end
            for _, c in ipairs(cands) do
                table.sort(c.keys, function(a, b)
                    if a.ch ~= b.ch then return a.ch > b.ch end
                    return a.w > b.w
                end)
                local names = {}
                for i = 1, math.min(3, #c.keys) do
                    names[i] = ("|cff%s%s|r"):format(ChanceColor(c.keys[i].ch), ns.ItemName(c.keys[i].k))
                end
                Zone(c.z.map).profs[line] = { pts = 3 * c.pts / top, rank = s, names = names, point = ZonePoint(c.z, c.keys),
                    from = c.from, to = c.to }
            end
        end
    end
    -- desuello: las zonas con bichos de tu rango (los mismos que el plan de Desuello)
    local loading = false
    if Want(ns.SKIN_LINE) and ns.SkinRange and ns.SkinZones then
        if ns.skinState ~= "cargado" then loading = true end
        local R = ns.SkinRange()
        local zones = R and ns.SkinZones(R, false) or {}
        local top = zones[1] and zones[1].val or 0
        for _, zz in ipairs(zones) do
            if top > 0 and zz.best then
                local names = {}
                for i = 1, math.min(2, #zz.mobs) do
                    local m = ns.skinMobs[zz.mobs[i].e]
                    local lv = m and (m.min == m.max and tostring(m.min) or (m.min .. "-" .. m.max)) or "?"
                    names[i] = ("%s (%s)"):format(ns.SkinMobName(zz.mobs[i].e), lv)
                end
                -- rango de Desuello: lo que piden el bicho más bajo y el más alto de la zona (+50, hasta verde)
                local lvLo, lvHi
                for _, mm in ipairs(zz.mobs) do
                    local m = ns.skinMobs[mm.e]
                    if m then
                        if not lvLo or m.min < lvLo then lvLo = m.min end
                        if not lvHi or m.max > lvHi then lvHi = m.max end
                    end
                end
                local sFrom = lvLo and ns.SkinSkillFor and ns.SkinSkillFor(lvLo) or nil
                local sTo = lvHi and ns.SkinSkillFor and math.min(300, ns.SkinSkillFor(lvHi) + 50) or nil
                Zone(zz.map).profs[ns.SKIN_LINE] = { pts = 3 * zz.val / top, rank = R.s, names = names, from = sFrom, to = sTo,
                    point = { map = zz.map, x = zz.best.x / 100, y = zz.best.y / 100,
                        name = ns.MapName(zz.map) .. ": " .. ns.SkinMobName(zz.best.e) } }
            end
        end
    end
    -- pesca: las zonas de tu tramo de habilidad (y, algo menos, las que ya se te quedan cortas)
    if Want(356) then
        local s = ns.profs[356].rank or 1
        for _, fz in ipairs(ns.FISH_ZONES) do
            if ns.SideOK(fz.side) and s >= fz.from then
                -- las que ya se te quedan muy cortas (Pesca 182 en una capital de 1-75) apenas cuentan:
                -- si no, llenaban la lista de «Oficio en Zona» y tapaban las zonas de tu nivel
                local pts = (s < fz.to) and 3 or (s < fz.to + 50) and 1.5 or 0.5
                local cur = out[fz.map] and out[fz.map].profs[356]
                if not cur or cur.pts < pts then
                    Zone(fz.map).profs[356] = { pts = pts, rank = s, names = {}, from = fz.from, to = fz.to,
                        point = ZonePoint({ map = fz.map }) }
                end
            end
        end
    end
    return out, loading
end

-- Qué nodos de tu zona merecen la pena (para la ruta y el minimapa): [objeto] = peso
function ns.WantedNodes()
    local out = {}
    if not ns.char then return out end
    local mode = Mode()
    local best = 0
    local list = {}
    for k, info in pairs(ns.NODES) do list[k] = info end
    for k in pairs(ns.db.nodeSkill) do list[k] = ns.NodeInfo(k) end
    local tmp = {}
    for k, info in pairs(list) do
        local p = info and ns.profs[info.prof]
        if p and p.rank >= (info.skill or 1) then
            local ch = Chance(info.skill or 1, p.rank)
            local price = ns.SellValue(k) or 0
            if price > best then best = price end
            tmp[k] = { ch = ch, price = price }
        end
    end
    for k, t in pairs(tmp) do
        local rel = best > 0 and t.price / best or 0
        if mode == "subir" then
            if t.ch > 0 then out[k] = 2 + t.ch elseif rel >= 0.3 then out[k] = 1 + rel end
        else
            if rel >= 0.1 or t.ch > 0 then out[k] = 1 + rel * 2 + t.ch * 0.2 end
        end
    end
    return out
end

---------------------------------------------------------------------------
-- Desuello
---------------------------------------------------------------------------
local function SkinPlan(e, line, mode)
    local R = ns.SkinRange()
    local level = Level()
    e.lines = {}
    if not R then return end
    e.skin = R
    e.short = (ns.L("bichos de nivel %d-%d")):format(R.lo, R.hi)
    Tip(e).act = (ns.L("Despelleja bichos de nivel %d-%d")):format(R.lo, R.hi)
    e.lines[#e.lines + 1] = (ns.L("Despelleja bichos de nivel %d a %d: con %d puedes hasta nivel %d.")):format(R.lo, R.hi, R.s, R.lmax)
    if ZoneMode() == "seguro" and R.lmax > level + 1 then
        e.lines[#e.lines + 1] = ns.L("Tu Desuello va por delante de tu nivel: en modo maximizado te mandaría a bichos de más nivel.")
    end
    local zones = ns.SkinZones and ns.SkinZones(R, mode == "oro") or {}
    local opts = {}
    for _, zz in ipairs(zones) do
        if #opts >= ALT_MAX then break end
        if #opts == 0 or (GoodAlt(zz.val, zones[1].val) and (not zz.unsafe or zones[1].unsafe)) then
            opts[#opts + 1] = zz
        end
    end
    local pick = ChooseAlt(e, line, opts, function(zz) return zz.map end)
    if pick then
        e.zone = pick.map
        e.short = e.short .. " · " .. ns.MapName(pick.map)
        AltShort(e)
        local zinfo
        for _, z in ipairs(ns.ZONES) do if z.map == pick.map then zinfo = z end end
        e.lines[#e.lines + 1] = (ns.L("|cffffd100Zona:|r %s%s")):format(ns.ZoneTag(pick.map), zinfo and ZoneLevelText(zinfo) or "")
        local parts = {}
        for i = 1, math.min(3, #pick.mobs) do
            local m = ns.skinMobs[pick.mobs[i].e]
            local lv = m.min == m.max and tostring(m.min) or (m.min .. "-" .. m.max)
            parts[#parts + 1] = ("%s (%s)"):format(ns.SkinMobName(pick.mobs[i].e), lv)
        end
        if #parts > 0 then e.lines[#e.lines + 1] = ns.L("Bichos: ") .. table.concat(parts, ", ") end
        Tip(e).act = Tip(e).act .. "\n" .. (ns.L("en %s")):format(ns.MapName(pick.map))
            .. (zinfo and LevelRange(zinfo) and ("  |cff999999" .. LevelRange(zinfo) .. "|r") or "")
        local mobs = List(e, ns.L("Bichos"))
        for i = 1, math.min(3, #pick.mobs) do
            local mm = ns.skinMobs[pick.mobs[i].e]
            Item(mobs, ns.SkinMobName(pick.mobs[i].e), mm.min == mm.max and tostring(mm.min) or (mm.min .. "-" .. mm.max))
        end
        AltZones(e, function(i)
            local n = 0
            for _, mb in ipairs(e.alts[i].mobs or {}) do n = n + (mb.n or 0) end
            return n > 0 and (ns.L("~%d bichos")):format(n) or nil
        end)
        e.lines[#e.lines + 1] = ns.L("Están marcados con una huella en el mapa y el minimapa; la flecha te lleva al mejor sitio.")
        local m = ns.skinMobs[pick.best.e]
        if m and m.max > level + 2 then
            e.lines[#e.lines + 1] = (ns.L("|cffff7040Ojo:|r son bichos de nivel %d y tú eres %d. Ve con cuidado o acompañado.")):format(m.max, level)
            Warn(e, (ns.L("Bichos de nivel %d (eres %d)")):format(m.max, level))
        elseif zinfo then
            -- tus bichos son de tu nivel, pero los de alrededor pueden no serlo
            local danger = DangerLine(zinfo, level)
            if danger then e.lines[#e.lines + 1] = danger end
            if ShortDanger(zinfo, level) then Warn(e, ShortDanger(zinfo, level)) end
        end
        e.target = { map = pick.map, x = pick.best.x / 100, y = pick.best.y / 100,
            name = ns.MapName(pick.map) .. ": " .. ns.SkinMobName(pick.best.e) }
    elseif ns.skinState ~= "cargado" then
        e.lines[#e.lines + 1] = ns.L("Cargando los sitios de bichos...")
        Tip(e).act = ns.L("Cargando los sitios de bichos...")
    else
        e.lines[#e.lines + 1] = ns.L("No encuentro bichos de tu rango en tu bando: prueba el modo maximizado.")
        Tip(e).act = ns.L("No encuentro bichos de tu rango: prueba el modo maximizado.")
    end
    if mode == "oro" then
        e.lines[#e.lines + 1] = ns.L("Los bichos de más nivel dan cuero que vale más; donde hay muchos juntos sale más cuero por hora.")
    end
    e.action = "zone"
end

---------------------------------------------------------------------------
-- Pesca
---------------------------------------------------------------------------
local FISH_NOTE = { oasis = "en los oasis", bancos = "en los bancos de peces", noche = "de noche", ["día"] = "de día" }

local function FishZoneInfo(map)
    for _, z in ipairs(ns.FISH_ZONES) do if z.map == map then return z end end
end

-- ¿Te viene bien ir allí? (nivel de la zona, como en recolección; las capitales siempre)
local function FishLevelFit(map, level, mode)
    for _, z in ipairs(ns.ZONES) do
        if z.map == map then return LevelFit(z, level, mode) end
    end
    return true
end

-- De varias zonas, ordenadas: la tuya si vale, después las que te vienen bien por nivel, de la más
-- cercana a la más lejana. Las que no te vienen bien solo cuentan si no hay ninguna que sí.
local function PickFishZones(maps, level, mode)
    local here = ns.PlayerZone()
    local list, anyFit = {}, false
    for _, map in ipairs(maps) do
        local fz = FishZoneInfo(map)
        if not fz or ns.SideOK(fz.side) then
            local fit = FishLevelFit(map, level, mode)
            anyFit = anyFit or fit
            list[#list + 1] = { map = map, here = map == here, fit = fit,
                d = ns.Distance({ map = map, x = 50, y = 50 }) or 1e9 }
        end
    end
    table.sort(list, function(a, b)
        if a.here ~= b.here then return a.here end
        if a.fit ~= b.fit then return a.fit end
        if a.d ~= b.d then return a.d < b.d end
        return a.map < b.map
    end)
    local out = {}
    for _, c in ipairs(list) do
        if #out >= ALT_MAX then break end
        if #out == 0 or c.fit or not anyFit then out[#out + 1] = c.map end
    end
    return out
end
local function PickFishZone(maps, level, mode) return PickFishZones(maps, level, mode)[1] end

local function FishPlan(e, line, mode)
    local s, level = e.rank or 1, Level()
    e.lines = {}
    e.action = "zone"
    -- objetivo oro: lo que más vale de lo que ya pescas bien
    if mode == "oro" then
        local best
        for _, c in ipairs(ns.FISH_CATCH) do
            if s >= c.skill then
                local v = ns.SellValue(c.id) or 0
                local map = v > 0 and PickFishZone(c.maps, level, mode)
                if map and (not best or v > best.v) then best = { c = c, v = v, map = map } end
            end
        end
        if best then
            local name = ns.ItemName(best.c.id, best.c.en)
            local chosen = ChooseAlt(e, line, PickFishZones(best.c.maps, level, mode), function(m) return m end)
            if chosen then best.map = chosen end
            e.zone = best.map
            e.short = ns.MapName(best.map) .. " · " .. name
            AltShort(e)
            e.lines[#e.lines + 1] = (ns.L("|cffffd100Pesca:|r %s (%s cada uno)")):format(name, ns.Money(best.v, true))
            local where = best.c.note and FISH_NOTE[best.c.note]
            Tip(e).act = (ns.L("Pesca %s en %s")):format(name, ns.MapName(best.map))
                .. (where and ("  |cff999999" .. ns.L(where) .. "|r") or "")
            Fact(e, ns.L("Precio"), ns.Money(best.v, true), ns.L("c/u"))
            e.lines[#e.lines + 1] = (ns.L("|cffffd100Zona:|r %s%s")):format(ns.ZoneTag(best.map), where and (", " .. ns.L(where)) or "")
            local others = {}
            for _, c in ipairs(ns.FISH_CATCH) do
                if c ~= best.c and s >= c.skill and (ns.SellValue(c.id) or 0) > 0 and #others < 3 then
                    others[#others + 1] = ("%s %s"):format(ns.ItemName(c.id, c.en), ns.Money(ns.SellValue(c.id), true))
                end
            end
            if #others > 0 then e.lines[#e.lines + 1] = ns.L("También se vende bien: ") .. table.concat(others, ", ") end
            local alsoList
            for _, c in ipairs(ns.FISH_CATCH) do
                local v = ns.SellValue(c.id) or 0
                if c ~= best.c and s >= c.skill and v > 0 and (not alsoList or #alsoList.items < 3) then
                    alsoList = alsoList or List(e, ns.L("También se vende"))
                    Item(alsoList, ns.ItemName(c.id, c.en), ns.Money(v, true), ns.ItemIcon(c.id))
                end
            end
            AltZones(e)
            e.target = ZonePoint({ map = best.map })
            return
        end
        e.lines[#e.lines + 1] = ns.L("Aún no sé lo que vale el pescado en tu subasta: escanéala. Mientras, te digo dónde subir la Pesca.")
        Tip(e).hint = ns.L("Escanea la subasta para saber qué pescado vale más.")
    end
    -- subir: la zona de tu tramo de habilidad
    local maps = {}
    for _, z in ipairs(ns.FISH_ZONES) do
        if s >= z.from and s < z.to then maps[#maps + 1] = z.map end
    end
    if #maps == 0 then
        for _, z in ipairs(ns.FISH_ZONES) do if s >= z.from then maps[#maps + 1] = z.map end end
    end
    local map = ChooseAlt(e, line, PickFishZones(maps, level, "subir"), function(m) return m end)
    if not map then
        e.short = ns.L("pesca en cualquier agua")
        e.lines[#e.lines + 1] = ns.L("Pesca en cualquier agua: cada pez da un punto al principio.")
        Tip(e).act = ns.L("Pesca en cualquier agua")
        return
    end
    local z = FishZoneInfo(map)
    e.zone = map
    e.short = ns.MapName(map)
    AltShort(e)
    e.lines[#e.lines + 1] = (ns.L("|cffffd100Zona:|r %s (para Pesca %d-%d)")):format(ns.ZoneTag(map), z.from, z.to)
    Tip(e).act = (ns.L("Pesca en %s")):format(ns.MapName(map)) .. "  |cff999999" .. (ns.L("Pesca %d-%d")):format(z.from, z.to) .. "|r"
    Fact(e, ns.L("Cebo"), ns.ItemName(ns.FISH_LURE, "Shiny Bauble"), "+25")
    if s < 75 then Tip(e).hint = Tip(e).hint or ns.L("Al principio cualquier agua vale.") end
    local danger
    for _, zz in ipairs(ns.ZONES) do
        if zz.map == map then
            danger = DangerLine(zz, level)
            if ShortDanger(zz, level) then Warn(e, ShortDanger(zz, level)) end
        end
    end
    if danger then e.lines[#e.lines + 1] = danger end
    if s < 75 then
        e.lines[#e.lines + 1] = ns.L("Al principio cada pez da un punto: pesca en la primera agua que veas.")
    else
        e.lines[#e.lines + 1] = ns.L("Si se te escapan peces, la zona es de más nivel que tu Pesca: usa un cebo o baja de zona.")
    end
    e.lines[#e.lines + 1] = (ns.L("Cebo: %s (+25 durante 10 min, en los vendedores de pesca).")):format(ns.ItemName(ns.FISH_LURE, "Shiny Bauble"))
    e.lines[#e.lines + 1] = ns.L("|cff999999Lo que pescas se cocina: también sube Cocina.|r")
    AltZones(e)
    e.target = ZonePoint({ map = map })
end

---------------------------------------------------------------------------
-- Profesiones de fabricar
---------------------------------------------------------------------------
-- Coste, lo que falta y cuántas puedes hacer con unos materiales { {id, n} }
local function Mats(reagents)
    local cost, unknown, canMake, missing = 0, false, 999, {}
    for _, g in ipairs(reagents or {}) do
        local bc = ns.BuyCost(g.id)
        if bc then cost = cost + bc * g.n else unknown = true end
        local have = ns.Count(g.id, true)
        canMake = math.min(canMake, math.floor(have / math.max(1, g.n)))
        if have < g.n then missing[#missing + 1] = { id = g.id, n = g.n - have, cost = bc } end
    end
    if #(reagents or {}) == 0 then canMake = 0 end
    return cost, unknown, canMake, missing
end
ns.Mats = Mats

-- Recetas que aún no sabes pero podrías aprender ya (instructor, vendedor, misión o subasta)
local function LearnableCands(line, s, mode)
    local out = {}
    if not (ns.RecipesFor and ns.RecipeSource) then return out end
    for _, rec in ipairs(ns.RecipesFor(line, s)) do
        if not ns.KnowsRecipe(line, rec) then
            local color = ns.RecipeColor(rec, s)
            local pts = ns.COLOR_POINTS[color] or 0
            local value, priced = 0, false
            if rec.p then
                local ah = ns.Price(rec.p)
                priced = ah ~= nil
                value = (ns.SellValue(rec.p) or 0) * (rec.m or 1)
            end
            -- para subir solo interesa si da puntos; para oro, si el producto tiene precio de subasta
            if (mode == "subir" and pts > 0) or (mode == "oro" and priced and value > 0) then
                local src = ns.RecipeSource(rec)
                if src and src.ok then
                    local cost, unknown, canMake, missing = Mats(rec.r)
                    local name = ns.RecipeName(rec)
                    out[#out + 1] = { name = name, r = { c = color, r = rec.r, p = rec.p, m = rec.m }, rec = rec, pts = pts,
                        cost = cost, value = value, unknown = unknown, canMake = canMake, missing = missing,
                        profit = value - cost, learn = src }
                end
            end
        end
    end
    return out
end

local function CraftPlan(e, line, mode)
    local book = ns.char.recipes[line]
    e.lines = {}
    e.action = "open"
    local s = e.rank
    if not book or not next(book) then
        e.short = ns.L("clic aquí: leer recetas")
        e.lines[#e.lines + 1] = (ns.L("Haz clic en esta línea: se abre la ventana de %s y leo tus recetas (te aviso en el chat). Después te digo qué receta hacer, qué te falta y de dónde sale.")):format(e.name)
        Tip(e).act = ns.L("Haz clic para que lea tus recetas.")
        if line == 333 and ns.EnchantAdvice then ns.EnchantAdvice(e, nil, e.rank, mode) end
        return
    end
    local cands = {}
    for name, r in pairs(book) do
        local pts = ns.COLOR_POINTS[r.c] or 0
        local cost, unknown, canMake, missing = Mats(r.r)
        local value = 0
        if r.p then value = (ns.SellValue(r.p) or 0) * (r.m or 1) end
        cands[#cands + 1] = { name = name, r = r, pts = pts, cost = cost, value = value, unknown = unknown,
            canMake = canMake, missing = missing, profit = value - cost }
    end
    -- y las que podrías aprender ya (no solo las que sabes)
    local learnable = ns.Safe("recetas por aprender", LearnableCands, line, s, mode) or {}
    local trainable = ns.TrainableNow(line)
    local useful = {}
    local bestKnown
    if mode == "subir" then
        for _, c in ipairs(cands) do
            if c.pts > 0 and (not c.unknown or c.canMake > 0) then
                c.score = (math.max(0, c.cost - c.value * 0.5)) / c.pts
                if c.canMake > 0 then c.score = c.score * 0.9 end
                useful[#useful + 1] = c
                if not bestKnown or c.score < bestKnown.score then bestKnown = c end
            end
        end
        for _, c in ipairs(learnable) do
            if not c.unknown then
                -- lo que cuesta aprenderla se reparte entre las que harás hasta que se ponga gris;
                -- y un poco de castigo por el viaje
                local left = math.max(3, math.min(20, ((c.rec.g or (s + 20)) - s) * 0.6))
                c.score = ((math.max(0, c.cost - c.value * 0.5)) + (c.learn.cost or 0) / left) / c.pts * 1.1 + 100
                useful[#useful + 1] = c
            end
        end
        table.sort(useful, function(a, b)
            if a.score ~= b.score then return a.score < b.score end
            return a.pts > b.pts
        end)
    else
        for _, c in ipairs(cands) do
            if c.value > 0 and not c.unknown and c.profit > 0 then
                c.eff = c.profit
                useful[#useful + 1] = c
                if not bestKnown or c.profit > bestKnown.profit then bestKnown = c end
            end
        end
        for _, c in ipairs(learnable) do
            if not c.unknown and c.profit > 0 then
                -- lo que cuesta aprenderla, repartido entre unas 25 que harás
                c.eff = c.profit - (c.learn.cost or 0) / 25
                if c.eff > 0 then useful[#useful + 1] = c end
            end
        end
        table.sort(useful, function(a, b) return a.eff > b.eff end)
    end
    -- Oro: la mejor que tienes (la que puedes hacer ya) y la mejor que puedes tener (aprendiéndola),
    -- si deja más. Se recomienda la primera; la otra sale de información.
    local bestLearn
    if mode == "oro" then
        for _, c in ipairs(useful) do
            if c.learn and (not bestKnown or c.eff > bestKnown.profit) then bestLearn = c; break end
        end
        local ordered, used = {}, {}
        for _, c in ipairs({ bestKnown or false, bestLearn or false }) do
            if c then ordered[#ordered + 1] = c; used[c] = true end
        end
        for _, c in ipairs(useful) do if not used[c] then ordered[#ordered + 1] = c end end
        useful = ordered
    end
    e.alts = {}
    for i = 1, math.min(5, #useful) do e.alts[i] = useful[i] end
    local pick = e.alts[1]
    local seenAt = ns.char.recipesAt and ns.char.recipesAt[line]
    if not pick then
        if mode == "subir" then
            if #trainable > 0 then
                e.short = #trainable == 1 and ns.L("aprende 1 receta nueva") or (ns.L("aprende %d recetas nuevas")):format(#trainable)
                e.lines[#e.lines + 1] = ns.L("Tus recetas ya no dan puntos. El instructor te puede enseñar: ")
                    .. trainable[1].name .. (#trainable > 1 and (" (+" .. (#trainable - 1) .. ")") or "") .. "."
                Tip(e).act = ns.L("Tus recetas ya no dan puntos: aprende nuevas.")
                local tl = List(e, ns.L("En el instructor"))
                for i = 1, math.min(4, #trainable) do Item(tl, trainable[i].name) end
                if #trainable > 4 then Item(tl, "|cff999999+" .. (#trainable - 4) .. "|r") end
                e.target = ns.TrainerPoint(line)
                e.action = e.target and "trainer" or "open"
            else
                e.short = ns.L("nada da puntos ahora")
                e.lines[#e.lines + 1] = ns.L("Ninguna receta que conozcas da puntos. Visita al instructor o busca recetas nuevas.")
                Tip(e).act = ns.L("Ninguna receta da puntos: busca recetas nuevas.")
                e.target = ns.TrainerPoint(line)
            end
        else
            e.short = ns.L("nada rentable ahora")
            e.lines[#e.lines + 1] = ns.L("Con los precios de ahora, nada de lo que sabes ni de lo que puedes aprender deja beneficio. Vende los materiales en bruto.")
            Tip(e).act = ns.L("Nada deja beneficio ahora: vende los materiales.")
        end
        if line == 333 and ns.EnchantAdvice then ns.EnchantAdvice(e, nil, s, mode) end
        return
    end
    local r = pick.r
    if r.p then ns.NoteItem(pick.name, r.p) end -- lo que fabrica: se puede pasar el ratón por encima
    local code = ns.COLOR_CODE[r.c] or "ffffff"
    e.short = ("|cff%s%s|r"):format(code, pick.name)
    local made = ("|cff%s%s|r"):format(code, pick.name)
    if r.p then made = "|T" .. ns.ItemIcon(r.p) .. ":0|t " .. made end
    Tip(e).act = (pick.learn and ns.L("Aprende y haz %s") or ns.L("Haz %s")):format(made)
    Tip(e).big = true
    if pick.learn then
        e.short = e.short .. ns.L(" (aprender)")
    else
        e.select = { line = line, name = pick.name }
        if mode == "oro" and bestLearn and bestLearn ~= pick then e.short = e.short .. ns.L(" |cff80c0ff+ mejor por aprender|r") end
    end
    if mode == "subir" then
        e.lines[#e.lines + 1] = (ns.L("Haz |cff%s%s|r (%s%s).")):format(code, pick.name, ns.L(ns.COLOR_NAME[r.c] or "?"),
            (r.at and r.at < s) and (ns.L(", vista a ") .. r.at) or "")
        if pick.cost > 0 then
            e.lines[#e.lines + 1] = (ns.L("Coste: %s cada una; unos %s por punto.")):format(ns.Money(pick.cost),
                ns.Money(pick.score or pick.cost))
            -- lo que cuesta hacer una y, como no siempre da punto, lo que sale cada punto de habilidad
            local per = pick.score or pick.cost
            Fact(e, ns.L("Coste por unidad"), ns.Money(pick.cost, true))
            if per >= 1 and ns.Money(per, true) ~= ns.Money(pick.cost, true) then Fact(e, ns.L("Coste por punto"), "~" .. ns.Money(per, true)) end
        end
        if r.c == "medium" or r.c == "easy" then
            e.lines[#e.lines + 1] = ns.L("No da punto siempre: haz alguna más de las que te falten.")
            Tip(e).hint = ns.L("Amarilla o verde: no siempre da punto.")
        end
    else
        local function Deal(c)
            local cc = ns.COLOR_CODE[c.r.c] or "ffffff"
            return (ns.L("|cff%s%s|r: unos |cff40ff40%s|r cada una (vende a %s, cuesta %s)")):format(
                cc, c.name, ns.Money(c.profit), ns.Money(c.value), ns.Money(c.cost))
        end
        -- las dos siempre a la vista: la que tienes y la mejor que puedes tener
        if bestKnown then
            e.lines[#e.lines + 1] = ns.L("|cffffd100La mejor que tienes:|r ") .. Deal(bestKnown) .. "."
        else
            e.lines[#e.lines + 1] = ns.L("|cffffd100La mejor que tienes:|r ninguna de tus recetas deja beneficio con los precios de ahora.")
        end
        if bestLearn then
            e.lines[#e.lines + 1] = ns.L("|cff80c0ffLa mejor que puedes tener:|r ") .. Deal(bestLearn) .. ". "
                .. bestLearn.learn.text .. "."
        elseif bestKnown then
            e.lines[#e.lines + 1] = ns.L("|cff80c0ffLa mejor que puedes tener:|r la que ya tienes; ninguna receta que puedas aprender ahora deja más.")
        end
        e.lines[#e.lines + 1] = ns.L("Haz 2 o 3 y mira si se venden antes de hacer más.")
        if pick.profit and pick.profit > 0 then
            Fact(e, ns.L("Ganas por unidad"), "|cff40ff40+" .. ns.Money(pick.profit, true) .. "|r")
            Fact(e, ns.L("Se vende a"), ns.Money(pick.value, true))
            Fact(e, ns.L("Coste por unidad"), ns.Money(pick.cost, true))
        end
        if bestLearn and bestLearn ~= pick then
            local bc = ns.COLOR_CODE[bestLearn.r.c] or "ffffff"
            local bl = List(e, ns.L("Mejor si la aprendes"), nil, "80c0ff")
            Item(bl, ("|cff%s%s|r"):format(bc, bestLearn.name), "|cff40ff40+" .. ns.Money(bestLearn.profit, true) .. "|r",
                bestLearn.r.p and ns.ItemIcon(bestLearn.r.p) or nil, bestLearn.learn.text)
        end
    end
    if pick.learn and mode == "oro" then
        if pick ~= bestLearn then e.lines[#e.lines + 1] = "|cff80c0ff" .. ns.L("Aún no la sabes: ") .. pick.learn.text .. ".|r" end
        if pick.learn.pt then
            e.target = pick.learn.pt
            e.action = "learn"
            e.lines[#e.lines + 1] = ns.L("Clic: flecha a donde se aprende. Después ábrela para que la lea.")
        end
    elseif pick.learn then
        e.lines[#e.lines + 1] = "|cff80c0ff" .. ns.L("Aún no la sabes: ") .. pick.learn.text .. ".|r"
        if pick.learn.pt then
            e.target = pick.learn.pt
            e.action = "learn"
            e.lines[#e.lines + 1] = ns.L("Clic: flecha a donde se aprende. Después ábrela para que la lea.")
        end
        if bestKnown and bestKnown ~= pick then
            if mode == "oro" then
                e.lines[#e.lines + 1] = (ns.L("|cffaaaaaaDe las que ya sabes, la mejor: %s (unos %s cada una).|r")):format(bestKnown.name, ns.Money(bestKnown.profit))
            else
                e.lines[#e.lines + 1] = (ns.L("|cffaaaaaaDe las que ya sabes, la mejor: %s.|r")):format(bestKnown.name)
            end
        end
    end
    if pick.learn then Fact(e, ns.L("Se aprende"), pick.learn.text) end
    if pick.canMake > 0 and pick.canMake < 999 then
        e.lines[#e.lines + 1] = (ns.L("Con lo que llevas puedes hacer %d.")):format(pick.canMake)
        Fact(e, ns.L("Puedes hacer"), tostring(pick.canMake))
    end
    if #pick.missing > 0 then
        local parts, total = {}, 0
        for _, m in ipairs(pick.missing) do
            parts[#parts + 1] = ("%d %s"):format(m.n, ns.ItemName(m.id))
            total = total + (m.cost or 0) * m.n
        end
        e.lines[#e.lines + 1] = ns.L("|cffffa040Te falta:|r ") .. table.concat(parts, ", ")
            .. (total > 0 and (ns.L(" (unos ") .. ns.Money(total) .. ")") or "")
        local partner = ns.PROFS[line].partner
        if partner and ns.profs[partner] then
            for _, m in ipairs(pick.missing) do
                local info = ns.NodeInfo(m.id)
                if info and info.prof == partner then
                    e.lines[#e.lines + 1] = (ns.L("Puedes conseguir %s tú mismo con %s.")):format(ns.ItemName(m.id), ns.ProfName(partner))
                    break
                end
            end
        end
        if not pick.learn then e.target = ns.AuctionPoint() end
        -- de dónde sale lo que falta (tela, menas, cuero, polvos...)
        if ns.MissingAdvice and line ~= 333 then ns.MissingAdvice(e, pick.missing) end
        -- en la ficha: lo que falta, uno por línea, con lo que cuesta y de dónde sale
        local ml = List(e, ns.L("Te falta"), (total > 0 and #pick.missing > 1) and ("~" .. ns.Money(total, true)) or nil, "ffa040")
        for _, m in ipairs(pick.missing) do
            Item(ml, ("%d× %s"):format(m.n, ns.ItemName(m.id)), m.cost and ns.Money(m.cost * m.n, true) or nil,
                ns.ItemIcon(m.id), e.tipSrc and e.tipSrc[m.id])
        end
    end
    if line == 333 and ns.EnchantAdvice then ns.EnchantAdvice(e, r.r, s, mode) end
    if #trainable > 0 and not pick.learn then
        e.lines[#e.lines + 1] = #trainable == 1 and ns.L("El instructor te puede enseñar 1 receta nueva.")
            or (ns.L("El instructor te puede enseñar %d recetas nuevas.")):format(#trainable)
        Fact(e, ns.L("Instructor"), #trainable == 1 and ns.L("1 receta nueva") or (ns.L("%d recetas nuevas")):format(#trainable))
    end
    if seenAt and time() - seenAt > 3 * ns.DAY then
        e.lines[#e.lines + 1] = ns.L("|cffaaaaaaAbre la ventana de la profesión para refrescar los colores.|r")
        Tip(e).hint = Tip(e).hint or ns.L("Abre la profesión para refrescar los colores.")
    end
    -- materiales que usas: no se recomienda venderlos
    e.keep = {}
    for _, c in ipairs(e.alts) do
        for _, g in ipairs(c.r.r or {}) do e.keep[g.id] = true end
    end
end

---------------------------------------------------------------------------
-- Oro
---------------------------------------------------------------------------
local SELL_RANK = { sell = 1, ok = 2, some = 3 }
local function GoldPlan(e, keep)
    local money = GetMoney() or 0
    local goal = ns.char.goal
    e.name = ns.L("Oro")
    e.icon = "Interface\\Icons\\INV_Misc_Coin_01"
    e.title = goal and (ns.L("Oro %s / %s")):format(ns.Money(money, true), ns.Money(goal, true)) or (ns.L("Oro ") .. ns.Money(money))
    Tip(e).right = ns.Money(money, true)
    e.lines = {}
    e.action = "ventas"
    local sell, wait, total, anyOld = {}, {}, 0, false
    for id, n in pairs(ns.SellableBagItems()) do
        local v = ns.SellValue(id)
        if v and v > 0 and not keep[id] then
            local adv = ns.Advice(id)
            if adv.old then anyOld = true end
            if adv.code == "sell" or adv.code == "ok" or adv.code == "some" then
                sell[#sell + 1] = { id = id, v = v * n, rank = SELL_RANK[adv.code] }
                total = total + v * n
            elseif adv.code == "wait" then
                wait[#wait + 1] = { id = id, v = v * n }
            end
        end
    end
    -- primero lo que dice VENDE, luego «Puedes vender» y «Vende poco»; dentro de cada uno, lo que más deja
    table.sort(sell, function(a, b)
        if a.rank ~= b.rank then return a.rank < b.rank end
        return a.v > b.v
    end)
    table.sort(wait, function(a, b) return a.v > b.v end)
    if #sell > 0 then
        local parts = {}
        for i = 1, math.min(4, #sell) do parts[i] = ns.ItemName(sell[i].id) end
        e.short = (ns.L("vende ya: %s")):format(parts[1])
        e.lines[#e.lines + 1] = (ns.L("|cff40ff40Puedes vender ya|r (unos %s): %s.")):format(ns.Money(total), table.concat(parts, ", "))
        Tip(e).act = (ns.L("Puedes vender ya por ~%s")):format(ns.Money(total))
        local sl = List(e, ns.L("Vende ya"), "~" .. ns.Money(total, true), "40ff40")
        for i = 1, math.min(4, #sell) do Item(sl, ns.ItemName(sell[i].id), ns.Money(sell[i].v, true), ns.ItemIcon(sell[i].id)) end
        if #sell > 4 then Item(sl, ("|cff999999+%d|r"):format(#sell - 4)) end
    else
        e.short = ns.L("nada que vender ahora")
        Tip(e).act = ns.L("Nada que vender ahora.")
    end
    if #wait > 0 then
        local parts = {}
        for i = 1, math.min(4, #wait) do parts[i] = ns.ItemName(wait[i].id) end
        e.lines[#e.lines + 1] = ns.L("|cffff4040Espera para vender:|r ") .. table.concat(parts, ", ") .. "."
    end
    if goal then
        local left = goal - money
        e.lines[#e.lines + 1] = left > 0 and (ns.L("Te faltan %s para tu objetivo.")):format(ns.Money(left))
            or ns.L("|cff40ff40¡Objetivo conseguido!|r Pon otro con clic derecho.")
        Tip(e).right = ns.Money(money, true) .. "|cff999999 / " .. ns.Money(goal, true) .. "|r"
        Fact(e, ns.L("Objetivo"), left > 0 and (ns.L("faltan %s")):format(ns.Money(left)) or ("|cff40ff40" .. ns.L("¡conseguido!") .. "|r"))
    end
    local last, who = ns.LastScan()
    if last then
        e.lines[#e.lines + 1] = (ns.L("Último escaneo: %s%s.")):format(ns.Ago(last), who and (" (" .. (who == "yo" and ns.L("tuyo") or who) .. ")") or "")
        Fact(e, ns.L("Último escaneo"), ns.Ago(last))
    elseif ns.SEED and ns.SEED.faction == ns.Faction() then
        e.lines[#e.lines + 1] = (ns.L("Precios de referencia del %s (escaneo de Seladrin).")):format(date("%d/%m", ns.SEED.time))
    end
    if anyOld then
        e.lines[#e.lines + 1] = ns.L("|cff999999Algunos consejos usan precios de hace más de 3 días: confírmalos en la subasta.|r")
        Tip(e).hint = ns.L("Algunos precios tienen más de 3 días.")
    end
    if not last or time() - last > ns.DAY then
        e.lines[#e.lines + 1] = ns.L("|cffffa040Escanea la subasta hoy|r para que los consejos sean buenos.")
        Warn(e, ns.L("Escanea la subasta hoy"))
    end
    e.target = ns.AuctionPoint()
end

---------------------------------------------------------------------------
-- Todo junto
---------------------------------------------------------------------------
function ns.BuildPlan()
    local mode = Mode()
    local list, keep = {}, {}
    for line, p in pairs(ns.profs) do
        local meta = ns.PROFS[line]
        if meta then
            local e = { line = line, name = ns.ProfName(line), rank = p.rank, max = p.max, icon = meta.icon,
                kind = meta.kind, secondary = meta.secondary }
            e.title = ("%s %d/%d"):format(e.name, p.rank, p.max)
            if meta.kind == "gather" then ns.Safe("plan recolección", GatherPlan, e, line, mode)
            elseif meta.kind == "skin" then ns.Safe("plan desuello", SkinPlan, e, line, mode)
            elseif meta.kind == "craft" then ns.Safe("plan fabricar", CraftPlan, e, line, mode)
            elseif meta.kind == "fish" then ns.Safe("plan pesca", FishPlan, e, line, mode)
            else e.short, e.lines = "", {} end
            -- el instructor ya no va en el texto: lo dice el libro de la tarjeta (flecha verde cuando toca
            -- y, al pasar el ratón, quién, dónde, cuánto cuesta y qué pide). Solo al tope se avisa aquí.
            local hint, capped = ns.RankHint(line)
            if hint and capped then
                e.lines = e.lines or {}
                table.insert(e.lines, 1, "|cffff4040" .. hint .. ".|r")
                local t = Tip(e)
                table.insert(t.warn, 1, hint)
                t.act = ns.L("Entrena el siguiente rango.")
                e.short = ns.L("entrena el siguiente rango")
                local pt = ns.TrainerPoint(line)
                if not pt and ns.RankSourcePoint then
                    local nr = ns.NextRank(line)
                    pt = nr and ns.RankSourcePoint(line, nr.index)
                end
                if pt then
                    e.target = pt
                    e.action = "trainer"
                    e.short = (ns.L("entrena: %s")):format(ns.MapName(pt.map))
                end
                e.alert = true
            end
            for id in pairs(e.keep or {}) do keep[id] = true end
            list[#list + 1] = e
        end
    end
    table.sort(list, function(a, b)
        if (a.secondary or false) ~= (b.secondary or false) then return not a.secondary end
        return a.name < b.name
    end)
    -- lo que conviene desencantar no se aconseja vender (Disenchant.lua)
    if ns.DESet then
        local ok, set = pcall(ns.DESet)
        if ok then for id in pairs(set) do keep[id] = true end end
    end
    local gold = { kind = "gold" }
    ns.Safe("plan oro", GoldPlan, gold, keep)
    list[#list + 1] = gold
    ns.plan = list
    return list
end

