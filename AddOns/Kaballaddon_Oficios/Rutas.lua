-- Plan de Oficios: rutas dibujadas por ti y rutas de la hermandad.
-- Un botón en el mapa grande abre la lista de rutas de la zona que miras: la automática, las tuyas y
-- las que ha compartido la hermandad (con su autor). La que cargas se ve en el mapa y el minimapa, y
-- la flecha del plan la sigue. Las tuyas se dibujan haciendo clic en los nodos (o en cualquier sitio:
-- punto de paso), con nombre y color.
--   Una ruta: { id, map, name, color = "rrggbb", closed, author, rev = hora del último cambio,
--               kinds = profesiones ("mh" = Minería y Herboristería; nil = según sus nodos),
--               items = { objeto, ... } lo que su autor dice que se encuentra (aparte de los nodos que une),
--               pts = { { x, y, k, s }, ... }, shared = hermandad con la que se comparte (solo las tuyas) }
--   x, y de 0 a 10000; k = objeto del nodo (nil = punto de paso); s = true si es un sitio de desuello (huella).
--   db.routes.mine[id]; db.routes.guild[hermandad][id] (o { gone = true, rev, author } si se dejó de compartir)
-- Solo edita una ruta su autor: los demás hacen una copia.
local ADDON, ns = ...

local MAX_POINTS = 200
local MAX_GUILD = 300           -- rutas de la hermandad que se guardan
local MAX_NAME = 160            -- bytes
local FORGET_GONE = 90 * 86400  -- lo que se recuerda que una ruta se dejó de compartir
local M = "oficios"             -- módulo en la red común de Kaballaddon

ns.ROUTE_COLORS = { "ffd100", "ff4040", "ff8c1a", "40e040", "30d5ff", "4a7dff", "d060ff", "ffffff" }

-- Para qué profesión es una ruta (puede ser para varias): letra que se guarda y se manda, y profesión
local KINDS = { { "m", 186 }, { "h", 182 }, { "s", 393 }, { "f", 356 } }
local KIND_PROF = {}
for _, k in ipairs(KINDS) do KIND_PROF[k[1]] = k[2] end

local MAX_ITEMS = 12  -- cosas marcadas a mano en una ruta

local edit          -- la ruta que se está dibujando
local autoPreview   -- la automática de una zona en la que no estás, cuando la eliges

---------------------------------------------------------------------------
-- Utilidades
---------------------------------------------------------------------------
function ns.HexColor(hex)
    local r, g, b = tostring(hex or ""):match("^(%x%x)(%x%x)(%x%x)$")
    if not r then return 1, 0.82, 0 end
    return tonumber(r, 16) / 255, tonumber(g, 16) / 255, tonumber(b, 16) / 255
end

-- Sin códigos de color ni caracteres raros (también lo que llega de otros)
local function CleanName(s)
    s = tostring(s or ""):gsub("|", ""):gsub("%c", " "):gsub("^%s+", ""):gsub("%s+$", "")
    if s == "" or #s > MAX_NAME then return nil end
    return s
end

local function CopyPoints(pts)
    local out = {}
    for i, p in ipairs(pts) do out[i] = { x = p.x, y = p.y, k = p.k, s = p.s } end
    return out
end

-- Mena, hierba o cuero: { prof, skill, es, en } (nil si no es ninguno)
local leathers
local function ItemInfo(id)
    local info = ns.NodeInfo(id)
    if info then return info end
    if not leathers then
        leathers = {}
        for i, l in ipairs(ns.LEATHER) do leathers[l.id] = { prof = ns.SKIN_LINE, skill = i, es = l.es, en = l.en } end
    end
    return leathers[id]
end

local function ItemName(id)
    local info = ItemInfo(id)
    return ns.ItemName(id, info and ns.Loc(info))
end

-- Menas, luego hierbas, luego cueros; y de menos a más nivel
local PROF_ORDER = {}
for i, k in ipairs(KINDS) do PROF_ORDER[k[2]] = i end
local function SortItems(list)
    table.sort(list, function(a, b)
        local x, y = ItemInfo(a), ItemInfo(b)
        local px, py = x and PROF_ORDER[x.prof] or 9, y and PROF_ORDER[y.prof] or 9
        if px ~= py then return px < py end
        local sx, sy = x and x.skill or 0, y and y.skill or 0
        if sx ~= sy then return sx < sy end
        return a < b
    end)
    return list
end

