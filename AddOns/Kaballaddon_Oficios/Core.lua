-- Kaballaddon · Plan de Oficios (módulo): lo básico. Base de datos, avisos, errores, dinero, mapa y flecha.
local ADDON, ns = ...

-- Si el Plan de Oficios antiguo (3.x, carpeta PlanDeOficios completa) sigue activo, este módulo no arranca
-- en esta sesión: se queda con sus datos, desactiva el antiguo y pide recargar (ver ns.InitDB).
do
    local loaded = (C_AddOns and C_AddOns.IsAddOnLoaded) or IsAddOnLoaded
    local ok, isLoaded = false, false
    if loaded then ok, isLoaded = pcall(loaded, "PlanDeOficios") end
    ns.oldRunning = ok and isLoaded and not rawget(_G, "PlanDeOficios_Migracion") and rawget(_G, "SLASH_PLANDEOFICIOS1") ~= nil
end

ns.VERSION = "4.15.0"
ns.G = 10000 -- cobre por moneda de oro
ns.DAY = 86400

---------------------------------------------------------------------------
-- Avisos y errores: un fallo en una parte nunca para el resto, y queda apuntado
---------------------------------------------------------------------------
function ns.Print(msg)
    DEFAULT_CHAT_FRAME:AddMessage("|cffd4a017Kaballaddon · Oficios:|r " .. tostring(msg))
end

