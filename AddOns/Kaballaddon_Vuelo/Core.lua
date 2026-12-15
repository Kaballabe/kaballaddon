-- Plan de Vuelo: datos guardados, lista de puntos de vuelo del juego, distancias y tiempos medidos.
--
-- Los puntos de vuelo (con su posición) los da el juego: C_TaxiMap.GetTaxiNodesForMap(zona).
-- Cuáles tiene el personaje solo se sabe al abrir el mapa de un maestro de vuelo (TaxiNodeGetType):
-- se apuntan en KbVueloChar.known por nombre. Los tiempos de vuelo se miden al volar y se comparten
-- con la hermandad (Kaballaddon.Comm, módulo "v", tipo "T"); lo que no está medido se calcula por
-- la distancia con la velocidad media de los vuelos medidos.
local ADDON, ns = ...
local K = Kaballaddon
local L = function(s) return ns.L(s) end

ns.VERSION = "1.1.1"
ns.ICON = "Interface\\Minimap\\Tracking\\FlightMaster"   -- el hipogrifo de los maestros de vuelo
ns.CONTINENTS = { 1414, 1415, 2665 }                      -- Kalimdor, Reinos del Este (y uno de Forever, si existe)
ns.COLOR = "ff80c8"                                       -- el rosa de Plan de Vuelo (cian es Misiones, lila Equipo, dorado Mazmorra)
ns.RGB = { 1, 0.5, 0.78 }
ns.DEFAULT_SPEED = 30                                     -- metros (yardas) por segundo en línea recta, hasta medir

function ns.Print(msg) K.Print(msg, "Plan de Vuelo") end

---------------------------------------------------------------------------
-- Datos guardados
---------------------------------------------------------------------------
function ns.InitDB()
    KbVueloDB = KbVueloDB or {}
    local db = KbVueloDB
    db.opts = db.opts or {}
    if db.opts.unknown == nil or db.optsV == nil then db.opts.unknown = false end   -- de serie, sin puntos en el mapa
    -- de serie, sin botón en el minimapa (se enciende en su página de /kb); optsV 2 lo apaga una vez a quien ya lo probó
    if db.opts.minimap == nil or (db.optsV or 0) < 2 then db.opts.minimap = false end
    db.optsV = 2
    db.minimap = db.minimap or { angle = 250 }
    if db.opts.times == nil then db.opts.times = true end
    if db.opts.counter == nil then db.opts.counter = true end
    db.times = db.times or {}      -- ["origen>destino"] = { s = segundos, n = veces, at = fecha, net = quien }
    db.speed = db.speed or {}      -- { yd = metros, s = segundos } sumados de los vuelos medidos (velocidad en línea recta)
    db.scale = db.scale or {}      -- [ancho del mapa de vuelo] = { u = unidades, s = segundos } por si no hay distancias
    KbVueloChar = KbVueloChar or {}
    KbVueloChar.known = KbVueloChar.known or {}
    ns.db, ns.char = db, KbVueloChar
end

---------------------------------------------------------------------------
-- Utilidades
---------------------------------------------------------------------------
function ns.Key(name)
    if type(name) ~= "string" then return nil end
    return (name:gsub("^%s+", ""):gsub("%s+$", "")):lower()
end

-- "Ventormenta, Elwynn" -> "Ventormenta"
function ns.Place(name)
    if type(name) ~= "string" then return "?" end
    return name:match("^%s*(.-)%s*,") or name
end

function ns.Clock(sec)
    sec = math.max(0, math.floor((sec or 0) + 0.5))
    return ("%d:%02d"):format(math.floor(sec / 60), sec % 60)
end

local function Faction()
    if not UnitFactionGroup then return nil end
    local ok, f = pcall(UnitFactionGroup, "player")
    if ok and not K.IsSecret(f) then return f end
end

local function OurSide(nodeFaction)
    local f = Faction()
    if nodeFaction == 1 then return f == "Horde" end
    if nodeFaction == 2 then return f == "Alliance" end
    return true
end