-- Lo que se encuentra en una ruta: los nodos que une y lo marcado a mano. Devuelve la lista y cuáles son de nodos.
function ns.RouteItems(r)
    local seen, joined, out = {}, {}, {}
    for _, p in ipairs(r.pts) do
        if p.k and not seen[p.k] then seen[p.k], joined[p.k] = true, true; out[#out + 1] = p.k end
    end
    for _, id in ipairs(r.items or {}) do
        if not seen[id] then seen[id] = true; out[#out + 1] = id end
    end
    return SortItems(out), joined
end

local function CopyItems(items)
    local out = {}
    for i, id in ipairs(items or {}) do out[i] = id end
    return out
end

-- Las profesiones de una ruta. Si su autor no las ha elegido, las de los nodos que une y lo que haya marcado.
function ns.RouteKinds(r)
    if r.kinds then return r.kinds end
    local has, out = {}, ""
    for _, p in ipairs(r.pts) do
        local info = p.k and ns.NodeInfo(p.k)
        if info then has[info.prof] = true end
        if p.s then has[ns.SKIN_LINE] = true end
    end
    for _, id in ipairs(r.items or {}) do
        local info = ItemInfo(id)
        if info then has[info.prof] = true end
    end
    for _, k in ipairs(KINDS) do if has[k[2]] then out = out .. k[1] end end
    return out
end

local function ToggleKind(set, letter)
    local out = ""
    for _, k in ipairs(KINDS) do
        local on = set:find(k[1], 1, true) ~= nil
        if k[1] == letter then on = not on end
        if on then out = out .. k[1] end
    end
    return out
end

-- El filtro de la lista: ns.char.routeHide = letras apagadas. Se ve si alguna de sus profesiones está
-- encendida, o si la ruta no es de ninguna.
function ns.RouteWanted(r)
    local kinds, hide = ns.RouteKinds(r), ns.char.routeHide or ""
    if kinds == "" or hide == "" then return true end
    for c in kinds:gmatch("%a") do if not hide:find(c, 1, true) then return true end end
    return false
end

-- La hermandad en la que estás (nil si no tienes o el juego aún no lo sabe)
local function GuildKey()
    if not (IsInGuild and IsInGuild() and GetGuildInfo) then return nil end
    local ok, name = pcall(GetGuildInfo, "player")
    if not ok or ns.IsSecret(name) or type(name) ~= "string" or name == "" then return nil end
    return name .. "-" .. ((GetRealmName and GetRealmName()) or "")
end

local function GuildRoutes(key)
    key = key or GuildKey()
    if not key then return {} end
    ns.db.routes.guild[key] = ns.db.routes.guild[key] or {}
    return ns.db.routes.guild[key]
end

local lastId = 0
local function NewId()
    lastId = lastId + 1
    return ns.B36(time()) .. ns.B36(math.random(36 ^ 3, 36 ^ 4 - 1)) .. ns.B36(lastId % 36)
end

local function NextRev(old) return math.max(time(), (old or 0) + 1) end

-- La ruta con ese id: la tuya o la de la hermandad. Devuelve también si es tuya.
function ns.FindRoute(id)
    if not (id and ns.db and ns.db.routes) then return nil end
    local r = ns.db.routes.mine[id]
    if r then return r, true end
    r = GuildRoutes()[id]
    if r and not r.gone then return r, false end
    return nil
end

local function ByName(a, b)
    local x, y = a.name:lower(), b.name:lower()
    if x ~= y then return x < y end
    return a.id < b.id
end

-- Las rutas de una zona: las tuyas y las de la hermandad
function ns.RoutesOf(map)
    local mine, guild = {}, {}
    for _, r in pairs(ns.db.routes.mine) do if r.map == map then mine[#mine + 1] = r end end
    for id, r in pairs(GuildRoutes()) do
        if not r.gone and r.map == map and not ns.db.routes.mine[id] then guild[#guild + 1] = r end
    end
    table.sort(mine, ByName)
    table.sort(guild, ByName)
    return mine, guild
end

---------------------------------------------------------------------------
-- De puntos guardados a la ruta que se dibuja y se sigue (misma forma que la automática)
---------------------------------------------------------------------------
-- El nodo de tu base que corresponde a un punto (para saber si lo has recogido hace poco)
local function NodeAt(map, p)
    local list = p.k and ns.db.nodes[map]
    if not list then return nil end
    local cx, cy = math.floor(p.x / 100), math.floor(p.y / 100)
    local best, bestKey, bd
    for dx = -1, 1 do
        for dy = -1, 1 do
            local key = p.k .. ":" .. (cx + dx) .. ":" .. (cy + dy)
            local n = list[key]
            if n then
                local d = (n.x - p.x) ^ 2 + (n.y - p.y) ^ 2
                if d <= 100 * 100 and (not bd or d < bd) then best, bestKey, bd = n, key, d end
            end
        end
    end
    return best, bestKey
end

local function Resolve(r)
    local w, h = ns.MapYards(r.map)
    w, h = w or 1000, h or 667
    local out = { map = r.map, order = {}, built = GetTime(), w = w, h = h, skipped = 0,
        color = r.color, closed = r.closed and #r.pts >= 3 or false, custom = r.id or true }
    local len = 0
    for i, p in ipairs(r.pts) do
        local n, key = NodeAt(r.map, p)
        n = n or { x = p.x, y = p.y, k = p.k, skin = p.s }
        out.order[i] = { key = key or ("r" .. i), n = n, px = n.x / 10000 * w, py = n.y / 10000 * h, weight = 1 }
    end
    local n = #out.order
    for i = 1, out.closed and n or n - 1 do
        local a, b = out.order[i], out.order[i % n + 1]
        len = len + math.sqrt((a.px - b.px) ^ 2 + (a.py - b.py) ^ 2)
    end
    out.length = len
    return out
end

-- La ruta cargada en una zona (nil = la automática)
function ns.CustomRoute(map)
    local r = ns.char and ns.char.routePick and ns.FindRoute(ns.char.routePick[map])
    if r and r.map == map and #r.pts >= 2 then return Resolve(r) end
    return nil
end

-- Lo que se dibuja en un mapa que no es el de tu zona
function ns.ViewedRoute(map)
    return ns.CustomRoute(map) or (autoPreview and autoPreview.map == map and autoPreview) or nil
end

-- La que se está dibujando, si es de este mapa
function ns.RouteDraft(map)
    if edit and edit.map == map then return Resolve(edit) end
    return nil
end

-- Mientras se dibuja solo hay que repintar (rehacer la ruta automática en cada clic sería lento)
local function Redraw()
    ns.RequestMapRedraw()
    if ns.PaintRoutes then ns.Safe("rutas", ns.PaintRoutes) end
end

local function Changed(map)
    if ns.route and ns.route.map == map or map == ns.PlayerZone() then ns.BuildRoute() end
    ns.RequestMapRedraw()
    ns.RequestRefresh(0.1)
    if ns.PaintRoutes then ns.Safe("rutas", ns.PaintRoutes) end
end

-- Carga una ruta en su zona. id = nil: la automática
function ns.LoadRoute(map, id)
    ns.char.routePick[map] = id
    ns.char.routeMap = true
    autoPreview = nil
    if not id and map ~= ns.PlayerZone() then autoPreview = ns.AutoRoute(map) end
    Changed(map)
end

---------------------------------------------------------------------------
-- Guardar, copiar y borrar
---------------------------------------------------------------------------
local function DefaultName(map)
    local used = {}
    for _, r in ipairs((ns.RoutesOf(map))) do used[r.name] = true end
    local i = 1
    while used[(ns.L("Ruta %d")):format(i)] do i = i + 1 end
    return (ns.L("Ruta %d")):format(i)
end

function ns.StartRoute(map, from)
    edit = { map = map, pts = {}, closed = false, color = ns.char.routeColor or ns.ROUTE_COLORS[1], undo = {}, free = false, items = {} }
    if from then
        edit.pts = CopyPoints(from.pts)
        edit.closed, edit.color = from.closed and true or false, from.color or edit.color
        edit.name = from.name
        edit.kinds = from.kinds
        edit.items = CopyItems(from.items)
        edit.id = from.id
    end
    edit.name = edit.name or DefaultName(map)
    Redraw()
    return edit
end

function ns.EditRoute(id)
    local r = ns.db.routes.mine[id]
    if r then return ns.StartRoute(r.map, r) end
end

-- Copia para editarla: de una ruta de la hermandad o, sin id, de la automática
function ns.CopyRoute(map, id)
    local r = id and ns.FindRoute(id)
    local from
    if r then
        local name = (ns.L("%s (copia)")):format(r.name)
        from = { pts = r.pts, closed = r.closed, color = r.color, kinds = r.kinds, items = r.items, name = CleanName(name) or r.name }
    else
        from = { pts = {}, closed = true }
        for i, p in ipairs(ns.AutoRoute(map).order) do
            if i > MAX_POINTS then break end
            from.pts[i] = { x = p.n.x, y = p.n.y, k = p.n.k }
        end
    end
    return ns.StartRoute(map, from)
end

function ns.CancelRoute()
    edit = nil
    Redraw()
end

-- Guarda la que se está dibujando y la carga. Devuelve la ruta, o nil y el motivo.
function ns.SaveRoute()
    if not edit then return nil end
    if #edit.pts < 2 then return nil, ns.L("Una ruta necesita al menos dos puntos.") end
    local name = CleanName(edit.name)
    if not name then return nil, ns.L("Ponle un nombre a la ruta.") end
    local r = edit.id and ns.db.routes.mine[edit.id]
    if not r then
        r = { id = NewId(), map = edit.map, author = ns.MyOrigin(), created = time() }
        ns.db.routes.mine[r.id] = r
    end
    r.name, r.color, r.pts, r.kinds = name, edit.color, CopyPoints(edit.pts), edit.kinds
    r.items = CopyItems(edit.items)
    r.closed = edit.closed and #edit.pts >= 3 or false
    r.rev = NextRev(r.rev)
    ns.char.routeColor = r.color
    edit = nil
    if r.shared and r.shared == GuildKey() then ns.SendRoute(r) end
    ns.LoadRoute(r.map, r.id)
    return r
end

-- Deja de compartir: se apunta para que también lo sepan los que ahora no están conectados
local function Unshare(r)
    local key = r.shared
    if not key then return end
    r.shared = nil
    r.rev = NextRev(r.rev)
    GuildRoutes(key)[r.id] = { gone = true, rev = r.rev, author = r.author }
    if key == GuildKey() then ns.SendRouteGone(r.id, r.rev) end
end

function ns.ShareRoute(id, on)
    local r = ns.db.routes.mine[id]
    if not r then return false end
    if on then
        local key = GuildKey()
        if not key then ns.Print(ns.L("no estás en ninguna hermandad.")); return false end
        if not ns.db.share then ns.Print(ns.L("tienes apagado «Compartir con amigos y hermandad»: enciéndelo en las opciones.")); return false end
        if r.shared and r.shared ~= key then Unshare(r) end
        local old = GuildRoutes(key)[id]
        r.shared = key
        r.rev = NextRev(math.max(r.rev or 0, old and old.rev or 0))
        GuildRoutes(key)[id] = nil
        ns.SendRoute(r)
        ns.Print((ns.L("ruta «%s» compartida con la hermandad. Si la cambias, les llega sola.")):format(r.name))
    else
        Unshare(r)
        ns.Print((ns.L("la ruta «%s» ya no se comparte.")):format(r.name))
    end
    Changed(r.map)
    return true
end

function ns.DeleteRoute(id)
    local r = ns.db.routes.mine[id]
    if not r then return end
    Unshare(r)
    ns.db.routes.mine[id] = nil
    if ns.char.routePick[r.map] == id then ns.char.routePick[r.map] = nil end
    Changed(r.map)
end

---------------------------------------------------------------------------
-- Dibujar: qué hace cada clic
---------------------------------------------------------------------------
-- Marca o desmarca a mano algo que se encuentra en la ruta
function ns.ToggleRouteItem(id)
    if not edit then return end
    for i, v in ipairs(edit.items) do
        if v == id then table.remove(edit.items, i); Redraw(); return end
    end
    local _, joined = ns.RouteItems(edit)
    if joined[id] then return end -- sale de los nodos que une: ya está
    if #edit.items >= MAX_ITEMS then
        ns.Print((ns.L("puedes marcar %d cosas como mucho.")):format(MAX_ITEMS))
        return
    end
    edit.items[#edit.items + 1] = id
    Redraw()
end

local function Remember()
    edit.undo[#edit.undo + 1] = { pts = CopyPoints(edit.pts), closed = edit.closed, free = edit.free }
    if #edit.undo > 50 then table.remove(edit.undo, 1) end
end

function ns.RouteUndo()
    local u = edit and table.remove(edit.undo)
    if not u then return end
    -- si lo último fue cerrar la vuelta, se vuelve a la herramienta que había
    if u.closed then edit.free = false elseif edit.closed then edit.free = u.free end
    edit.pts, edit.closed = u.pts, u.closed
    Redraw()
end

local function SegDist(p, a, b)
    local dx, dy = b.x - a.x, b.y - a.y
    local l2 = dx * dx + dy * dy
    local t = l2 > 0 and math.max(0, math.min(1, ((p.x - a.x) * dx + (p.y - a.y) * dy) / l2)) or 0
    return (p.x - a.x - t * dx) ^ 2 + (p.y - a.y - t * dy) ^ 2
end

-- Cerrar la vuelta es terminar: se deja el trazo libre
function ns.CloseLoop()
    edit.closed, edit.free = true, false
end

-- x, y: dónde (0-10000); k: el nodo que hay ahí; skin: hay una huella de desuello; near: a qué distancia un punto cuenta como el mismo.
--   clic                añade al final (en el primer punto: cierra el círculo)
--   Mayús + clic        mete el punto en el tramo más cercano
--   clic derecho        quita el punto que hay debajo; si no hay, deshace lo último
function ns.RouteClick(x, y, k, button, shift, near, skin)
    if not edit then return end
    x, y = math.floor(x + 0.5), math.floor(y + 0.5)
    if x <= 0 or y <= 0 or x >= 10000 or y >= 10000 then return end
    near = near or 60
    local pts = edit.pts
    local hit, hd
    for i, p in ipairs(pts) do
        local d = (p.x - x) ^ 2 + (p.y - y) ^ 2
        if d <= near * near and (not hd or d < hd) then hit, hd = i, d end
    end
    if button == "RightButton" then
        if not hit then ns.RouteUndo(); return end
        Remember()
        table.remove(pts, hit)
        if #pts < 3 then edit.closed = false end
    else
        local p = { x = x, y = y, k = k, s = skin or nil }
        if hit == #pts and hit then return end
        if hit == 1 and #pts >= 3 and not shift then
            if edit.closed then return end
            Remember()
            ns.CloseLoop()
        elseif edit.closed and not shift then
            return -- vuelta cerrada: terminada, un clic suelto no pone más líneas
        elseif #pts >= MAX_POINTS then
            ns.Print((ns.L("una ruta puede tener %d puntos como mucho.")):format(MAX_POINTS))
            return
        elseif shift and #pts >= 2 then
            if hit then return end
            local best, bd
            for i = 1, edit.closed and #pts or #pts - 1 do
                local d = SegDist(p, pts[i], pts[i % #pts + 1])
                if not bd or d < bd then best, bd = i, d end
            end
            Remember()
            table.insert(pts, best + 1, p)
        else
            Remember()
            pts[#pts + 1] = p
        end
    end
    Redraw()
end

---------------------------------------------------------------------------
-- Red (la común de Kaballaddon; las versiones antiguas no conocen estos mensajes y los ignoran)
--   RI  lista «id:rev» de lo que tengo, al entrar
--   RT  una ruta          RX  una ruta que se dejó de compartir          RQ  ids que me faltan
-- Las rutas se guardan y cualquiera las reenvía, así llegan aunque su autor no esté conectado. Antes de
-- contestar se espera un poco: si otro ya lo ha hecho, no se repite.
---------------------------------------------------------------------------
local Comm = rawget(_G, "Kaballaddon") and Kaballaddon.Comm

-- Los mensajes largos se trocean por bytes: los textos van en %XX para no partir una letra con acento
local function Enc(s) return (tostring(s or ""):gsub("[^%w ]", function(c) return ("%%%02x"):format(c:byte()) end)) end
local function Dec(s) return (tostring(s or ""):gsub("%%(%x%x)", function(h) return string.char(tonumber(h, 16)) end)) end

local function Send(kind, fields)
    if Comm and ns.db.share and GuildKey() then Comm.Send(M, kind, fields, "GUILD") end
end

function ns.SendRoute(r)
    local pts, items = {}, {}
    for i, id in ipairs(r.items or {}) do items[i] = ns.B36(id) end
    for i, p in ipairs(r.pts) do
        pts[i] = ns.B36(p.x) .. "," .. ns.B36(p.y) .. (p.k and ("," .. ns.B36(p.k)) or "") .. (p.s and ",,s" or "")
    end
    Send("RT", { r.id, ns.B36(r.rev), ns.B36(r.map), Enc(r.author), r.color, r.closed and 1 or 0, Enc(r.name), table.concat(pts, ";"), ns.RouteKinds(r), table.concat(items, ",") })
end
function ns.SendRouteGone(id, rev) Send("RX", { id, ns.B36(rev) }) end

-- Lo que puedo contar a la hermandad: mis compartidas y todo lo que me ha llegado
local function Known()
    local key = GuildKey()
    local out = {}
    if not key then return out end
    local guild = GuildRoutes(key)
    for id, r in pairs(guild) do
        if r.gone and time() - r.rev > FORGET_GONE then guild[id] = nil else out[id] = r end
    end
    for id, r in pairs(ns.db.routes.mine) do if r.shared == key then out[id] = r end end
    return out
end

function ns.SendRouteList()
    local ids = {}
    for id, r in pairs(Known()) do ids[#ids + 1] = id .. ":" .. ns.B36(r.rev) end
    Send("RI", { table.concat(ids, ",") })
end

local pending = {}  -- [id] = rev que voy a mandar si nadie se adelanta
local function SendSoon(id, rev)
    if pending[id] then return end
    pending[id] = rev
    -- el autor contesta antes que los demás
    local wait = ns.db.routes.mine[id] and (0.5 + math.random()) or (3 + math.random() * 8)
    ns.After(wait, function()
        if not pending[id] then return end
        pending[id] = nil
        local r = Known()[id]
        if not r then return end
        if r.gone then ns.SendRouteGone(id, r.rev) else ns.SendRoute(r) end
    end)
end
local function Heard(id, rev) if pending[id] and rev >= pending[id] then pending[id] = nil end end

-- Avisa de las rutas nuevas (juntas, si llegan varias a la vez)
local news = {}
local function News(r)
    if not ns.RouteWanted(r) then return end -- de una profesión que tienes apagada en la lista
    news[#news + 1] = r
    if #news > 1 then return end
    ns.After(6, function()
        local list = news
        news = {}
        if #list == 1 then
            ns.Print((ns.L("%s ha compartido la ruta «%s» (%s). Está en el botón de rutas del mapa.")):format(list[1].author, list[1].name, ns.MapName(list[1].map)))
        else
            ns.Print((ns.L("%d rutas nuevas de la hermandad. Están en el botón de rutas del mapa.")):format(#list))
        end
    end)
end

local function Take(id, rev36, map36, author, color, closed, name, body, kinds, items36)
    local rev, map = ns.N36(rev36 or ""), ns.N36(map36 or "")
    author, name = CleanName(Dec(author)), CleanName(Dec(name))
    if not (id and id:match("^%w+$") and #id <= 20 and rev and map and author and name) then return end
    if rev > time() + 7200 or not (color or ""):match("^%x%x%x%x%x%x$") then return end
    local pts = {}
    for part in (body or ""):gmatch("[^;]+") do
        local x, y, k, s = part:match("^(%w+),(%w+),?(%w*),?(s?)$")
        x, y, k = x and ns.N36(x), y and ns.N36(y), k and k ~= "" and ns.N36(k) or nil
        if not (x and y) or x <= 0 or y <= 0 or x >= 10000 or y >= 10000 or #pts >= MAX_POINTS then return end
        pts[#pts + 1] = { x = x, y = y, k = k, s = s == "s" or nil }
    end
    if #pts < 2 then return end
    if kinds and (#kinds > 8 or not kinds:match("^%l*$")) then kinds = nil end
    local items = {}
    for id36 in (items36 or ""):gmatch("%w+") do
        local item = ns.N36(id36)
        if item and item > 0 and item < 1000000 and #items < MAX_ITEMS then items[#items + 1] = item end
    end
    Heard(id, rev)
    -- las mías las cambio solo yo
    if ns.db.routes.mine[id] then return end
    local key = GuildKey()
    local guild = GuildRoutes(key)
    local old = guild[id]
    if old and (old.rev >= rev or (old.author and old.author ~= author)) then return end
    if not old then
        local n = 0
        for _, r in pairs(guild) do if not r.gone then n = n + 1 end end
        if n >= MAX_GUILD then return end
    end
    local r = { id = id, rev = rev, map = map, author = author, color = color:lower(), closed = closed == "1", name = name, pts = pts, kinds = kinds, items = items }
    if author == ns.MyOrigin() and not old then
        -- es mía, pero este ordenador no la tenía (otro PC o datos borrados): la recupero
        r.shared = key
        ns.db.routes.mine[id] = r
    else
        guild[id] = r
        if not old or old.gone then News(r) end
    end
    Changed(map)
end

local function TakeGone(id, rev36)
    local rev = ns.N36(rev36 or "")
    if not (id and id:match("^%w+$") and #id <= 20 and rev) or rev > time() + 7200 then return end
    Heard(id, rev)
    local mine = ns.db.routes.mine[id]
    if mine then
        -- la dejé de compartir desde otro ordenador: aquí se queda, pero ya solo para mí
        if mine.shared == GuildKey() and rev > mine.rev then mine.shared = nil; mine.rev = rev; Changed(mine.map) end
        return
    end
    local guild = GuildRoutes()
    local old = guild[id]
    if old and old.rev >= rev then return end
    -- también se apunta si no la tenía: así no la vuelvo a pedir cada vez que entro
    guild[id] = { gone = true, rev = rev, author = old and old.author }
    if old and old.map then
        if ns.char.routePick[old.map] == id then ns.char.routePick[old.map] = nil end
        Changed(old.map)
    end
end

local function OnList(body)
    local known, theirs, ask = Known(), {}, {}
    for id, rev36 in (body or ""):gmatch("(%w+):(%w+)") do
        local rev = ns.N36(rev36) or 0
        theirs[id] = true
        local r = known[id]
        if r and r.rev > rev then SendSoon(id, r.rev)
        elseif not ns.db.routes.mine[id] and (not r or r.rev < rev) then ask[#ask + 1] = { id = id, rev = rev } end
    end
    for id, r in pairs(known) do if not theirs[id] and not r.gone then SendSoon(id, r.rev) end end
    if #ask == 0 then return end
    -- pido lo que me falta, si no me ha llegado mientras tanto porque lo ha pedido otro
    ns.After(1 + math.random() * 12, function()
        local now, ids = Known(), {}
        for _, a in ipairs(ask) do
            if not now[a.id] or now[a.id].rev < a.rev then ids[#ids + 1] = a.id end
        end
        if #ids > 0 then Send("RQ", { table.concat(ids, ",") }) end
    end)
end

local function OnAsk(body)
    local known = Known()
    for id in (body or ""):gmatch("%w+") do if known[id] then SendSoon(id, known[id].rev) end end
end

if Comm and Comm.Register then
    -- solo por la hermandad, y solo si compartes y ya se sabe en qué hermandad estás
    local function On(kind, fn)
        Comm.Register(M, kind, function(_, ...)
            if Comm.channel ~= "GUILD" or not (ns.db and ns.db.routes and ns.char and ns.db.share and GuildKey()) then return end
            fn(...)
        end)
    end
    On("RI", OnList)
    On("RT", Take)
    On("RX", TakeGone)
    On("RQ", OnAsk)
end

---------------------------------------------------------------------------
-- Ventana sobre el mapa: la lista de rutas y el editor
-- (es parte del mapa, como el buscador: no se registra como ventana, porque se cerraría -y con ella lo
-- que estés dibujando- al abrirse cualquier otra)
---------------------------------------------------------------------------
local ROWS, ROW_H, WIDTH = 10, 21, 370
local HEAD_H, OPTS_H = 22, 84  -- cabecera de un apartado y alto de los ajustes desplegados
local GOLD = { 0.83, 0.63, 0.09 }
local PLUS, MINUS = "Interface\\Buttons\\UI-PlusButton-Up", "Interface\\Buttons\\UI-MinusButton-Up"
local BAR_W, BAR_H = 690, 120
local BAR_ICONS = 16
local routeButton, panel, bar, catcher, tracker, frame
local open = false      -- abierta: la lista o, si se está dibujando, la barra
local offset = 0

local function CanDraw(map)
    if not (map and C_Map and C_Map.GetMapInfo) then return false end
    local ok, info = pcall(C_Map.GetMapInfo, map)
    return ok and info and (info.mapType or 3) >= 3 or false
end

-- Qué hay bajo el ratón: sitio (0-10000), nodo dibujado, punto de la ruta y la distancia que cuenta como «el mismo»
local function UnderCursor()
    local o = ns.mapOverlay
    if not (edit and o and edit.map == ns.viewedMap) then return nil end
    local left, top, sc, W, H = o:GetLeft(), o:GetTop(), o:GetEffectiveScale(), o:GetWidth(), o:GetHeight()
    if not (left and top and sc and sc > 0 and W and W > 0 and H and H > 0) then return nil end
    local cx, cy = GetCursorPosition()
    local px, py = cx / sc - left, top - cy / sc
    local node, nd
    for _, d in ipairs(ns.mapDrawn or {}) do
        -- un nodo o un sitio con bichos (huella de desuello, o lo que se esté buscando)
        local it = d.n or d.spot
        if it then
            local dd = (d.x - px) ^ 2 + (d.y - py) ^ 2
            local r = d.r * 1.6
            if dd <= r * r and (not nd or dd < nd) then
                node, nd = d.n or { x = it.x, y = it.y, s = it.src ~= "farm" or nil }, dd
            end
        end
    end
    -- unos 9 puntos de pantalla, a cualquier zoom
    local canvas = WorldMapFrame.GetCanvasScale and WorldMapFrame:GetCanvasScale() or 1
    local near = 9 / math.max(canvas, 0.05) / W * 10000
    local x, y = px / W * 10000, py / H * 10000
    local point, pd
    for _, p in ipairs(edit.pts) do
        local dd = (p.x - x) ^ 2 + (p.y - y) ^ 2
        if dd <= near * near and (not pd or dd < pd) then point, pd = p, dd end
    end
    return x, y, node, point, near
end

local function CtrlDown() return IsControlKeyDown and IsControlKeyDown() and true or false end

-- ¿Un clic en un sitio vacío pone un punto? Con la herramienta «Trazo libre» o, sin cambiarla, con Ctrl
local function FreeClick() return edit ~= nil and (edit.free or CtrlDown()) end

-- Clic en el mapa: en un nodo, en un punto de la ruta o, en trazo libre, en cualquier sitio
local function OnMapClick(button)
    local x, y, node, point, near = UnderCursor()
    if not x then return end
    local on = node or point
    if on then ns.RouteClick(on.x, on.y, on.k, button, IsShiftKeyDown(), near, on.k == nil and on.s == true)
    elseif FreeClick() then ns.RouteClick(x, y, nil, button, IsShiftKeyDown(), near) end
end

-- Trazo libre: una línea tenue del último punto al ratón enseña lo que hará el clic
local preview
function ns.RoutePreview()
    local o = ns.mapOverlay
    local last = edit and edit.pts[#edit.pts]
    local x, y, node
    if open and o and last and edit.free and not IsShiftKeyDown() and WorldMapFrame.ScrollContainer:IsMouseOver() then
        x, y, node = UnderCursor()
    end
    if not x then
        if preview then preview:Hide() end
        return
    end
    if node then x, y = node.x, node.y end
    preview = preview or o:CreateLine(nil, "OVERLAY")
    local W, H = o:GetWidth(), o:GetHeight()
    local canvas = WorldMapFrame.GetCanvasScale and WorldMapFrame:GetCanvasScale() or 1
    local r, g, b = ns.HexColor(edit.color)
    preview:SetThickness(2 / math.max(canvas, 0.05))
    preview:SetColorTexture(r, g, b, 0.4)
    preview:SetStartPoint("TOPLEFT", o, last.x / 10000 * W, -last.y / 10000 * H)
    preview:SetEndPoint("TOPLEFT", o, x / 10000 * W, -y / 10000 * H)
    preview:Show()
end

-- El recogedor de clics solo está puesto mientras hay algo que pulsar debajo del ratón (o en trazo libre).
-- El resto del tiempo el mapa recibe el ratón como siempre: se arrastra y se acerca con normalidad.
local function TrackCursor()
    ns.RoutePreview()
    -- con un botón apretado no se cambia: cortaría el arrastre del mapa o el clic a medias
    if IsMouseButtonDown and IsMouseButtonDown() then return end
    local on = false
    if WorldMapFrame.ScrollContainer:IsMouseOver() then
        local x, _, node, point = UnderCursor()
        -- con la vuelta cerrada solo se meten puntos en medio (Mayús): lo demás es del mapa
        local add = not edit or not edit.closed or IsShiftKeyDown()
        on = x ~= nil and (point ~= nil or (add and (node ~= nil or FreeClick())))
    end
    if catcher:IsShown() ~= on then catcher:SetShown(on) end
end

local function Tip(b, title, body)
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine(ns.L(title), 1, 0.82, 0)
        if body then GameTooltip:AddLine(ns.L(body), 1, 1, 1, true) end
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

-- Icono de profesión que se enciende y se apaga (en el editor y en el filtro de la lista)
local function Chip(parent, kind, body, onClick)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(22, 22)
    b.kind = kind[1]
    b.edge = b:CreateTexture(nil, "BACKGROUND")
    b.edge:SetAllPoints()
    b.edge:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 1)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetPoint("TOPLEFT", 2, -2)
    b.icon:SetPoint("BOTTOMRIGHT", -2, 2)
    b.icon:SetTexture(ns.PROFS[kind[2]].icon)
    b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    b:SetScript("OnClick", function() ns.Safe("rutas", onClick, kind[1]) end)
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine(ns.Loc(ns.PROFS[kind[2]]), 1, 0.82, 0)
        GameTooltip:AddLine(ns.L(body), 1, 1, 1, true)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    function b:SetOn(on)
        self.on = on
        self.edge:SetShown(on)
        self.icon:SetDesaturated(not on)
        self.icon:SetAlpha(on and 1 or 0.45)
    end
    return b
end

-- Apartados que se pliegan (se recuerda por personaje): ajustes, mis rutas y las de la hermandad
local function Folded(key) return ns.char.routeFold ~= nil and ns.char.routeFold[key] or false end
local function Fold(key)
    ns.char.routeFold = ns.char.routeFold or {}
    ns.char.routeFold[key] = not ns.char.routeFold[key] or nil
    offset = 0
    ns.PaintRoutes()
end

local function FoldTip(self, key)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:AddLine(Folded(key) and ns.L("Clic: desplegar") or ns.L("Clic: plegar"), 1, 1, 1)
    GameTooltip:Show()
end

local function KindIcons(r)
    local out = ""
    for c in ns.RouteKinds(r):gmatch("%a") do
        if KIND_PROF[c] then out = out .. "|T" .. ns.PROFS[KIND_PROF[c]].icon .. ":14:14:0:0:64:64:5:59:5:59|t" end
    end
    return out ~= "" and (out .. " ") or ""
end

local function ItemIcon(id, size) return ("|T%s:%d:%d:0:0:64:64:5:59:5:59|t"):format(tostring(ns.ItemIcon(id)), size, size) end

-- El menú de «Qué se encuentra»: primero lo que se conoce de la zona; luego, todo lo demás
function ns.RouteItemMenu()
    if not edit then return {} end
    local function Item(id)
        return { text = ItemIcon(id, 16) .. " " .. ItemName(id),
            checked = function()
                if not edit then return false end
                for _, v in ipairs((ns.RouteItems(edit))) do if v == id then return true end end
                return false
            end,
            func = function() ns.ToggleRouteItem(id) end }
    end
    local zone, have = {}, {}
    for _, n in pairs(ns.db.nodes[edit.map] or {}) do
        if not have[n.k] and ns.NodeInfo(n.k) then have[n.k] = true; zone[#zone + 1] = n.k end
    end
    local items = { { title = true, text = ns.L("Qué se encuentra en esta ruta") } }
    for _, id in ipairs(SortItems(zone)) do items[#items + 1] = Item(id) end
    items[#items + 1] = { divider = true }
    local function All(text, prof)
        local ids, sub = {}, {}
        if prof == ns.SKIN_LINE then for _, l in ipairs(ns.LEATHER) do ids[#ids + 1] = l.id end
        else for id, n in pairs(ns.NODES) do if n.prof == prof then ids[#ids + 1] = id end end end
        for _, id in ipairs(SortItems(ids)) do sub[#sub + 1] = Item(id) end
        items[#items + 1] = { text = ns.L(text), sub = sub }
    end
    All("Todas las menas", 186)
    All("Todas las hierbas", 182)
    All("Cueros y escamas", ns.SKIN_LINE)
    return items
end

-- El cuadro de una ruta de la lista: de quién es y qué se encuentra
local function RouteTip(owner, r)
    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    GameTooltip:AddLine(r.name, 1, 0.82, 0)
    GameTooltip:AddLine((ns.L("de %s")):format(ns.Net.Short(r.author)) .. " · " .. (ns.L("%d puntos")):format(#r.pts), 0.7, 0.7, 0.7)
    local items = ns.RouteItems(r)
    if #items > 0 then
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine(ns.L("Se encuentra:"), 1, 0.82, 0)
        for _, id in ipairs(items) do GameTooltip:AddLine(ItemIcon(id, 16) .. " " .. ItemName(id), 1, 1, 1) end
    end
    GameTooltip:Show()
end

local function BuildPanel()
    local K = Kaballaddon
    local sc = WorldMapFrame.ScrollContainer
    local base = (sc:GetFrameLevel() or 1)

    -- recoge los clics del mapa mientras se dibuja, solo encima de un nodo o un punto (TrackCursor)
    catcher = CreateFrame("Button", nil, WorldMapFrame)
    catcher:SetAllPoints(sc)
    catcher:SetFrameStrata(WorldMapFrame:GetFrameStrata() or "HIGH")
    catcher:SetFrameLevel(base + 480)
    catcher:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    catcher:SetScript("OnClick", function(_, button) ns.Safe("rutas", OnMapClick, button) end)
    if catcher.EnableMouseWheel then catcher:EnableMouseWheel(false) end
    catcher:Hide()
    tracker = CreateFrame("Frame", nil, WorldMapFrame)
    tracker:SetScript("OnUpdate", function() ns.Safe("rutas", TrackCursor) end)
    tracker:Hide()

    -- en trazo libre, un borde del color de la ruta alrededor del mapa: se ve que está activo
    frame = CreateFrame("Frame", nil, WorldMapFrame)
    frame:SetAllPoints(sc)
    frame:SetFrameStrata(WorldMapFrame:GetFrameStrata() or "HIGH")
    frame:SetFrameLevel(base + 470)
    frame:EnableMouse(false)
    frame:Hide()
    frame.sides = {}
    for i, s in ipairs({ { "TOPLEFT", "TOPRIGHT" }, { "BOTTOMLEFT", "BOTTOMRIGHT" }, { "TOPLEFT", "BOTTOMLEFT" }, { "TOPRIGHT", "BOTTOMRIGHT" } }) do
        local t = frame:CreateTexture(nil, "OVERLAY")
        t:SetPoint(s[1])
        t:SetPoint(s[2])
        if i <= 2 then t:SetHeight(3) else t:SetWidth(3) end
        frame.sides[i] = t
    end

    local f = K.Panel("KbOficiosRoutes", WIDTH, 300, WorldMapFrame)
    panel = f
    f:SetFrameStrata(WorldMapFrame:GetFrameStrata() or "HIGH")
    f:SetFrameLevel(base + 520)
    f:Hide()
    local function Movable(w)
        w:SetMovable(true)
        w:EnableMouse(true)
        w:RegisterForDrag("LeftButton")
        w:SetScript("OnDragStart", function(self) self:StartMoving() end)
        w:SetScript("OnDragStop", function(self)
            self:StopMovingOrSizing()
            if self.SetUserPlaced then pcall(self.SetUserPlaced, self, false) end -- que el juego no guarde el sitio
        end)
    end
    Movable(f)
    f.head = K.Kit.Header(f, "", { icon = "Interface\\Icons\\INV_Misc_Map_01", size = 20, textSize = 13 })
    f.close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    f.close:SetSize(24, 24)
    f.close:SetPoint("TOPRIGHT", -3, -3)
    f.close:SetScript("OnClick", function() ns.ToggleRoutes(false) end)

    -- lista
    local l = CreateFrame("Frame", nil, f)
    f.list = l
    l:SetPoint("TOPLEFT", 0, -34)
    l:SetPoint("BOTTOMRIGHT")
    l:EnableMouseWheel(true)
    l:SetScript("OnMouseWheel", function(_, d) offset = offset - d; ns.PaintRoutes() end)
    -- ajustes: un recuadro aparte, con su cabecera que lo pliega
    local o = K.Kit.Inset(l)
    l.opts = o
    o:SetPoint("TOPLEFT", 10, 0)
    o:SetWidth(WIDTH - 20)
    local h = CreateFrame("Button", nil, o)
    o.head = h
    h:SetPoint("TOPLEFT")
    h:SetSize(WIDTH - 20, HEAD_H)
    local band = h:CreateTexture(nil, "BACKGROUND")
    band:SetAllPoints()
    band:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 0.16)
    local hl = h:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(1, 1, 1, 0.06)
    h.fold = h:CreateTexture(nil, "ARTWORK")
    h.fold:SetSize(14, 14)
    h.fold:SetPoint("LEFT", 5, 0)
    h.text = K.Text(h, 12, 1, 0.82, 0)
    h.text:SetPoint("LEFT", 24, 0)
    h.right = K.Text(h, 11, 0.75, 0.75, 0.75)
    h.right:SetPoint("RIGHT", -6, 0)
    h.right:SetJustifyH("RIGHT")
    h:SetScript("OnClick", function() Fold("opts") end)
    h:SetScript("OnEnter", function(self) FoldTip(self, "opts") end)
    h:SetScript("OnLeave", function() GameTooltip:Hide() end)
    local body = CreateFrame("Frame", nil, o)
    o.body = body
    body:SetPoint("TOPLEFT", 0, -HEAD_H)
    body:SetPoint("BOTTOMRIGHT")
    l.showText = K.Text(body, 12)
    l.showText:SetPoint("TOPLEFT", 10, -10)
    -- dónde se dibuja (los mismos interruptores que en las opciones del plan)
    l.checks = {}
    for i, c in ipairs({ { "routeMap", "Ruta en el mapa" }, { "routeMini", "Ruta en el minimapa" } }) do
        local cb = CreateFrame("CheckButton", nil, body, "UICheckButtonTemplate")
        cb:SetSize(22, 22)
        cb:SetPoint("TOPLEFT", 6 + (i - 1) * (WIDTH - 20) / 2, -34)
        cb.label = K.Text(body, 12)
        cb.label:SetPoint("LEFT", cb, "RIGHT", 1, 0)
        cb.key, cb.label.key = c[1], c[2]
        cb:SetScript("OnClick", function() ns.ToggleSetting(c[1]); ns.PaintRoutes() end)
        l.checks[i] = cb
    end
    -- la lista, en otro recuadro
    l.box = K.Kit.Inset(l)
    l.box:SetWidth(WIDTH - 20)
    l.chips = {}
    for i, kind in ipairs(KINDS) do
        local b = Chip(body, kind, "Clic: ver u ocultar las rutas de esta profesión.", function(letter)
            ns.char.routeHide = ToggleKind(ns.char.routeHide or "", letter)
            offset = 0
            ns.PaintRoutes()
        end)
        b:SetPoint("TOPRIGHT", -8 - (#KINDS - i) * 27, -6)
        l.chips[i] = b
    end
    l.rows = {}
    for i = 1, ROWS do
        local b = CreateFrame("Button", nil, l.box)
        b:SetSize(WIDTH - 22, ROW_H)
        b:SetPoint("TOPLEFT", 1, -1 - (i - 1) * ROW_H)
        b.band = b:CreateTexture(nil, "BACKGROUND")
        b.band:SetAllPoints()
        b.fold = b:CreateTexture(nil, "ARTWORK")
        b.fold:SetSize(14, 14)
        b.fold:SetPoint("LEFT", 4, 0)
        b.sel = b:CreateTexture(nil, "BORDER")
        b.sel:SetAllPoints()
        b.sel:SetColorTexture(0.83, 0.63, 0.09, 0.28)
        b.swatch = b:CreateTexture(nil, "ARTWORK")
        b.swatch:SetSize(14, 4)
        b.swatch:SetPoint("LEFT", 4, 0)
        b.right = K.Text(b, 11, 0.65, 0.65, 0.65)
        b.right:SetPoint("RIGHT", -4, 0)
        b.right:SetJustifyH("RIGHT")
        b.text = K.Text(b, 12)
        b.text:SetPoint("LEFT", 24, 0)
        b.text:SetPoint("RIGHT", b.right, "LEFT", -6, 0)
        if b.text.SetWordWrap then b.text:SetWordWrap(false) end
        local hl = b:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints()
        hl:SetColorTexture(1, 1, 1, 0.08)
        b:SetScript("OnClick", function(self)
            if self.entry and self.entry.section then Fold(self.entry.section)
            elseif self.entry and not self.entry.title then ns.LoadRoute(ns.viewedMap, self.entry.id) end
        end)
        b:SetScript("OnEnter", function(self)
            if self.entry and self.entry.section then FoldTip(self, self.entry.section); return end
            local r = self.entry and self.entry.id and ns.FindRoute(self.entry.id)
            if r then ns.Safe("rutas", RouteTip, self, r) end
        end)
        b:SetScript("OnLeave", function() GameTooltip:Hide() end)
        l.rows[i] = b
    end
    l.more = K.Text(l, 11, 0.65, 0.65, 0.65)
    l.more:SetPoint("BOTTOMLEFT", 12, 64)
    local function Btn(parent, x, y, w, fn)
        local b = K.Button(parent, "", w)
        b:SetPoint("BOTTOMLEFT", x, y)
        b:SetScript("OnClick", function(self) ns.Safe("rutas", fn, self) end)
        return b
    end
    l.create = Btn(l, 10, 36, 172, function() ns.StartRoute(ns.viewedMap) end)
    l.edit = Btn(l, 188, 36, 172, function()
        local id = ns.char.routePick[ns.viewedMap]
        if id and ns.db.routes.mine[id] then ns.EditRoute(id) else ns.CopyRoute(ns.viewedMap, id) end
    end)
    l.share = Btn(l, 10, 10, 172, function()
        local r = ns.db.routes.mine[ns.char.routePick[ns.viewedMap] or ""]
        if r then ns.ShareRoute(r.id, not r.shared) end
    end)
    l.del = Btn(l, 188, 10, 172, function()
        local r = ns.db.routes.mine[ns.char.routePick[ns.viewedMap] or ""]
        if not r then return end
        local text = (ns.L("¿Borrar la ruta «%s»? No se puede deshacer.")):format(r.name)
        if r.shared then text = text .. " " .. ns.L("También dejará de verla la hermandad.") end
        K.Notice(text, ns.L("Borrar"), function() ns.DeleteRoute(r.id) end)
    end)

    -- editor: una barra baja que cuelga por debajo del mapa, para no tapar lo que se dibuja
    -- (con el mapa a pantalla completa no hay sitio debajo y se queda en el borde de abajo)
    local e = K.Panel("KbOficiosRouteBar", BAR_W, BAR_H, WorldMapFrame)
    bar, f.editor = e, e
    e:SetFrameStrata(WorldMapFrame:GetFrameStrata() or "HIGH")
    e:SetFrameLevel(base + 520)
    e:Hide()
    Movable(e)
    e.name = CreateFrame("EditBox", nil, e, "InputBoxTemplate")
    e.name:SetSize(160, 20)
    e.name:SetPoint("TOPLEFT", 18, -10)
    e.name:SetAutoFocus(false)
    e.name:SetMaxLetters(32)
    e.name:SetScript("OnTextChanged", function(self, user) if user and edit then edit.name = self:GetText() end end)
    e.name:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    e.name:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    Tip(e.name, "Nombre de la ruta")
    e.chips = {}
    for i, kind in ipairs(KINDS) do
        local b = Chip(e, kind, "Clic: marcar para qué profesión es la ruta (puede ser para varias). Si no tocas nada, sale de los nodos que unas y de lo que marques.", function(letter)
            if not edit then return end
            edit.kinds = ToggleKind(ns.RouteKinds(edit), letter)
            Redraw()
        end)
        b:SetPoint("TOPLEFT", 188 + (i - 1) * 25, -9)
        e.chips[i] = b
    end
    e.colors = {}
    for i, hex in ipairs(ns.ROUTE_COLORS) do
        local b = CreateFrame("Button", nil, e)
        b:SetSize(20, 20)
        b:SetPoint("TOPLEFT", 300 + (i - 1) * 23, -10)
        b.sel = b:CreateTexture(nil, "BACKGROUND")
        b.sel:SetAllPoints()
        b.sel:SetColorTexture(1, 1, 1, 1)
        local dark = b:CreateTexture(nil, "BORDER")
        dark:SetPoint("TOPLEFT", 2, -2)
        dark:SetPoint("BOTTOMRIGHT", -2, 2)
        dark:SetColorTexture(0, 0, 0, 1)
        local c = b:CreateTexture(nil, "ARTWORK")
        c:SetPoint("TOPLEFT", 3, -3)
        c:SetPoint("BOTTOMRIGHT", -3, 3)
        c:SetColorTexture(ns.HexColor(hex))
        b.hex = hex
        b:SetScript("OnClick", function() if edit then edit.color = hex; Redraw() end end)
        e.colors[i] = b
    end
    e.closed = CreateFrame("CheckButton", nil, e, "UICheckButtonTemplate")
    e.closed:SetSize(24, 24)
    e.closed:SetPoint("TOPLEFT", 490, -8)
    e.closed:SetScript("OnClick", function(self)
        if not edit then return end
        Remember()
        if self:GetChecked() and #edit.pts >= 3 then ns.CloseLoop() else edit.closed = false end
        Redraw()
    end)
    e.closedText = K.Text(e, 12)
    e.closedText:SetPoint("LEFT", e.closed, "RIGHT", 2, 0)
    e.count = K.Text(e, 12, 0.6, 0.9, 0.6)
    e.count:SetPoint("TOPRIGHT", -14, -14)
    e.help = K.Text(e, 11, 0.8, 0.8, 0.8)
    e.help:SetPoint("TOPLEFT", 14, -94)
    e.help:SetWidth(BAR_W - 28)
    -- qué se encuentra: botón con el menú y, al lado, lo que lleva la ruta
    e.items = K.Button(e, "", 139)
    e.items:SetPoint("TOPLEFT", 12, -36)
    e.items:SetScript("OnClick", function(self) if ns.ShowMenu then ns.ShowMenu(self, ns.RouteItemMenu()) end end)
    e.itemsNone = K.Text(e, 11, 0.6, 0.6, 0.6)
    e.itemsNone:SetPoint("LEFT", e.items, "RIGHT", 10, 0)
    e.itemIcons = {}
    for i = 1, BAR_ICONS do
        local b = CreateFrame("Button", nil, e)
        b:SetSize(22, 22)
        b:SetPoint("TOPLEFT", 158 + (i - 1) * 25, -36)
        b.icon = b:CreateTexture(nil, "ARTWORK")
        b.icon:SetAllPoints()
        b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
        b:SetScript("OnClick", function(self) if self.item then ns.ToggleRouteItem(self.item) end end)
        b:SetScript("OnEnter", function(self)
            if not self.item then return end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:AddLine(ItemName(self.item), 1, 0.82, 0)
            GameTooltip:AddLine(self.joined and ns.L("Sale de los nodos que unes.") or ns.L("Marcado a mano. Clic: quitarlo."), 1, 1, 1, true)
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", function() GameTooltip:Hide() end)
        b:Hide()
        e.itemIcons[i] = b
    end
    -- las dos herramientas
    local function Tool(x, free, body)
        local b = K.Kit.TabButton(e, 24)
        b:SetWidth(108)
        b:SetPoint("BOTTOMLEFT", x, 29)
        b:SetScript("OnClick", function()
            if not edit then return end
            -- «Trazo libre» con la vuelta cerrada: se abre para seguir
            if free and edit.closed then Remember(); edit.closed = false end
            edit.free = free
            Redraw()
        end)
        Tip(b, free and "Trazo libre" or "Unir nodos", body)
        return b
    end
    e.toolNodes = Tool(12, false, "Clic en un nodo: lo une a la ruta. Clic en el primero: cierra la vuelta.\nClic derecho en un punto: lo quita.\nMayús+clic: mete el punto en el tramo más cercano.\nCtrl+clic en un sitio vacío: punto suelto, sin cambiar de herramienta.")
    e.toolFree = Tool(121, true, "Cada clic pone un punto donde quieras: para rodear una montaña o cruzar un puente. Cerca de un nodo, se engancha a él.\nClic derecho: quita el punto o deshace el último.\nLa rueda acerca y aleja el mapa.")
    e.save = Btn(e, 573, 30, 106, function()
        e.name:ClearFocus()
        local _, why = ns.SaveRoute()
        if why then ns.Print(why) end
    end)
    e.cancel = Btn(e, 464, 30, 106, function() ns.CancelRoute() end)
    e.undo = Btn(e, 246, 30, 106, function() ns.RouteUndo() end)
    e.clear = Btn(e, 355, 30, 106, function()
        if not edit or #edit.pts == 0 then return end
        Remember()
        edit.pts, edit.closed = {}, false
        Redraw()
    end)
end

local function PaintList(map)
    local l = panel.list
    local pick = ns.char.routePick[map]
    local cur, isMine = ns.FindRoute(pick)
    if not cur then pick = nil end
    local mine, guild = ns.RoutesOf(map)
    -- fuera las de profesiones apagadas (la que tienes cargada se ve siempre)
    local hidden = 0
    local function Filter(list)
        local out = {}
        for _, r in ipairs(list) do
            if r.id == pick or ns.RouteWanted(r) then out[#out + 1] = r else hidden = hidden + 1 end
        end
        return out
    end
    local anyMine, anyGuild = #mine > 0, #guild > 0
    mine, guild = Filter(mine), Filter(guild)
    local folded = Folded("opts")
    local head = l.opts.head
    head.fold:SetTexture(folded and PLUS or MINUS)
    head.text:SetText(ns.L("Ajustes"))
    -- plegados, un resumen: las profesiones que se están viendo
    local seeing = ""
    for _, k in ipairs(KINDS) do
        if not (ns.char.routeHide or ""):find(k[1], 1, true) then
            seeing = seeing .. "|T" .. ns.PROFS[k[2]].icon .. ":14:14:0:0:64:64:5:59:5:59|t"
        end
    end
    head.right:SetText(folded and (seeing ~= "" and (ns.L("Viendo: %s")):format(seeing) or ns.L("Todo oculto")) or "")
    l.opts.body:SetShown(not folded)
    local optsH = folded and HEAD_H or OPTS_H
    l.opts:SetHeight(optsH)
    for _, cb in ipairs(l.checks) do
        cb:SetChecked(ns.char[cb.key] and true or false)
        cb.label:SetText(ns.L(cb.label.key))
    end
    l.showText:SetText(ns.L("Ver rutas de:"))
    for _, b in ipairs(l.chips) do b:SetOn(not (ns.char.routeHide or ""):find(b.kind, 1, true)) end
    -- a la derecha, hasta 4 iconos de lo que se encuentra (el cuadro del ratón los dice todos)
    local function Right(r, text)
        local items, out = ns.RouteItems(r), ""
        for i = 1, math.min(4, #items) do out = out .. ItemIcon(items[i], 14) end
        if #items > 4 then out = out .. " +" .. (#items - 4) end
        return out .. (out ~= "" and text ~= "" and "  " or "") .. text
    end
    local entries = { { text = ns.L("Automática (la que sugiere el plan)"), color = ns.ROUTE_COLORS[1] } }
    -- cabecera de un apartado: cuántas tiene y, plegado, el nombre de la que llevas cargada
    local function Section(key, text, list, loaded)
        local shut = Folded(key)
        entries[#entries + 1] = { title = true, section = key, text = ("%s (%d)"):format(text, #list),
            right = shut and loaded and cur.name or "" }
        return not shut
    end
    local showMine = Section("mine", ns.L("Mis rutas"), mine, cur and isMine)
    for _, r in ipairs(showMine and mine or {}) do
        entries[#entries + 1] = { id = r.id, text = KindIcons(r) .. r.name, color = r.color, right = Right(r, r.shared and ns.L("compartida") or "") }
    end
    if showMine and not anyMine then entries[#entries + 1] = { title = true, dim = true, text = ns.L("Aún no tienes ninguna en esta zona.") } end
    local showGuild = Section("guild", ns.L("De la hermandad"), guild, cur and not isMine)
    for _, r in ipairs(showGuild and guild or {}) do
        entries[#entries + 1] = { id = r.id, text = KindIcons(r) .. r.name, color = r.color, right = Right(r, (ns.L("de %s")):format(ns.Net.Short(r.author))) }
    end
    if showGuild and not anyGuild then entries[#entries + 1] = { title = true, dim = true, text = ns.L("Nadie ha compartido ninguna de esta zona.") } end
    if hidden > 0 then
        entries[#entries + 1] = { title = true, dim = true, text = hidden == 1 and ns.L("1 ruta oculta por los ajustes de arriba.")
            or (ns.L("%d rutas ocultas por los ajustes de arriba.")):format(hidden) }
    end

    offset = math.max(0, math.min(offset, #entries - ROWS))
    for i, b in ipairs(l.rows) do
        local e = entries[i + offset]
        b.entry = e
        b:SetShown(e ~= nil)
        if e then
            b.text:SetText(e.text)
            b.right:SetText(e.right or "")
            b.fold:SetShown(e.section ~= nil)
            if e.section then b.fold:SetTexture(Folded(e.section) and PLUS or MINUS) end
            -- cabeceras, con banda dorada; las rutas, a rayas suaves
            if e.section then b.band:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 0.16)
            else b.band:SetColorTexture(1, 1, 1, (i + offset) % 2 == 0 and 0.03 or 0) end
            b.swatch:SetShown(not e.title)
            b.sel:SetShown(not e.title and e.id == pick)
            if e.dim then b.text:SetTextColor(0.55, 0.55, 0.55)
            elseif e.title then b.text:SetTextColor(1, 0.82, 0)
            else b.text:SetTextColor(1, 1, 1); b.swatch:SetColorTexture(ns.HexColor(e.color)) end
        end
    end
    l.more:SetText(#entries > ROWS and ns.L("Rueda del ratón: ver más rutas") or "")
    l.create:SetText(ns.L("Crear ruta"))
    l.edit:SetText(isMine and ns.L("Editar") or ns.L("Copiar y editar"))
    l.share:SetText(isMine and cur.shared and ns.L("Dejar de compartir") or ns.L("Compartir"))
    l.share:SetEnabled(isMine and true or false)
    l.del:SetText(ns.L("Borrar"))
    l.del:SetEnabled(isMine and true or false)
    -- el alto justo: con pocas rutas casi no tapa el mapa
    local boxH = math.min(ROWS, #entries) * ROW_H + 2
    l.box:ClearAllPoints()
    l.box:SetPoint("TOPLEFT", 10, -(optsH + 8))
    l.box:SetHeight(boxH)
    panel:SetHeight(34 + optsH + 8 + boxH + (#entries > ROWS and 86 or 70))
end

local function PaintEditor(map)
    local e = panel.editor
    local here = edit.map == map
    if e.name:GetText() ~= edit.name and not (e.name.HasFocus and e.name:HasFocus()) then e.name:SetText(edit.name or "") end
    e.items:SetText(ns.L("Qué se encuentra"))
    local items, joined = ns.RouteItems(edit)
    e.itemsNone:SetText(#items == 0 and ns.L("Nada marcado: une nodos o elígelo en el menú.") or "")
    for i, b in ipairs(e.itemIcons) do
        local id = items[i]
        b.item, b.joined = id, id and joined[id]
        b:SetShown(id ~= nil)
        if id then b.icon:SetTexture(ns.ItemIcon(id)) end
    end
    local kinds = ns.RouteKinds(edit)
    for _, b in ipairs(e.chips) do b:SetOn(kinds:find(b.kind, 1, true) ~= nil) end
    for _, b in ipairs(e.colors) do b.sel:SetShown(b.hex == edit.color) end
    e.closed:SetChecked(edit.closed)
    e.closed:SetEnabled(#edit.pts >= 3)
    e.closedText:SetText(ns.L("Vuelta cerrada"))
    e.count:SetText((ns.L("%d puntos")):format(#edit.pts))
    e.toolNodes:SetLabel(ns.L("Unir nodos"), true)
    e.toolFree:SetLabel(ns.L("Trazo libre"), true)
    e.toolNodes:SetSelected(not edit.free)
    e.toolFree:SetSelected(edit.free)
    if here then
        e.help:SetText(edit.closed and ns.L("Vuelta cerrada: ya puedes guardar. Para añadir más puntos, desmarca «Vuelta cerrada» o pulsa «Trazo libre».")
            or edit.free and ns.L("Cada clic pone un punto. Para mover el mapa, vuelve a «Unir nodos».")
            or ns.L("Haz clic en los nodos o las huellas en orden. Arrastra para mover el mapa."))
    else
        e.help:SetText("|cffff9933" .. (ns.L("Estás dibujando una ruta de %s: vuelve a ese mapa para seguir.")):format(ns.MapName(edit.map)) .. "|r")
    end
    e.save:SetText(ns.L("Guardar"))
    e.cancel:SetText(ns.L("Cancelar"))
    e.undo:SetText(ns.L("Deshacer"))
    e.undo:SetEnabled(#edit.undo > 0)
    e.clear:SetText(ns.L("Vaciar"))
end

-- Solo al aparecer: así se quedan donde las hayas arrastrado
local function Appear(f, on)
    if on and not f:IsShown() then
        f:ClearAllPoints()
        if f == bar then f:SetPoint("TOP", WorldMapFrame.ScrollContainer, "BOTTOM", 0, -12)
        else f:SetPoint("TOPLEFT", routeButton, "TOPRIGHT", 6, 0) end
    end
    f:SetShown(on)
end

local paintedEdit
function ns.PaintRoutes()
    if not (panel and routeButton) then return end
    local map = ns.viewedMap
    -- un continente o el mundo: las rutas son de una zona
    if open and not edit and not CanDraw(map) then open = false end
    Appear(panel, open and not edit)
    Appear(bar, open and edit ~= nil)
    local drawing = open and edit ~= nil and edit.map == map
    tracker:SetShown(drawing)
    if not drawing then catcher:Hide() end
    if not (drawing and edit.free) then ns.RoutePreview() end
    frame:SetShown(drawing and edit.free)
    if frame:IsShown() then
        local r, g, b = ns.HexColor(edit.color)
        for _, t in ipairs(frame.sides) do t:SetColorTexture(r, g, b, 0.9) end
    end
    if not open then return end
    if edit then
        if paintedEdit ~= edit then bar.name:ClearFocus() end
        paintedEdit = edit
        PaintEditor(map)
    else
        panel.head.title:SetText((ns.L("Rutas · %s")):format(ns.MapName(map)))
        PaintList(map)
    end
end

-- Al cambiar de mapa (o repintarlo)
local lastMap
function ns.RoutesMapChanged(map)
    if routeButton then
        routeButton:SetShown(ns.SettingOn("routeButton") and (CanDraw(map) or edit ~= nil))
    end
    if map ~= lastMap then
        lastMap, offset = map, 0
        ns.PlaceRouteButton()
        if autoPreview and autoPreview.map ~= map then autoPreview = nil end
        ns.PaintRoutes()
    end
end

function ns.ToggleRoutes(show)
    if show == nil then show = not open end
    open = show and true or false
    ns.PaintRoutes()
end

-- El botón va en la columna de iconos de la izquierda del mapa, debajo del último que haya (del juego o
-- de otros addons: se mira qué hay puesto, porque cada uno tiene los suyos)
local COL_X, BTN = 2, 32
local function LowestIcon()
    local sc = WorldMapFrame.ScrollContainer
    local left, top, s0 = sc:GetLeft(), sc:GetTop(), sc:GetEffectiveScale()
    if not (left and top and s0 and s0 > 0) then return nil end
    local spots = {}
    local function Look(parent, depth)
        for _, c in ipairs({ parent:GetChildren() }) do
            local forbidden = c.IsForbidden and c:IsForbidden()
            if not forbidden and c ~= routeButton and c ~= panel and c ~= bar and c ~= catcher and c ~= sc and c:IsShown() then
                local w, h, cs = c:GetWidth() or 0, c:GetHeight() or 0, c:GetEffectiveScale() or s0
                w, h = w * cs / s0, h * cs / s0
                local x, y = c:GetCenter()
                if x and y and w >= 16 and w <= 60 and h >= 16 and h <= 60 then
                    x, y = x * cs / s0 - left, top - y * cs / s0
                    if x > -10 and x < 45 and y > 0 then spots[#spots + 1] = { y - h / 2, y + h / 2 } end
                elseif depth < 2 then
                    Look(c, depth + 1)
                end
            end
        end
    end
    Look(WorldMapFrame, 1)
    table.sort(spots, function(a, b) return a[1] < b[1] end)
    -- los que van seguidos desde arriba; el primer hueco donde quepa es el mío
    local y = 2
    for _, sp in ipairs(spots) do
        if sp[1] - y >= BTN + 4 then break end
        y = math.max(y, sp[2] + 4)
    end
    return math.min(y, math.max(2, (sc:GetHeight() or 400) - BTN - 2))
end

function ns.PlaceRouteButton()
    if not routeButton then return end
    local y = ns.Safe("rutas", LowestIcon) or 118
    routeButton:ClearAllPoints()
    routeButton:SetPoint("TOPLEFT", WorldMapFrame.ScrollContainer, "TOPLEFT", COL_X, -y)
    routeButton:SetShown(ns.SettingOn("routeButton") and (CanDraw(ns.viewedMap) or edit ~= nil))
end

function ns.InitRoutes()
    if WorldMapFrame and WorldMapFrame.ScrollContainer and not routeButton and rawget(_G, "Kaballaddon") then
        BuildPanel()
        routeButton = ns.MakeRoundButton(WorldMapFrame, BTN, false)
        routeButton:SetFrameStrata(WorldMapFrame:GetFrameStrata() or "HIGH")
        routeButton:SetFrameLevel((WorldMapFrame.ScrollContainer:GetFrameLevel() or 1) + 500)
        routeButton.icon:SetTexture("Interface\\Icons\\INV_Misc_Map_01")
        routeButton.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        routeButton.badge:Hide()
        routeButton:SetScript("OnClick", function() ns.Safe("rutas", ns.ToggleRoutes) end)
        -- los otros addons ponen sus iconos al abrir el mapa: se mira un poco después
        WorldMapFrame:HookScript("OnShow", function()
            ns.After(0.1, ns.PlaceRouteButton)
            ns.After(1, ns.PlaceRouteButton)
        end)
        Tip(routeButton, "Rutas de recolección", "Clic: carga la automática, una tuya o una de la hermandad, o dibuja la tuya en el mapa.")
        ns.routePanel, ns.routeButton, ns.routeCatcher = panel, routeButton, catcher
        ns.routeTracker, ns.routeFrame = tracker, frame -- (para las pruebas)
    end
    -- al entrar: contar qué rutas tengo, para que me manden las que me faltan (y yo las que falten)
    local tries = 0
    local function Hello()
        tries = tries + 1
        if GuildKey() then ns.SendRouteList()
        elseif tries < 6 then ns.After(20, Hello) end
    end
    ns.After(18 + math.random() * 10, Hello)
end