function ns.Log(where, err)
    if not KbOficiosDB then return end
    local list = KbOficiosDB.errors
    local text = tostring(err)
    for _, e in ipairs(list) do
        if e.where == where and e.err == text then e.n = (e.n or 1) + 1; e.t = time(); return end
    end
    list[#list + 1] = { where = where, err = text, t = time(), n = 1, v = ns.VERSION }
    while #list > 30 do table.remove(list, 1) end
end

-- Llama a fn protegida. Devuelve lo que devuelva fn, o nil si falla.
function ns.Safe(where, fn, ...)
    local res = { pcall(fn, ...) }
    if not res[1] then
        ns.Log(where, res[2])
        return nil
    end
    return unpack(res, 2)
end

-- Si el juego bloquea algo del addon, se apunta qué función fue (sale en /oficios informe)
local function Blocked(kind)
    return function(addon, func)
        if addon == ADDON and KbOficiosDB then
            ns.Log(kind, tostring(func))
            ns.Print((ns.L("el juego ha bloqueado %s. Queda apuntado en /oficios informe.")):format(tostring(func)))
        end
    end
end

function ns.After(delay, fn)
    if C_Timer and C_Timer.After then
        C_Timer.After(delay, function() ns.Safe("timer", fn) end)
    end
end

-- Un valor "secreto" de Forever no se puede comparar ni guardar
function ns.IsSecret(v)
    return issecretvalue ~= nil and issecretvalue(v) or false
end

---------------------------------------------------------------------------
-- Eventos: varios módulos pueden escuchar el mismo
---------------------------------------------------------------------------
local handlers = {}
local frame = CreateFrame("Frame")
ns.eventFrame = frame
function ns.On(event, fn)
    if not handlers[event] then
        handlers[event] = {}
        pcall(frame.RegisterEvent, frame, event)
    end
    table.insert(handlers[event], fn)
end
frame:SetScript("OnEvent", function(_, event, ...)
    if ns.oldRunning then
        if event == "PLAYER_LOGIN" then ns.Safe("antiguo", ns.TakeOverOld) end
        return
    end
    for _, fn in ipairs(handlers[event] or {}) do
        ns.Safe(event, fn, ...)
    end
end)

ns.On("ADDON_ACTION_FORBIDDEN", Blocked("acción prohibida"))
ns.On("ADDON_ACTION_BLOCKED", Blocked("acción bloqueada"))

-- Refresco agrupado: muchas peticiones seguidas = un solo repintado
local refreshAt
function ns.RequestRefresh(delay)
    local when = GetTime() + (delay or 0.3)
    if refreshAt and refreshAt <= when then return end
    refreshAt = when
    ns.After(delay or 0.3, function()
        refreshAt = nil
        if ns.Refresh then ns.Safe("refresco", ns.Refresh) end
    end)
end

---------------------------------------------------------------------------
-- Base de datos
---------------------------------------------------------------------------
-- KbOficiosDB (cuenta): precios por bando, nodos, errores, compañeros
-- KbOficiosChar (personaje): modo, objetivo de oro, recetas, posiciones de ventanas
local SCHEMA = 3

-- Datos de Plan de Oficios 3.x: la carpeta PlanDeOficios ahora solo trae "Migracion.lua", que carga
-- sus datos guardados (PlanDeOficiosDB y PlanDeOficiosChar) para que este módulo se los quede.
-- Se pasan tal cual (misma estructura) y la copia antigua se vacía.
function ns.Migrate()
    local oldDB, oldChar = rawget(_G, "PlanDeOficiosDB"), rawget(_G, "PlanDeOficiosChar")
    local moved = false
    if type(oldDB) == "table" then
        if type(KbOficiosDB) ~= "table" and oldDB.schema == SCHEMA then
            KbOficiosDB = oldDB
            KbOficiosDB.migratedFrom = "PlanDeOficios"
            KbOficiosDB.migratedAt = time()
            moved = true
        end
        if not ns.oldRunning then PlanDeOficiosDB = nil end
    end
    if type(oldChar) == "table" then
        if type(KbOficiosChar) ~= "table" and oldChar.schema == SCHEMA then
            KbOficiosChar = oldChar
            moved = true
        end
        if not ns.oldRunning then PlanDeOficiosChar = nil end
    end
    return moved
end

-- El Plan de Oficios antiguo sigue activo: me quedo con sus datos (la misma tabla, así al salir se
-- guarda en los dos sitios), lo desactivo para la próxima vez y pido recargar.
function ns.TakeOverOld()
    ns.Migrate()
    local disable = (C_AddOns and C_AddOns.DisableAddOn) or DisableAddOn
    if disable then pcall(disable, "PlanDeOficios") end
    local text = ns.L("Ya tienes Plan de Oficios dentro de Kaballaddon. He desactivado el Plan de Oficios antiguo y tus datos pasan al módulo nuevo.")
    ns.Print(text)
    local K = rawget(_G, "Kaballaddon")
    if K and K.AskReload then K.AskReload(text) end
end

function ns.InitDB()
    ns.Safe("migración", ns.Migrate)
    -- datos de una versión muy anterior (Plan de Oficios 2.0 usaba otros nombres): se empieza limpio
    if type(KbOficiosDB) ~= "table" or KbOficiosDB.schema ~= SCHEMA then KbOficiosDB = { schema = SCHEMA } end
    if type(KbOficiosChar) ~= "table" or KbOficiosChar.schema ~= SCHEMA then KbOficiosChar = { schema = SCHEMA } end
    local db = KbOficiosDB
    db.errors = db.errors or {}
    db.market = db.market or {}
    db.nodes = db.nodes or {}
    db.places = db.places or {}     -- subastas e instructores que se han visto
    db.origins = db.origins or {}   -- [recolector] = hora de su nodo más nuevo que tienes
    db.peers = db.peers or {}
    db.guildCrafts = db.guildCrafts or {} -- [quien] = { t, profs = { [línea] = { rank, stamp, items } } }
    db.netStats = db.netStats or {}
    db.routes = db.routes or {}     -- rutas dibujadas: mine[id] y guild[hermandad][id] (Rutas.lua)
    db.routes.mine = db.routes.mine or {}
    db.routes.guild = db.routes.guild or {}
    db.nodeSkill = db.nodeSkill or {} -- habilidad aprendida de nodos nuevos de Forever
    if db.share == nil then db.share = true end
    if db.tipFaction == nil then db.tipFaction = true end   -- precio al pasar el ratón y en las recetas: subasta de tu bando
    if db.tipNeutral == nil then db.tipNeutral = false end  -- y subasta neutral
    if db.layerHost == nil then db.layerHost = true end

    KbOficiosChar = KbOficiosChar or {}
    local c = KbOficiosChar
    c.mode = c.mode or "subir"      -- subir | oro
    c.recipes = c.recipes or {}     -- [skillLine] = { [recipeName] = {...} }
    c.trainer = c.trainer or {}     -- [skillLine] = { {name, skill, cost} }
    c.pos = c.pos or {}
    if c.tracker == nil then c.tracker = true end
    if c.showNodes == nil then c.showNodes = true end
    if c.routeMap == nil then c.routeMap = true end
    if c.routeMini == nil then c.routeMini = true end
    c.layerSwaps = c.layerSwaps or {}
    c.routePick = c.routePick or {} -- [mapa] = id de la ruta cargada (nada = la automática)
    c.alt = c.alt or {}             -- recomendación alternativa elegida con la rueda, por profesión
    ns.db, ns.char = db, c
    -- con Kaballaddon, su idioma; sin él, el que se eligiera con /oficios idioma
    if not ns.FollowHubLanguage() and db.lang then ns.SetLanguage(db.lang) end
end

---------------------------------------------------------------------------
-- Dinero y textos
---------------------------------------------------------------------------
function ns.Money(copper, short)
    copper = math.max(0, math.floor((copper or 0) + 0.5))
    local g = math.floor(copper / ns.G)
    local s = math.floor((copper % ns.G) / 100)
    local c = copper % 100
    if g >= 100 or (short and g > 0) then return ("%dg"):format(g) end
    if g > 0 then return ("%dg %ds"):format(g, s) end
    if s > 0 then return short and ("%ds"):format(s) or ("%ds %dc"):format(s, c) end
    return ("%dc"):format(c)
end

function ns.Ago(t)
    if not t then return ns.L("nunca") end
    local d = math.max(0, time() - t)
    if d < 90 then return ns.L("ahora mismo") end
    if d < 3600 then return (ns.L("hace %d min")):format(math.floor(d / 60)) end
    if d < 2 * ns.DAY then return (ns.L("hace %d h")):format(math.floor(d / 3600)) end
    return (ns.L("hace %d días")):format(math.floor(d / ns.DAY))
end

function ns.Color(code, text)
    return "|cff" .. code .. text .. "|r"
end

-- Base 36 para los mensajes entre jugadores (más corto)
local DIGITS = "0123456789abcdefghijklmnopqrstuvwxyz"
function ns.B36(n)
    n = math.floor(n)
    if n == 0 then return "0" end
    local neg = n < 0
    if neg then n = -n end
    local s = ""
    while n > 0 do
        local r = n % 36
        s = DIGITS:sub(r + 1, r + 1) .. s
        n = math.floor(n / 36)
    end
    return neg and ("-" .. s) or s
end
function ns.N36(s) return tonumber(s, 36) end

---------------------------------------------------------------------------
-- Objetos
---------------------------------------------------------------------------
local nameCache = {}
-- Nombres de objeto que han salido en algún texto: [nombre] = id (para enlazarlos en las tarjetas)
ns.itemByName = {}
function ns.NoteItem(name, id)
    if type(name) == "string" and #name >= 4 and id and not ns.itemByName[name] then
        ns.itemByName[name] = id
        ns.linkDirty = true
    end
end

function ns.ItemName(id, fallback)
    if nameCache[id] then return nameCache[id] end
    local name
    if C_Item and C_Item.GetItemNameByID then
        local ok, n = pcall(C_Item.GetItemNameByID, id)
        if ok and type(n) == "string" then name = n end
    end
    if not name and GetItemInfo then
        local ok, n = pcall(GetItemInfo, id)
        if ok and type(n) == "string" then name = n end
    end
    if name then nameCache[id] = name; ns.NoteItem(name, id); return name end
    if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, id) end
    local node = ns.NODES[id]
    return fallback or (node and ns.Loc(node)) or (ns.L("objeto %d")):format(id)