-- Nodos que el juego tiene pero no sirven (rutas de misiones, transportes, torres de la Plaga...)
local function Retired(name)
    local l = ns.Key(name) or ""
    if l:sub(1, 2) == "zz" or l:sub(1, 10) == "quest path" or l:sub(1, 9) == "transport" or l:sub(1, 7) == "generic" then return true end
    if l:find("tower", 1, true) and (l:find("plaguewood", 1, true) or l:find("northpass", 1, true) or l:find("eastwall", 1, true) or l:find("crown guard", 1, true)) then return true end
    return l == "naxxramas" or l == "programmer isle" or l:sub(1, 10) == "nighthaven"
end

local function XY(pos)
    if type(pos) ~= "table" then return nil end
    local x, y = pos.x, pos.y
    if (x == nil or y == nil) and pos.GetXY then x, y = pos:GetXY() end
    return tonumber(x), tonumber(y)
end

-- Posición en el mapa -> posición en el mundo (metros), si el juego lo sabe hacer
function ns.World(mapID, x, y)
    if not (mapID and x and y and C_Map and C_Map.GetWorldPosFromMapPos and CreateVector2D) then return nil end
    local ok, cont, pos = pcall(C_Map.GetWorldPosFromMapPos, mapID, CreateVector2D(x, y))
    if not ok or not pos then return nil end
    local wx, wy = XY(pos)
    if wx and wy then return wx, wy, cont end
end

function ns.Yards(a, b)
    if not (a and b and a.wx and b.wx) or a.cont ~= b.cont then return nil end
    local dx, dy = a.wx - b.wx, a.wy - b.wy
    return math.sqrt(dx * dx + dy * dy)
end

function ns.PlayerWorld()
    if not (C_Map and C_Map.GetBestMapForUnit and C_Map.GetPlayerMapPosition) then return nil end
    local ok, map = pcall(C_Map.GetBestMapForUnit, "player")
    if not ok or not map then return nil end
    local ok2, pos = pcall(C_Map.GetPlayerMapPosition, map, "player")
    if not ok2 or not pos then return nil end
    local x, y = XY(pos)
    local wx, wy, cont = ns.World(map, x, y)
    if wx then return { wx = wx, wy = wy, cont = cont } end
end

---------------------------------------------------------------------------
-- Puntos de vuelo del juego
---------------------------------------------------------------------------
-- Nodos de un mapa tal y como los da el juego, ya filtrados (tu facción, sin nodos de pega)
function ns.MapNodes(mapID)
    local out = {}
    if not (mapID and C_TaxiMap and C_TaxiMap.GetTaxiNodesForMap) then return out end
    local ok, nodes = pcall(C_TaxiMap.GetTaxiNodesForMap, mapID)
    if not ok or type(nodes) ~= "table" then return out end
    for _, n in ipairs(nodes) do
        if type(n) == "table" and type(n.name) == "string" and not K.IsSecret(n.name) and OurSide(n.faction) and not Retired(n.name) then
            local x, y = XY(n.position)
            if x and y then out[#out + 1] = { id = n.nodeID, name = n.name, key = ns.Key(n.name), x = x, y = y } end
        end
    end
    return out
end

local function Zones(continent)
    if not (C_Map and C_Map.GetMapChildrenInfo) then return {} end
    local ok, zones = pcall(C_Map.GetMapChildrenInfo, continent, 3, true)
    return (ok and type(zones) == "table") and zones or {}
end
ns.Zones = Zones

-- Todos los puntos de vuelo de tu facción, por nombre: { name, key, map, x, y, wx, wy, cont }
local all
function ns.AllNodes()
    if all then return all end
    local list, byKey = {}, {}
    for _, c in ipairs(ns.CONTINENTS) do
        local maps = {}
        for _, z in ipairs(Zones(c)) do if z.mapID then maps[#maps + 1] = z.mapID end end
        if #maps == 0 then maps[1] = c end
        for _, map in ipairs(maps) do
            for _, n in ipairs(ns.MapNodes(map)) do
                if not byKey[n.key] then
                    n.map = map
                    n.wx, n.wy, n.cont = ns.World(map, n.x, n.y)
                    byKey[n.key] = n
                    list[#list + 1] = n
                end
            end
        end
    end
    all = { list = list, byKey = byKey }
    return all
end

function ns.Node(name)
    local k = ns.Key(name)
    return k and ns.AllNodes().byKey[k] or nil
end

function ns.Scanned() return next(ns.char.known) ~= nil end
function ns.Known(name) return ns.char.known[ns.Key(name) or ""] == true end

function ns.CountKnown()
    local known, missing = 0, 0
    for _ in pairs(ns.char.known) do known = known + 1 end
    if ns.Scanned() then
        for _, n in ipairs(ns.AllNodes().list) do if not ns.Known(n.name) then missing = missing + 1 end end
    end
    return known, missing
end

-- Al abrir el mapa del maestro de vuelo: apuntar cuáles tiene este personaje
function ns.ScanTaxi()
    if not (NumTaxiNodes and TaxiNodeName and TaxiNodeGetType) then return end
    local ok, n = pcall(NumTaxiNodes)
    n = ok and tonumber(n) or 0
    local changed = false
    for i = 1, n do
        local okN, name = pcall(TaxiNodeName, i)
        local okT, kind = pcall(TaxiNodeGetType, i)
        if okN and okT and type(name) == "string" and not K.IsSecret(name) and type(kind) == "string" then
            local key = ns.Key(name)
            if kind == "CURRENT" or kind == "REACHABLE" then
                if not ns.char.known[key] then ns.char.known[key] = true; changed = true end
            elseif kind == "NONE" then
                if ns.char.known[key] then ns.char.known[key] = nil; changed = true end
            end
        end
    end
    if changed and ns.RefreshMap then ns.RefreshMap() end
end

-- «Nueva ruta de vuelo descubierta»: el punto más cercano a ti
function ns.Discovered()
    local me = ns.PlayerWorld()
    if not me then return end
    local best, bestD
    for _, n in ipairs(ns.AllNodes().list) do
        local d = ns.Yards(me, n)
        if d and d < 150 and (not bestD or d < bestD) then best, bestD = n, d end
    end
    if best and not ns.Known(best.name) then
        ns.char.known[best.key] = true
        ns.Print((L("punto de vuelo descubierto: %s.")):format(ns.Place(best.name)))
        if ns.RefreshMap then ns.RefreshMap() end
    end
end

---------------------------------------------------------------------------
-- Tiempos de vuelo
---------------------------------------------------------------------------
local function PairKey(a, b) return (ns.Key(a) or "?") .. ">" .. (ns.Key(b) or "?") end

-- segundos medidos (o nil) y de dónde vienen
function ns.Measured(from, to)
    local t = ns.db.times[PairKey(from, to)]
    if t and t.s then return t.s, t end
end

-- Velocidad en línea recta (metros por segundo), aprendida de los vuelos medidos
function ns.Speed()
    local sp = ns.db.speed
    if sp.s and sp.s > 60 and sp.yd and sp.yd > 0 then return sp.yd / sp.s end
    return ns.DEFAULT_SPEED
end

-- Metros en línea recta de una ruta (lista de nombres); nil si falta alguna posición
function ns.RouteYards(route)
    local total = 0
    for i = 2, #route do
        local d = ns.Yards(ns.Node(route[i - 1]), ns.Node(route[i]))
        if not d then return nil end
        total = total + d
    end
    return total
end

-- Guardar un vuelo medido (mío o de un compañero)
function ns.SaveTime(from, to, sec, who)
    sec = tonumber(sec)
    if not (from and to and sec) or sec < 5 or sec > 1800 then return end
    local key = PairKey(from, to)
    local t = ns.db.times[key]
    if who then
        -- de la red: solo si no lo he medido yo
        if t and not t.net then return end
        ns.db.times[key] = { s = sec, n = 1, at = time(), net = who }
        return
    end
    if not t or t.net then t = { s = sec, n = 0 } end
    t.n = math.min((t.n or 0) + 1, 20)
    t.s = t.s + (sec - t.s) / t.n      -- media de las últimas veces
    t.at = time()
    ns.db.times[key] = t
end

function ns.Learn(route, sec, taxiUnits, scaleKey)
    local yd = ns.RouteYards(route)
    if yd and yd > 0 then
        local sp = ns.db.speed
        sp.yd, sp.s = (sp.yd or 0) + yd, (sp.s or 0) + sec
        if sp.s > 7200 then sp.yd, sp.s = sp.yd / 2, sp.s / 2 end   -- que pesen más los vuelos recientes
    end
    if taxiUnits and taxiUnits > 0 and scaleKey then
        local sc = ns.db.scale[scaleKey] or {}
        sc.u, sc.s = (sc.u or 0) + taxiUnits, (sc.s or 0) + sec
        if sc.s > 7200 then sc.u, sc.s = sc.u / 2, sc.s / 2 end
        ns.db.scale[scaleKey] = sc
    end
end

---------------------------------------------------------------------------
-- Frequent Flier (talento de Legado de Forever): el grifo vuela un 20% más rápido.
-- Los tiempos se guardan y se comparten siempre "sin talento"; a quien lo tiene se le enseñan ×1/1,2.
-- Se busca solo entre tus hechizos y auras; si no se encuentra, se marca a mano en la página de /kb.
---------------------------------------------------------------------------
ns.FLIER_BONUS = 1.2
local FLIER_NAMES = { "frequent flier", "frequent flyer", "viajero frecuente", "pasajero frecuente", "volador frecuente" }

local function IsFlierName(name)
    if type(name) ~= "string" or K.IsSecret(name) then return false end
    local l = name:lower()
    for _, n in ipairs(FLIER_NAMES) do
        if l:find(n, 1, true) then return true end
    end
    return false
end

local flierFound = false
function ns.DetectFlier()
    local found = false
    if GetNumSpellTabs and GetSpellTabInfo and GetSpellBookItemName then
        local okT, tabs = pcall(GetNumSpellTabs)
        for tab = 1, (okT and tabs or 0) do
            local ok, _, _, offset, num = pcall(GetSpellTabInfo, tab)
            if ok and offset and num then
                for i = offset + 1, offset + num do
                    local okN, name = pcall(GetSpellBookItemName, i, BOOKTYPE_SPELL or "spell")
                    if okN and IsFlierName(name) then found = true; break end
                end
            end
            if found then break end
        end
    end
    if not found and UnitBuff then
        for i = 1, 40 do
            local ok, name = pcall(UnitBuff, "player", i)
            if not ok or not name then break end
            if IsFlierName(name) then found = true; break end
        end
    end
    flierFound = found
    return found
end

-- ¿Tienes Frequent Flier? Detectado o marcado a mano. Devuelve sí/no y si lo detectó solo.
function ns.HasFlier()
    if flierFound then return true, true end
    return (ns.char and ns.char.flier) and true or false, false
end

-- Cuánto más rápido vuelas tú (1 = normal)
function ns.SpeedFactor()
    return ns.HasFlier() and ns.FLIER_BONUS or 1
end

-- Tiempo de una ruta para ti: medido si se puede; si no, calculado. Devuelve segundos, medido(bool), datos
function ns.RouteTime(route, taxiUnits, scaleKey)
    local f = ns.SpeedFactor()
    local s, measured, t = ns.BaseRouteTime(route, taxiUnits, scaleKey)
    if s then return s / f, measured, t end
end

-- Lo mismo sin talento (como se guarda y se comparte)
function ns.BaseRouteTime(route, taxiUnits, scaleKey)
    local from, to = route[1], route[#route]
    local s, t = ns.Measured(from, to)
    if s then return s, true, t end
    local yd = ns.RouteYards(route)
    if yd then return yd / ns.Speed() + 10, false end      -- +10 s: despegar y aterrizar
    if taxiUnits then
        local sc = ns.db.scale[scaleKey or ""]
        local perUnit = (sc and sc.u and sc.u > 0.05) and sc.s / sc.u or 900
        return taxiUnits * perUnit, false
    end
end

function ns.CountTimes()
    local mine, net = 0, 0
    for _, t in pairs(ns.db.times) do if t.net then net = net + 1 else mine = mine + 1 end end
    return mine + net, mine, net
end

---------------------------------------------------------------------------
-- Red: compartir los vuelos medidos con la hermandad
---------------------------------------------------------------------------
function ns.Share(from, to, sec)
    if K.Comm and K.Comm.Send then K.Comm.Send("v", "T", { from, to, math.floor(sec + 0.5) }) end
end

function ns.InitNet()
    if not (K.Comm and K.Comm.Register) then return end
    K.Comm.Register("v", "T", function(sender, from, to, sec)
        if K.IsMe(sender) then return end
        ns.SaveTime(from, to, sec, K.Short(sender))
    end)
end