end

function ns.ItemIcon(id)
    if C_Item and C_Item.GetItemIconByID then
        local ok, icon = pcall(C_Item.GetItemIconByID, id)
        if ok and icon then return icon end
    end
    return (GetItemIcon and GetItemIcon(id)) or "Interface\\Icons\\INV_Misc_QuestionMark"
end

-- Precio de venta al vendedor
function ns.VendorSell(id)
    if not GetItemInfo then return nil end
    local ok, _, _, _, _, _, _, _, _, _, _, sell = pcall(GetItemInfo, id)
    if ok and type(sell) == "number" then return sell end
    return nil
end

function ns.Count(id, includeBank)
    local fn = (C_Item and C_Item.GetItemCount) or GetItemCount
    if not fn then return 0 end
    local ok, n = pcall(fn, id, includeBank and true or false)
    return ok and n or 0
end

-- Las bolsas que llevas encima: la mochila (0), las bolsas 1 a 4 y, si el juego la tiene, la de componentes
function ns.BagList()
    local list = { 0, 1, 2, 3, 4 }
    local reagent = Enum and Enum.BagIndex and Enum.BagIndex.ReagentBag
    if not reagent and (tonumber(rawget(_G, "NUM_REAGENTBAG_SLOTS")) or 0) > 0 then
        reagent = (tonumber(rawget(_G, "NUM_BAG_SLOTS")) or 4) + 1
    end
    if type(reagent) == "number" and reagent > 4 then list[#list + 1] = reagent end
    return list
end

function ns.ItemIDFromLink(link)
    if type(link) ~= "string" then return nil end
    return tonumber(link:match("item:(%d+)"))
end

---------------------------------------------------------------------------
-- Mapa: posición, distancia, flecha
---------------------------------------------------------------------------
function ns.PlayerMap()
    if not (C_Map and C_Map.GetBestMapForUnit) then return nil end
    local ok, map = pcall(C_Map.GetBestMapForUnit, "player")
    if ok and type(map) == "number" and not ns.IsSecret(map) then return map end
    return nil
end

-- Zona del jugador (sube de subzona/ciudad pequeña a zona si hace falta)
function ns.PlayerZone()
    -- tipos de mapa: 3 zona, 4 mazmorra, 5 micro (cueva, edificio), 6 huérfano
    local map = ns.PlayerMap()
    local guard = 0
    while map and guard < 5 and C_Map and C_Map.GetMapInfo do
        guard = guard + 1
        local ok, info = pcall(C_Map.GetMapInfo, map)
        if not ok or not info or (info.mapType or 3) < 5 or not info.parentMapID or info.parentMapID == 0 then
            return map
        end
        map = info.parentMapID
    end
    return map
end

function ns.PlayerXY(map)
    map = map or ns.PlayerMap()
    if not (map and C_Map and C_Map.GetPlayerMapPosition) then return nil end
    local ok, pos = pcall(C_Map.GetPlayerMapPosition, map, "player")
    if not ok or not pos then return nil end
    local x, y = pos:GetXY()
    if not x or ns.IsSecret(x) or (x == 0 and y == 0) then return nil end
    return x, y, map
end

function ns.MapName(map)
    if not (map and C_Map and C_Map.GetMapInfo) then return "?" end
    local ok, info = pcall(C_Map.GetMapInfo, map)
    return ok and info and info.name or (ns.L("mapa %d")):format(map)
end

-- Posición en el mundo (yardas) de un punto del mapa (x, y de 0 a 1). Con caché.
local worldCache = {}
function ns.MapToWorld(map, x, y)
    if not (C_Map and C_Map.GetWorldPosFromMapPos and CreateVector2D) then return nil end
    local key = map
    local c = worldCache[key]
    if c == nil then
        local ok1, cont, tl = pcall(C_Map.GetWorldPosFromMapPos, map, CreateVector2D(0, 0))
        local ok2, _, br = pcall(C_Map.GetWorldPosFromMapPos, map, CreateVector2D(1, 1))
        if ok1 and ok2 and tl and br then
            local top, left = tl:GetXY()
            local bottom, right = br:GetXY()
            c = { cont = cont, top = top, left = left, h = top - bottom, w = left - right }
        else
            c = false
        end
        worldCache[key] = c
    end
    if not c then return nil end
    -- (norte, oeste), igual que UnitPosition
    return c.top - c.h * y, c.left - c.w * x, c.cont
end

-- Tamaño del mapa en yardas (ancho, alto)
function ns.MapYards(map)
    ns.MapToWorld(map, 0, 0)
    local c = worldCache[map]
    if not c then return nil end
    return math.abs(c.w), math.abs(c.h)
end

function ns.PlayerWorld()
    if not UnitPosition then return nil end
    local ok, a, b, _, inst = pcall(UnitPosition, "player")
    if not ok or not a or ns.IsSecret(a) then return nil end
    return a, b, inst
end

-- Distancia en yardas del jugador a un punto {map, x, y} (x, y de 0 a 100)
function ns.Distance(pt)
    if not pt then return nil end
    local a, b, inst = ns.PlayerWorld()
    local n, w, cont = ns.MapToWorld(pt.map, pt.x / 100, pt.y / 100)
    if not (a and n) or (inst and cont and inst ~= cont) then return nil end
    return math.sqrt((a - n) ^ 2 + (b - w) ^ 2)
end

-- El continente de un mapa (sube por los mapas padre hasta uno de tipo continente)
local function ContinentName(map)
    local guard = 0
    while map and guard < 6 and C_Map and C_Map.GetMapInfo do
        guard = guard + 1
        local ok, info = pcall(C_Map.GetMapInfo, map)
        if not ok or not info then return nil end
        if info.mapType == 2 then return info.name end
        map = info.parentMapID
    end
    return nil
end
ns.ContinentName = ContinentName

function ns.DistanceText(pt)
    local yards = ns.Distance(pt)
    if not yards then
        local name = pt and ContinentName(pt.map)
        return name and (ns.L("en %s (otro continente)")):format(name) or ns.L("en otro continente")
    end
    local m = yards * 0.9144
    if m >= 1000 then return (ns.L("a %.1f km")):format(m / 1000) end
    return (ns.L("a %d m")):format(math.floor(m + 0.5))
end

-- Marca un sitio: con TomTom, su flecha; sin TomTom, la chincheta del mapa del juego.
-- pt = {map, x, y (0-100), name}
function ns.SetWaypoint(pt, quiet)
    if not pt then return false end
    local tt = rawget(_G, "TomTom")
    local placed = false
    if tt and tt.AddWaypoint then
        placed = pcall(tt.AddWaypoint, tt, pt.map, pt.x / 100, pt.y / 100, { title = pt.name, persistent = false })
    end
    if not placed and C_Map and C_Map.SetUserWaypoint and UiMapPoint then
        local can = true
        if C_Map.CanSetUserWaypointOnMap then
            local ok, res = pcall(C_Map.CanSetUserWaypointOnMap, pt.map)
            can = ok and res
        end
        if can then
            placed = pcall(C_Map.SetUserWaypoint, UiMapPoint.CreateFromCoordinates(pt.map, pt.x / 100, pt.y / 100))
            if placed and C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint then
                pcall(C_SuperTrack.SetSuperTrackedUserWaypoint, true)
            end
        end
    end
    if not quiet then
        local where = ("%s (%.1f, %.1f)"):format(pt.name or ns.MapName(pt.map), pt.x, pt.y)
        if placed then ns.Print(ns.L("flecha puesta: ") .. where)
        else ns.Print(ns.L("no he podido poner la flecha aquí. Ve a: ") .. where) end
    end
    return placed
end

-- Abre el mapa del mundo en una zona (fuera de combate; si ya está abierto, cambia de zona).
-- Se le pide al juego con C_Map.OpenWorldMap, que lo abre él mismo. No llamar a OpenWorldMap() ni a
-- WorldMapFrame:SetMapID() desde aquí: el juego marcaría como "del addon" lo que se abra después (el correo
-- abre las bolsas) y bloquearía usar objetos de las bolsas ("Kaballaddon_Oficios has been blocked").
function ns.OpenMap(map)
    if not map or (InCombatLockdown and InCombatLockdown()) then return end
    if C_Map and C_Map.OpenWorldMap then
        pcall(C_Map.OpenWorldMap, map)
        return
    end
    local f = rawget(_G, "WorldMapFrame")
    if f and f:IsShown() then
        if f.SetMapID then pcall(f.SetMapID, f, map) end
    elseif OpenWorldMap then
        pcall(OpenWorldMap, map)
    end
end

-- Marca el sitio y abre el mapa del mundo en su zona (fuera de combate)
function ns.ShowOnMap(pt, quiet)
    if not pt then return false end
    local placed = ns.SetWaypoint(pt, quiet)
    ns.OpenMap(pt.map)
    return placed
end

function ns.Faction()
    local f = UnitFactionGroup and UnitFactionGroup("player")
    return (f == "Horde") and "Horde" or "Alliance"
end

function ns.SideOK(side)
    if side == "C" or not side then return true end
    return (side == "A") == (ns.Faction() == "Alliance")
end

function ns.Median(list)
    local n = #list
    if n == 0 then return nil end
    table.sort(list)
    local mid = math.floor((n + 1) / 2)
    if n % 2 == 1 then return list[mid] end
    return (list[mid] + list[mid + 1]) / 2
end
