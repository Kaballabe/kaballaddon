-- Plan de Oficios: nodos de recolección y la ruta.
-- Cada hierba o veta que recoges queda apuntada (y se comparte con tus amigos y tu hermandad).
-- Con los nodos de tu zona se calcula la vuelta más corta que pasa por todos los que te
-- interesan, y se dibuja en el mapa del mundo y en el minimapa. Se enciende y se apaga en el
-- menú de rastreo del minimapa (la lupa), en el recuadro o con /oficios ruta.
local ADDON, ns = ...

local CELL = 100          -- rejilla para juntar nodos repetidos (1% del mapa)
local MERGE_YARDS = 22    -- dos nodos del mismo tipo a menos de esto son el mismo
local GATHERED_FOR = 10 * 60 -- un nodo recién recogido se salta durante 10 minutos
local MAX_ROUTE = 220

ns.gathered = {}          -- [map] = { [key] = hora }: lo recogido en este layer
ns.route = nil

---------------------------------------------------------------------------
-- Qué es cada nodo
---------------------------------------------------------------------------
function ns.NodeInfo(k)
    local n = ns.NODES[k]
    if n then return n end
    local learned = ns.db and ns.db.nodeSkill[k]
    if learned then
        local name = ns.ItemName(k)
        return { prof = learned.prof, skill = learned.skill or 1, es = name, en = name, learned = true }
    end
    return nil
end

local function MergeRadius(map)
    local w, h = ns.MapYards(map)
    if not w or w == 0 then return 60 end
    return math.min(CELL, MERGE_YARDS / ((w + h) / 2) * 10000)
end

-- Quién soy como recolector (lo que ven los demás en mis nodos)
function ns.MyOrigin() return UnitName("player") or "?" end

-- Añade (o refresca) un nodo. x, y de 0 a 10000. origin: quién lo recogió. prof: 182 hierba, 186 mena.
-- Devuelve true si es nuevo. Los nodos no se borran nunca.
function ns.AddNode(map, k, x, y, t, src, origin, prof)
    if not (map and k and x and y) or x <= 0 or y <= 0 or x >= 10000 or y >= 10000 then return false end
    local info = ns.NodeInfo(k)
    if not info and (prof == 182 or prof == 186) then
        -- un tipo de nodo que aún no conocías (nuevo de Forever): te lo enseña un compañero
        ns.db.nodeSkill[k] = { prof = prof }
        info = ns.NodeInfo(k)
    end
    if not info then return false end
    origin = origin or (src == "yo" and ns.MyOrigin()) or (src == "semilla" and "semilla") or "?"
    if t and origin ~= "semilla" and origin ~= "cmangos" and t <= time() + 7200 and t > (ns.db.origins[origin] or 0) then
        ns.db.origins[origin] = t
    end
    local list = ns.db.nodes[map] or {}
    ns.db.nodes[map] = list
    local r = MergeRadius(map)
    local cx, cy = math.floor(x / CELL), math.floor(y / CELL)
    for dx = -1, 1 do
        for dy = -1, 1 do
            local key = k .. ":" .. (cx + dx) .. ":" .. (cy + dy)
            local n = list[key]
            if n and (n.x - x) ^ 2 + (n.y - y) ^ 2 <= r * r then
                if n.o == "cmangos" and origin ~= "cmangos" then
                    -- un punto posible de la base clásica: alguien lo ha recogido, ya es real
                    n.o, n.s, n.t, n.maybe = origin, src, t or time(), nil
                    return true, n, key
                end
                if t and t > (n.t or 0) then n.t = t end
                return false, n, key
            end
        end
    end
    local key = k .. ":" .. cx .. ":" .. cy
    local n = { k = k, x = math.floor(x), y = math.floor(y), t = t or time(), s = src, o = origin, p = info.prof,
        maybe = origin == "cmangos" or nil }
    list[key] = n
    if n.t > (ns.db.nodeNewest or 0) and n.t <= time() + 600 then ns.db.nodeNewest = n.t end
    return true, n, key
end

-- Cuántos nodos son tuyos, de compañeros y de partida
function ns.NodeOrigins()
    local me = ns.MyOrigin()
    local c, who = { mine = 0, others = 0, seed = 0, gatherers = 0, classic = 0 }, {}
    for _, list in pairs(ns.db.nodes) do
        for _, n in pairs(list) do
            if n.o == "semilla" then c.seed = c.seed + 1
            elseif n.o == "cmangos" then c.classic = c.classic + 1
            elseif n.o == me then c.mine = c.mine + 1
            else c.others = c.others + 1; who[n.o or "?"] = true end
        end
    end
    for _ in pairs(who) do c.gatherers = c.gatherers + 1 end
    return c
end

function ns.NodeCount(map, k)
    local c = 0
    for _, n in pairs(ns.db.nodes[map] or {}) do
        if not k or n.k == k then c = c + 1 end
    end
    return c
end

-- Nodos de versiones anteriores: se les pone origen y profesión
function ns.MigrateNodes()
    ns.db.origins = ns.db.origins or {}
    if ns.db.nodesV == 2 then return end
    for _, list in pairs(ns.db.nodes) do
        for _, n in pairs(list) do
            local info = ns.NodeInfo(n.k)
            n.p = n.p or (info and info.prof)
            n.o = n.o or (n.s == "yo" and ns.MyOrigin()) or (n.s == "semilla" and "semilla") or "?"
            if n.o ~= "semilla" and n.o ~= "cmangos" and (n.t or 0) > (ns.db.origins[n.o] or 0) then ns.db.origins[n.o] = n.t end
        end
    end
    ns.db.nodesV = 2
end

-- Qué nodos se ven (mapa y minimapa): por tipo y por profesión, lo eliges en el menú
function ns.NodeVisible(k)
    local info = ns.NodeInfo(k)
    if not info then return false end
    local c = ns.char
    if info.prof == 182 and c.showHerbNodes == false then return false end
    if info.prof == 186 and c.showMineNodes == false then return false end
    if c.nodesOnlyMine and not ns.profs[info.prof] then return false end
    if c.hiddenNodes and c.hiddenNodes[k] then return false end
    return true
end

-- ¿Lo puedes recoger tú ahora?
function ns.CanGather(k)
    local info = ns.NodeInfo(k)
    local p = info and ns.profs[info.prof]
    return p and p.rank >= (info.skill or 1) or false
end

---------------------------------------------------------------------------
-- Puntos de partida de la base clásica (SeedClassic.lua, CMaNGOS, GPL v3).
-- Se cargan en cada sesión, por tandas, y no se guardan en disco: solo se quedan los que alguien
-- confirma recogiendo allí (entonces pasan a ser nodos normales y se comparten).
---------------------------------------------------------------------------
local function ClassicZone(seed, cont, wx, wy)
    local cands = {}
    for _, z in ipairs(seed.zones) do
        if z[2] == cont and wx >= z[3] and wx <= z[5] and wy >= z[4] and wy <= z[6] then cands[#cands + 1] = z end
    end
    if #cands == 0 then return nil end
    local pick
    if #cands > 1 and C_Map and C_Map.GetMapInfoAtPosition then
        -- en las fronteras, el propio mapa del juego dice de qué zona es el punto
        local c = seed.continents[cont]
        local cx, cy = (c[5] - wy) / (c[5] - c[3]), (c[4] - wx) / (c[4] - c[2])
        local ok, info = pcall(C_Map.GetMapInfoAtPosition, c[1], cx, cy)
        if ok and type(info) == "table" then
            for _, z in ipairs(cands) do
                if z[1] == info.mapID or z[1] == info.parentMapID then pick = z; break end
            end
        end
    end
    if not pick then
        -- si no, la zona en la que el punto queda más hacia dentro
        local best
        for _, z in ipairs(cands) do
            local x, y = (z[6] - wy) / (z[6] - z[4]), (z[5] - wx) / (z[5] - z[3])
            local d = (x - 0.5) ^ 2 + (y - 0.5) ^ 2
            if not best or d < best then best, pick = d, z end
        end
    end
    return pick[1], (pick[6] - wy) / (pick[6] - pick[4]), (pick[5] - wx) / (pick[5] - pick[3])
end
ns.ClassicZone = ClassicZone

-- ¿Es el mapa de un continente? (tipo 2)
function ns.IsContinent(map)
    if not (map and C_Map and C_Map.GetMapInfo) then return false end
    local ok, info = pcall(C_Map.GetMapInfo, map)
    return ok and info and info.mapType == 2 or false
end

ns.classicState = "no"
function ns.LoadClassicSeed(done)
    local seed = ns.CLASSIC_SEED
    if not seed or ns.classicState ~= "no" then return end
    ns.classicState = "cargando"
    local it = seed.points:gmatch("(%w+),(%d),(%w+),(%w+)")
    local added, maps, bad = 0, {}, 0
    -- un punto que falle no para la carga: se cuenta y se sigue
    local function One(k36, c, x36, y36)
        local k, cont = ns.N36(k36), tonumber(c)
        local wx, wy = ns.N36(x36) - 20000, ns.N36(y36) - 20000
        local zone, x, y = ClassicZone(seed, cont, wx, wy)
        local info = ns.NodeInfo(k)
        if zone and info and ns.AddNode(zone, k, x * 10000, y * 10000, seed.time, "cmangos", "cmangos", info.prof) then
            added = added + 1
            maps[zone] = (maps[zone] or 0) + 1
        end
    end
    local function Step()
        local n = 0
        for k36, c, x36, y36 in it do
            local ok, err = pcall(One, k36, c, x36, y36)
            if not ok then
                bad = bad + 1
                if bad <= 3 then ns.Log("base clásica", err) end
            end
            n = n + 1
            if n >= 1500 then ns.After(0.05, Step); return end
        end
        ns.classicState = "cargado"
        ns.classicAdded = added
        ns.classicZones = maps
        -- lo justo para revisar desde fuera del juego si la carga fue bien (no guarda los puntos)
        ns.db.classicDiag = { v = ns.VERSION, t = time(), added = added, bad = bad, zones = maps }
        local here = ns.PlayerZone()
        if here and maps[here] then ns.NodesChanged(here) end
        ns.RequestMapRedraw()
        ns.RequestRefresh(0.5)
        if done then done(added) end
    end
    Step()
end

-- Al salir: los puntos posibles no se guardan (se vuelven a cargar al entrar)
ns.On("PLAYER_LOGOUT", function()
    if not ns.db then return end
    for _, list in pairs(ns.db.nodes) do
        for key, n in pairs(list) do
            if n.o == "cmangos" then list[key] = nil end
        end
    end
end)

-- Los nodos que trae el addon de partida
function ns.LoadSeedNodes()
    local seed = ns.SEED
    if not seed or not seed.nodes or ns.db.seedNodes == seed.time then return end
    ns.db.origins = ns.db.origins or {}
    for block in seed.nodes:gmatch("[^|]+") do
        local map, body = block:match("^(%d+):(.*)$")
        map = tonumber(map)
        for k36, x36, y36 in (body or ""):gmatch("(%w+),(%w+),(%w+)") do
            ns.AddNode(map, ns.N36(k36), ns.N36(x36), ns.N36(y36), seed.time - ns.DAY, "semilla")
        end
    end
    ns.db.seedNodes = seed.time
end

---------------------------------------------------------------------------
-- Apuntar lo que recoges
---------------------------------------------------------------------------
local gatherNames -- nombre del hechizo -> profesión
local function GatherProf(spellID)
    if type(spellID) ~= "number" or ns.IsSecret(spellID) then return nil end
    if ns.GATHER_SPELLS[spellID] then return ns.GATHER_SPELLS[spellID] end
    if not gatherNames then
        gatherNames = {}
        for id, prof in pairs(ns.GATHER_SPELLS) do
            local name = C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(id)
                or (GetSpellInfo and GetSpellInfo(id))
            if type(name) == "string" then gatherNames[name] = prof end
        end
    end
    local name = C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(spellID)
        or (GetSpellInfo and GetSpellInfo(spellID))
    return type(name) == "string" and gatherNames[name] or nil
end

local pending
local function Mark(prof, target)
    local map = ns.PlayerZone()
    local x, y = ns.PlayerXY(map)
    pending = { prof = prof, at = GetTime(), map = map, x = x, y = y,
        name = (type(target) == "string" and not ns.IsSecret(target)) and target or (pending and pending.name) }
end

ns.On("UNIT_SPELLCAST_SENT", function(unit, target, _, spellID)
    if unit ~= "player" then return end
    local prof = GatherProf(spellID)
    if prof then Mark(prof, target) end
end)
ns.On("UNIT_SPELLCAST_SUCCEEDED", function(unit, _, spellID)
    if unit ~= "player" then return end
    local prof = GatherProf(spellID)
    if prof then
        local name = pending and pending.name
        Mark(prof, name)
    end
end)

local function NodeKeyFromLoot(prof)
    if not (GetNumLootItems and GetLootSlotLink) then return nil end
    local unknown
    for slot = 1, (GetNumLootItems() or 0) do
        local ok, link = pcall(GetLootSlotLink, slot)
        local id = ok and ns.ItemIDFromLink(link)
        if id then
            local info = ns.NODES[id]
            if info and info.prof == prof then return id end
            local sec = ns.SECONDARY_LOOT[id]
            if type(sec) == "number" then unknown = unknown or sec
            elseif not sec and not info and not unknown then unknown = id end
        end
    end
    if unknown and not ns.NODES[unknown] then
        -- un nodo que no está en la lista (nuevo de Forever): se aprende
        ns.db.nodeSkill[unknown] = ns.db.nodeSkill[unknown] or { prof = prof }
    end
    return unknown
end

ns.On("LOOT_OPENED", function()
    if not pending or GetTime() - pending.at > 8 or not pending.x then return end
    local p = pending
    pending = nil
    local k = NodeKeyFromLoot(p.prof)
    if not k then return end
    if p.name then
        ns.db.nodeNames = ns.db.nodeNames or {}
        ns.db.nodeNames[p.name] = k
    end
    local isNew, n, key = ns.AddNode(p.map, k, p.x * 10000, p.y * 10000, time(), "yo", ns.MyOrigin(), p.prof)
    if n then
        n.t = time()
        ns.gathered[p.map] = ns.gathered[p.map] or {}
        ns.gathered[p.map][key] = time()
        -- para el ritmo (nodos por hora) de la zona
        if ns.RateGather then ns.RateGather(p.map, k, p.prof) end
        if ns.Net and ns.db.share then ns.Net.ShareNode(p.map, n) end
    end
    if isNew then ns.NodesChanged(p.map) else ns.RequestMapRedraw() end
end)

-- La habilidad que pide un nodo nuevo, leída de su descripción ("Requiere ... 125")
local function LearnFromTooltip(tt)
    if not (ns.db and ns.db.nodeNames) then return end
    local okU, unit = pcall(tt.GetUnit, tt)
    if okU and unit then return end
    local first = _G[tt:GetName() .. "TextLeft1"]
    local okN, name = pcall(first.GetText, first)
    if not okN or type(name) ~= "string" or ns.IsSecret(name) then return end
    local k = ns.db.nodeNames[name]
    local learned = k and ns.db.nodeSkill[k]
    if not learned then return end
    for i = 2, math.min(tt:NumLines() or 0, 6) do
        local line = _G[tt:GetName() .. "TextLeft" .. i]
        local ok, text = pcall(line.GetText, line)
        if ok and type(text) == "string" and not ns.IsSecret(text) then
            local num = text:match("(%d+)")
            local lower = text:lower()
            if num and (lower:find("herbor") or lower:find("botánica") or lower:find("miner") or lower:find("herbal")
                or lower:find("mining")) then
                learned.skill = tonumber(num)
                return
            end
        end
    end
end

---------------------------------------------------------------------------
-- La ruta: la vuelta más corta por los nodos que te interesan de tu zona
---------------------------------------------------------------------------
local function Dist(a, b) return math.sqrt((a.px - b.px) ^ 2 + (a.py - b.py) ^ 2) end

-- Largo de una vuelta cerrada
local function TourLength(order)
    local len, n = 0, #order
    for i = 1, n do len = len + Dist(order[i], order[i % n + 1]) end
    return len
end

-- 2-opt: deshace los cruces (invierte tramos mientras acorte la vuelta)
local function TwoOpt(order)
    local n = #order
    if n < 4 then return order end
    local improved, passes = true, 0
    while improved and passes < 8 do
        improved, passes = false, passes + 1
        for i = 1, n - 2 do
            for j = i + 2, n do
                local a, b = order[i], order[i + 1]
                local c, d = order[j], order[j % n + 1]
                if d ~= a then
                    local delta = Dist(a, c) + Dist(b, d) - Dist(a, b) - Dist(c, d)
                    if delta < -0.01 then
                        local lo, hi = i + 1, j
                        while lo < hi do
                            order[lo], order[hi] = order[hi], order[lo]
                            lo, hi = lo + 1, hi - 1
                        end
                        improved = true
                    end
                end
            end
        end
    end
    return order
end

-- Or-opt: mueve tramos de 1 a 3 nodos a donde queden mejor (arregla los zigzags que el 2-opt no ve)
local function OrOpt(order)
    local n = #order
    if n < 5 then return order end
    local improved, passes = true, 0
    while improved and passes < 4 do
        improved, passes = false, passes + 1
        for len = 1, 3 do
            local i = 1
            while i <= n do
                local n2 = #order
                if len >= n2 - 2 then break end
                -- tramo order[i .. i+len-1] (con vuelta)
                local idx = {}
                for k = 0, len - 1 do idx[#idx + 1] = (i - 1 + k) % n2 + 1 end
                local first, last = order[idx[1]], order[idx[len]]
                local prev, nxt = order[(idx[1] - 2) % n2 + 1], order[idx[len] % n2 + 1]
                local gain = Dist(prev, first) + Dist(last, nxt) - Dist(prev, nxt)
                if gain > 0.01 then
                    -- quitarlo y buscar el mejor hueco (en un sentido u otro)
                    local seg = {}
                    for k = 1, len do seg[k] = order[idx[k]] end
                    local rest = {}
                    local skip = {}
                    for k = 1, len do skip[idx[k]] = true end
                    for k = 1, n2 do if not skip[k] then rest[#rest + 1] = order[k] end end
                    local bestJ, bestCost, bestRev
                    for j = 1, #rest do
                        local a, b = rest[j], rest[j % #rest + 1]
                        local base = Dist(a, b)
                        local c1 = Dist(a, first) + Dist(last, b) - base
                        local c2 = Dist(a, last) + Dist(first, b) - base
                        if not bestCost or c1 < bestCost then bestJ, bestCost, bestRev = j, c1, false end
                        if c2 < bestCost then bestJ, bestCost, bestRev = j, c2, true end
                    end
                    if bestCost and bestCost < gain - 0.01 then
                        local out = {}
                        for j = 1, #rest do
                            out[#out + 1] = rest[j]
                            if j == bestJ then
                                if bestRev then for k = len, 1, -1 do out[#out + 1] = seg[k] end
                                else for k = 1, len do out[#out + 1] = seg[k] end end
                            end
                        end
                        for k = 1, #out do order[k] = out[k] end
                        for k = #out + 1, #order do order[k] = nil end
                        improved = true
                    end
                end
                i = i + 1
            end
        end
    end
    return order
end

-- Vecino más cercano desde "start"
local function Greedy(pts, start)
    local used, order = { [start] = true }, { pts[start] }
    for _ = 2, #pts do
        local last, bestI, bestD = order[#order]
        for i, p in ipairs(pts) do
            if not used[i] then
                local d = Dist(last, p)
                if not bestD or d < bestD then bestI, bestD = i, d end
            end
        end
        used[bestI] = true
        order[#order + 1] = pts[bestI]
    end
    return order
end

-- Fuera de la ruta los nodos (o grupos de 2-3) que obligan a un desvío enorme para lo que valen:
-- p. ej. una veta suelta al otro lado del mapa. El límite depende de lo separados que estén los demás.
local function Prune(order)
    local n = #order
    if n < 6 then return order, 0 end
    local nn = {}
    for i = 1, n do
        local best
        for j = 1, n do
            if i ~= j then
                local d = Dist(order[i], order[j])
                if not best or d < best then best = d end
            end
        end
        nn[i] = best or 0
    end
    table.sort(nn)
    local median = nn[math.floor(n / 2) + 1] or 0
    local limit = math.max(150, median * 5)
    local removed = 0
    for _ = 1, 40 do
        local n2 = #order
        if n2 < 6 then break end
        local worstI, worstLen, worstScore
        for len = 1, 3 do
            for i = 1, n2 do
                local first, last = order[i], order[(i + len - 2) % n2 + 1]
                local prev, nxt = order[(i - 2) % n2 + 1], order[(i + len - 1) % n2 + 1]
                local inner, w = 0, 0
                for k = 0, len - 1 do
                    local p = order[(i - 1 + k) % n2 + 1]
                    w = w + (p.weight or 1)
                    if k > 0 then inner = inner + Dist(order[(i - 2 + k) % n2 + 1], p) end
                end
                local detour = Dist(prev, first) + inner + Dist(last, nxt) - Dist(prev, nxt)
                -- lo que se ahorra por cada punto de "interés" del tramo
                local score = detour / math.max(0.5, w / 2)
                if score > limit * len and (not worstScore or score / len > worstScore) then
                    worstI, worstLen, worstScore = i, len, score / len
                end
            end
        end
        if not worstI then break end
        local skip = {}
        for k = 0, worstLen - 1 do skip[(worstI - 1 + k) % n2 + 1] = true end
        local rest = {}
        for k = 1, n2 do if not skip[k] then rest[#rest + 1] = order[k] end end
        order = rest
        removed = removed + worstLen
    end
    return order, removed
end
ns.RoutePrune = Prune -- (para las pruebas)

-- La ruta automática de una zona, sin tocar la que se está siguiendo
function ns.AutoRoute(map)
    local wanted = ns.WantedNodes and ns.WantedNodes() or {}
    local w, h = ns.MapYards(map)
    w, h = w or 1000, h or 667
    local pts = {}
    local showMaybe = ns.SettingOn("showClassic")
    for key, n in pairs(ns.db.nodes[map] or {}) do
        if wanted[n.k] and (showMaybe or not n.maybe) then
            -- los puntos posibles (aún sin descubrir) valen menos que los que alguien ha visto
            pts[#pts + 1] = { key = key, n = n, px = n.x / 10000 * w, py = n.y / 10000 * h,
                weight = wanted[n.k] * (n.maybe and 0.6 or 1) }
        end
    end
    if #pts > MAX_ROUTE then
        table.sort(pts, function(a, b) return a.weight > b.weight end)
        for i = #pts, MAX_ROUTE + 1, -1 do pts[i] = nil end
    end
    local route = { map = map, order = {}, built = GetTime(), w = w, h = h, skipped = 0, closed = true }
    if #pts == 0 then return route end
    -- empieza en el nodo más cercano a ti
    local x, y = ns.PlayerXY(map)
    local start = 1
    if x then
        local best
        for i, p in ipairs(pts) do
            local d = (p.px - x * w) ^ 2 + (p.py - y * h) ^ 2
            if not best or d < best then best, start = d, i end
        end
    end
    local order = TwoOpt(Greedy(pts, start))
    local removed
    order, removed = Prune(order)
    order = TwoOpt(order)
    if #order <= 120 then order = OrOpt(order) end
    route.order = order
    route.skipped = removed
    route.length = TourLength(order)
    return route
end

-- La ruta que se sigue en tu zona: la que hayas cargado (Rutas.lua) o, si no, la automática
function ns.BuildRoute(map)
    map = map or ns.PlayerZone()
    if not map then ns.route = nil; return end
    ns.route = ns.CustomRoute and ns.CustomRoute(map) or ns.AutoRoute(map)
    ns.RequestMapRedraw()
    return ns.route
end

function ns.IsGathered(map, key)
    local t = ns.gathered[map] and ns.gathered[map][key]
    return t and time() - t < GATHERED_FOR
end

-- Parte de la ruta recogida hace poco (para proponer cambiar de layer)
function ns.RouteEmptyShare()
    local r = ns.route
    if not r or #r.order < 4 then return 0 end
    local done, total = 0, 0
    for _, p in ipairs(r.order) do
        if p.n.k then -- los puntos de paso de una ruta dibujada no se recogen
            total = total + 1
            if ns.IsGathered(r.map, p.key) then done = done + 1 end
        end
    end
    return total >= 4 and done / total or 0
end

-- El siguiente nodo de la ruta desde donde estás
function ns.NextNode()
    local r = ns.route
    if not r or #r.order == 0 then return nil end
    local x, y = ns.PlayerXY(r.map)
    if not x then return r.order[1] end
    local px, py = x * r.w, y * r.h
    local nearest, nd
    for i, p in ipairs(r.order) do
        local d = (p.px - px) ^ 2 + (p.py - py) ^ 2
        if not nd or d < nd then nearest, nd = i, d end
    end
    local n = #r.order
    for step = 0, n - 1 do
        local p = r.order[(nearest - 1 + step) % n + 1]
        local d = math.sqrt((p.px - px) ^ 2 + (p.py - py) ^ 2)
        -- un punto de paso (sin nodo) cuenta como pasado bastante antes: no hay que ir a pisarlo
        if not ns.IsGathered(r.map, p.key) and d > (p.n.k and 12 or 40) then return p end
    end
    return nil
end

function ns.NodePoint(p, map)
    if not p.n.k then
        return { map = map or (ns.route and ns.route.map), x = p.n.x / 100, y = p.n.y / 100, name = p.n.skin and ns.L("Zona de desuello") or ns.L("Punto de paso") }
    end
    local info = ns.NodeInfo(p.n.k)
    return { map = map or (ns.route and ns.route.map), x = p.n.x / 100, y = p.n.y / 100,
        name = info and ns.ItemName(p.n.k, ns.Loc(info)) or ns.L("Nodo") }
end

-- Cuando cambian los nodos de un mapa: se rehace la ruta si es la tuya
local rebuildPending = false
function ns.NodesChanged(map)
    if rebuildPending then return end
    rebuildPending = true
    ns.After(1, function()
        rebuildPending = false
        if not ns.route or ns.route.map == map or map == ns.PlayerZone() then ns.BuildRoute() end
        ns.RequestRefresh()
    end)
end

-- Tras cambiar de layer, los nodos vuelven a estar
function ns.ClearGathered()
    ns.gathered = {}
    ns.RequestMapRedraw()
end

---------------------------------------------------------------------------
-- Cuadro al pasar el ratón por encima de un nodo (mapa grande y minimapa)
---------------------------------------------------------------------------
local TIP_MAX = 5
local function IconOf(k) return ns.ItemIcon(k) end
local function AddNodeLines(tt, hit, first)
    if hit.spot then
        if hit.spot.src == "farm" then return ns.AddFarmLines(tt, hit.spot, first) end
        return ns.AddSkinLines(tt, hit.spot, first)
    end
    local n, map, key = hit.n, hit.map, hit.key
    local info = ns.NodeInfo(n.k)
    if not first then tt:AddLine(" ") end
    local name = info and ns.ItemName(n.k, ns.Loc(info)) or ns.L("Nodo")
    tt:AddLine("|T" .. IconOf(n.k) .. ":16|t " .. name, 1, 0.82, 0)
    local prof = info and ns.PROFS[info.prof]
    if prof then
        local need = info.skill or 1
        local mine = ns.profs and ns.profs[info.prof]
        local txt = (ns.L("Requiere %s %d")):format(ns.Loc(prof), need)
        if mine then
            local ok = mine.rank >= need
            txt = txt .. " " .. (ns.L("(tienes %d)")):format(mine.rank)
            if ok then tt:AddLine(txt, 0.4, 1, 0.4) else tt:AddLine(txt, 1, 0.35, 0.35) end
        else
            tt:AddLine(txt .. " " .. ns.L("(no la tienes)"), 0.65, 0.65, 0.65)
        end
    end
    if n.maybe then
        tt:AddLine(ns.L("Aún no descubierta"), 1, 0.6, 0.15)
        tt:AddLine(ns.L("Punto posible de la base clásica: cuando alguien la recoja aquí, pasa a real."), 0.75, 0.75, 0.75, true)
    elseif n.o == "semilla" then
        tt:AddLine(ns.L("Descubierta: punto de partida del addon"), 0.6, 0.9, 0.6)
    else
        local who = (n.o == ns.MyOrigin()) and ns.L("ti") or ns.Net.Short(n.o or "?")
        tt:AddLine((ns.L("Descubierta por %s · vista %s")):format(who, ns.Ago(n.t)), 0.6, 0.9, 0.6)
    end
    if ns.IsGathered(map, key) then
        tt:AddLine((ns.L("Recogida %s: aún no ha vuelto a salir")):format(ns.Ago(ns.gathered[map][key])), 0.6, 0.6, 0.6)
    end
end

-- hits: lista de { n, map, key, d } ordenada por cercanía al ratón
function ns.NodeTooltip(owner, hits)
    local tt = GameTooltip
    if not tt or #hits == 0 then return end
    tt:SetOwner(owner, "ANCHOR_CURSOR")
    for i = 1, math.min(#hits, TIP_MAX) do AddNodeLines(tt, hits[i], i == 1) end
    if #hits > TIP_MAX then
        tt:AddLine(" ")
        tt:AddLine((ns.L("y %d más aquí (acerca el mapa)")):format(#hits - TIP_MAX), 0.65, 0.65, 0.65)
    end
    if owner == ns.miniFrame and ns.SettingOn("miniRing") and hits[1] and hits[1].n then
        tt:AddLine(ns.L("Si dentro del aro ves el punto del rastreo del juego, la planta o la veta está ahí ahora; si el aro está vacío, ahora no hay nada."), 0.55, 0.8, 1, true)
    end
    tt:Show()
end

-- Mira qué nodos dibujados quedan bajo el ratón y enseña (o quita) el cuadro.
-- Los iconos no cogen el ratón (así no estorban al mapa ni a los clics): se compara la posición.
-- drawn: lista de { x, y, r, n, map, key } en coordenadas del frame "frame"; flipY: y crece hacia arriba
local function HoverCheck(frame, drawn, state, cx, cy)
    local hits = {}
    for i = 1, #drawn do
        local d = drawn[i]
        local dx, dy = d.x - cx, d.y - cy
        local dd = dx * dx + dy * dy
        local r = d.r + 2
        if dd <= r * r then hits[#hits + 1] = { n = d.n, spot = d.spot, map = d.map, key = d.key, d = dd } end
    end
    local tt = GameTooltip
    if #hits == 0 then
        if state.sig and tt and tt:IsOwned(frame) then tt:Hide() end
        state.sig = nil
        return
    end
    -- si otro cuadro (un pin del juego o de otro addon) ya está a la vista, se respeta
    if tt and tt:IsShown() and not tt:IsOwned(frame) then return end
    table.sort(hits, function(a, b) return a.d < b.d end)
    local sig = {}
    for i = 1, math.min(#hits, TIP_MAX) do sig[i] = hits[i].key end
    sig = table.concat(sig, "|") .. "#" .. #hits
    if sig == state.sig and tt:IsShown() then return end
    state.sig = sig
    ns.NodeTooltip(frame, hits)
end
local function HoverOff(frame, state)
    if state.sig and GameTooltip and GameTooltip:IsOwned(frame) then GameTooltip:Hide() end
    state.sig = nil
end

---------------------------------------------------------------------------
-- Dibujo en el mapa del mundo
---------------------------------------------------------------------------
local provider
local redrawPending = false
function ns.RequestMapRedraw()
    if redrawPending then return end
    redrawPending = true
    ns.After(0.2, function()
        redrawPending = false
        if provider and provider:GetMap() and provider:GetMap():IsShown() then provider:RefreshAllData() end
    end)
end

local function Pool(parent, kind)
    local pool = { used = 0, items = {} }
    function pool:Get()
        self.used = self.used + 1
        local it = self.items[self.used]
        if not it then
            if kind == "line" then
                it = parent:CreateLine(nil, "OVERLAY")
            elseif kind == "glow" then
                -- brillo detrás de lo que se busca
                it = parent:CreateTexture(nil, "ARTWORK")
                it:SetTexture("Interface\\Cooldown\\star4")
                it:SetBlendMode("ADD")
                it:SetVertexColor(1, 0.85, 0.2, 0.9)
            elseif kind == "text" then
                it = parent:CreateFontString(nil, "OVERLAY", "GameFontNormalOutline")
            else
                it = parent:CreateTexture(nil, "OVERLAY")
            end
            self.items[self.used] = it
        end
        it:Show()
        return it
    end
    function pool:Reset()
        for i = 1, #self.items do self.items[i]:Hide() end
        self.used = 0
    end
    return pool
end

local function IconFor(k)
    return ns.ItemIcon(k)
end

-- Cómo se dibuja un nodo:
--   menas: pepita propia con transparencia (Media\ore_*.tga), sin el cuadro negro del icono del objeto
--   hierbas: el icono del objeto recortado en círculo
--   en el minimapa, modo "anillo" (por defecto): un aro con el centro vacío, para que se vea debajo el
--   punto amarillo del rastreo del juego (y su cuadro al pasar el ratón)
local CIRCLE_MASK = "Interface\\CharacterFrame\\TempPortraitAlphaMask"
local HERB_TINT = { 0.55, 0.95, 0.45 }
local function SetMask(tex, on)
    if on then
        if not tex.kbMask and tex.GetParent and tex:GetParent().CreateMaskTexture then
            local ok, m = pcall(tex:GetParent().CreateMaskTexture, tex:GetParent())
            if ok and m then
                pcall(m.SetTexture, m, CIRCLE_MASK, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
                m:SetAllPoints(tex)
                tex.kbMask = m
            end
        end
        if tex.kbMask and not tex.kbMasked and tex.AddMaskTexture then
            tex.kbMasked = pcall(tex.AddMaskTexture, tex, tex.kbMask)
        end
    elseif tex.kbMasked and tex.RemoveMaskTexture then
        pcall(tex.RemoveMaskTexture, tex, tex.kbMask)
        tex.kbMasked = false
    end
end

-- Para los demás iconos (huellas, búsqueda): sin máscara ni recorte
function ns.PlainIcon(tex)
    SetMask(tex, false)
    tex:SetTexCoord(0, 1, 0, 1)
    tex:SetVertexColor(1, 1, 1)
end

-- Devuelve el factor de tamaño (los dibujos propios tienen margen transparente)
local MAYBE_TINT = { ore = { 1, 0.65, 0.3 }, herb = { 0.6, 1, 0.5 } }
function ns.ApplyNodeIcon(tex, k, ring, maybe)
    local info = ns.NodeInfo(k)
    local ore = info and info.prof == 186
    local key = ore and (ns.ORE_ICON[k] or "generic")
    tex:SetVertexColor(1, 1, 1)
    if ring and maybe then
        -- punto posible (nadie lo ha recogido aún): solo un aro discontinuo, sin tapar nada
        SetMask(tex, false)
        tex:SetTexCoord(0, 1, 0, 1)
        tex:SetTexture(ns.MEDIA .. "ring_maybe")
        local c = ore and MAYBE_TINT.ore or MAYBE_TINT.herb
        tex:SetVertexColor(c[1], c[2], c[3])
        return 1.2
    end
    if ring then
        SetMask(tex, false)
        tex:SetTexCoord(0, 1, 0, 1)
        if ore then
            tex:SetTexture(ns.MEDIA .. "ring_" .. key)
        else
            tex:SetTexture(ns.MEDIA .. "ring_herb")
            tex:SetVertexColor(HERB_TINT[1], HERB_TINT[2], HERB_TINT[3])
        end
        return 1.35
    end
    if ore then
        SetMask(tex, false)
        tex:SetTexCoord(0, 1, 0, 1)
        tex:SetTexture(ns.MEDIA .. "ore_" .. key)
        return 1.25
    end
    tex:SetTexture(IconFor(k))
    tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    SetMask(tex, true)
    return 1
end

-- Lo que se ve en cada sitio ("map" o "mini"):
--   all: todo (también los puntos posibles de la base clásica, si no los has apagado)
--   found: solo los descubiertos (recogidos por alguien)
--   gather: solo lo que puedes recoger ya
--   wanted: solo lo que te interesa ahora (lo que sigue la ruta)
--   none: nada
ns.VIEWS = { "all", "found", "gather", "wanted", "none" }
function ns.NodeView(where)
    if not ns.char.showNodes then return "none" end
    local v = where == "mini" and ns.char.viewMini or ns.char.viewMap
    return v or "all"
end

function ns.NodeShown(n, view, wanted, key, map)
    if view == "none" or not ns.NodeVisible(n.k) then return false end
    if n.maybe and (view ~= "all" or not ns.SettingOn("showClassic")) then return false end
    if view == "gather" and not ns.CanGather(n.k) then return false end
    if view == "wanted" and not (wanted and wanted[n.k]) then return false end
    if ns.char.hideGathered and key and ns.IsGathered(map, key) then return false end
    return true
end

local function SetupWorldMap()
    if provider or not (WorldMapFrame and WorldMapFrame.AddDataProvider and MapCanvasDataProviderMixin) then
        return
    end
    provider = CreateFromMixins(MapCanvasDataProviderMixin)
    function provider:OnAdded(map)
        MapCanvasDataProviderMixin.OnAdded(self, map)
        local canvas = map:GetCanvas()
        self.overlay = CreateFrame("Frame", nil, canvas)
        self.overlay:SetAllPoints(canvas)
        self.overlay:EnableMouse(false)
        self.icons = Pool(self.overlay, "tex")
        self.lines = Pool(self.overlay, "line")
        self.glows = Pool(self.overlay, "glow")
        self.texts = Pool(self.overlay, "text")
        self.drawn, self.hover = {}, {}
        ns.mapOverlay, ns.mapDrawn = self.overlay, self.drawn -- (para dibujar rutas: Rutas.lua)
        self:PlaceOverlay()
        -- el cuadro al pasar el ratón: se mira la posición del ratón (los iconos no cogen el ratón)
        local acc = 0
        self.overlay:SetScript("OnUpdate", function(f, dt)
            acc = acc + dt
            if acc < 0.05 then return end
            acc = 0
            local m = self:GetMap()
            local over = m and m.ScrollContainer and m.ScrollContainer:IsMouseOver()
            if not over or #self.drawn == 0 then HoverOff(f, self.hover); return end
            local left, top, sc = f:GetLeft(), f:GetTop(), f:GetEffectiveScale()
            if not (left and top and sc and sc > 0) then return end
            local x, y = GetCursorPosition()
            ns.Safe("cuadro mapa", HoverCheck, f, self.drawn, self.hover, x / sc - left, top - y / sc)
        end)
        self.overlay:SetScript("OnHide", function(f) HoverOff(f, self.hover) end)
    end
    -- Encima de la capa de "zonas exploradas" del mapa (si no, en una zona ya explorada del todo
    -- -Elwynn, Páramos de Poniente...- esa capa tapa los iconos) y justo debajo de los puntos de interés.
    function provider:PlaceOverlay()
        if not self.overlay then return end
        local map = self:GetMap()
        local canvas = map:GetCanvas()
        local level = canvas:GetFrameLevel() + 3
        local mgr = map.GetPinFrameLevelsManager and map:GetPinFrameLevelsManager()
        if mgr and mgr.GetValidFrameLevel then
            local ok, l = pcall(mgr.GetValidFrameLevel, mgr, "PIN_FRAME_LEVEL_MAP_EXPLORATION")
            if ok and type(l) == "number" then level = math.max(level, l + 1) end
            ok, l = pcall(mgr.GetValidFrameLevel, mgr, "PIN_FRAME_LEVEL_AREA_POI")
            if ok and type(l) == "number" then level = math.max(level, l - 1) end
        else
            level = canvas:GetFrameLevel() + 100
        end
        if self.overlay:GetFrameLevel() ~= level then self.overlay:SetFrameLevel(level) end
        ns.mapOverlayLevel = level
    end
    function provider:RemoveAllData()
        if self.icons then self.icons:Reset(); self.lines:Reset(); self.glows:Reset(); self.texts:Reset() end
        if self.drawn then wipe(self.drawn) end
    end
    function provider:OnCanvasScaleChanged() self:RefreshAllData() end
    function provider:RefreshAllData()
        self:RemoveAllData()
        if not (ns.char and self.overlay) then return end
        self:PlaceOverlay()
        local map = self:GetMap()
        local mapID = map:GetMapID()
        ns.viewedMap = mapID
        if ns.RoutesMapChanged then ns.Safe("rutas", ns.RoutesMapChanged, mapID) end
        local canvas = map:GetCanvas()
        local W, H = canvas:GetWidth(), canvas:GetHeight()
        local scale = (map.GetCanvasScale and map:GetCanvasScale()) or 1
        local size = 13 / math.max(scale, 0.05)
        local wanted = ns.WantedNodes and ns.WantedNodes() or {}
        local S = ns.search
        local glows = self.glows
        local function Glow(px, py, s)
            local g = glows:Get()
            g:SetSize(s * 2.2, s * 2.2)
            g:ClearAllPoints()
            g:SetPoint("CENTER", self.overlay, "TOPLEFT", px, -py)
        end
        local view = ns.NodeView("map")
        local draft = ns.RouteDraft and ns.RouteDraft(mapID)
        -- dibujando una ruta hay que ver los nodos para poder unirlos
        if draft and view == "none" then view = "found" end
        if view ~= "none" or (S and S.kind == "node") then
            for key, n in pairs(ns.db.nodes[mapID] or {}) do
                local hit = ns.SearchMatchNode(n)
                if hit or ns.NodeShown(n, view, wanted, key, mapID) then
                    local tex = self.icons:Get()
                    local f = ns.ApplyNodeIcon(tex, n.k, false)
                    local can = ns.CanGather(n.k)
                    local s = (can and not n.maybe) and size or size * 0.8
                    if hit then s = size * 1.5 end
                    s = s * (ns.char.iconScale or 1)
                    tex:SetSize(s * f, s * f)
                    tex:ClearAllPoints()
                    local px, py = n.x / 10000 * W, n.y / 10000 * H
                    tex:SetPoint("CENTER", self.overlay, "TOPLEFT", px, -py)
                    self.drawn[#self.drawn + 1] = { x = px, y = py, r = s / 2, n = n, map = mapID, key = key }
                    local done = ns.IsGathered(mapID, key)
                    -- en color: lo que te interesa; apagado: lo que no puedes recoger o recogiste hace poco
                    tex:SetDesaturated(not hit and (done or not can))
                    local a = done and 0.35 or ((wanted[n.k] and 1 or (can and 0.8 or 0.6)) * (n.maybe and 0.6 or 1))
                    if S then a = hit and 1 or a * 0.3 end
                    tex:SetAlpha(a)
                    if hit then Glow(px, py, s) end
                end
            end
        end
        -- sitios con bichos para despellejar (huella), más grandes cuantos más bichos.
        -- Si se busca un cuero o un bicho: solo los que lo dan, remarcados.
        local spots, R
        local skinSearch = ns.SearchIsSkin()
        if skinSearch then spots = ns.SearchSpotsFor(mapID) else spots, R = ns.SkinSpotsFor(mapID) end
        for i, sp in ipairs(spots or {}) do
            local tex = self.icons:Get()
            ns.PlainIcon(tex)
            tex:SetTexture(skinSearch and S.icon or ns.SKIN_ICON)
            local fits = skinSearch or ns.SkinMobFits(sp.e, R)
            local s = size * (0.85 + math.min(0.6, sp.n / 25)) * (fits and 1 or 0.75)
            if skinSearch then s = s * 1.3 end
            tex:SetSize(s, s)
            tex:ClearAllPoints()
            local px, py = sp.x / 10000 * W, sp.y / 10000 * H
            tex:SetPoint("CENTER", self.overlay, "TOPLEFT", px, -py)
            tex:SetDesaturated(not fits)
            local a = fits and 0.9 or 0.5
            if S and not skinSearch then a = a * 0.3 end
            tex:SetAlpha(skinSearch and 1 or a)
            if skinSearch then Glow(px, py, s) end
            self.drawn[#self.drawn + 1] = { x = px, y = py, r = s / 2, spot = sp, map = mapID, key = "s" .. i }
        end
        -- en el mapa de un continente: cuántos sitios hay en cada zona
        if S and ns.IsContinent(mapID) then
            for _, z in ipairs(ns.SearchZones()) do
                local ok, x0, x1, y0, y1 = pcall(C_Map.GetMapRectOnMap, z.map, mapID)
                if ok and x0 and x1 and y0 and y1 then
                    local px, py = (x0 + x1) / 2 * W, (y0 + y1) / 2 * H
                    local s = size * 1.6
                    local tex = self.icons:Get()
                    ns.PlainIcon(tex)
                    tex:SetTexture(S.icon or ns.SKIN_ICON)
                    tex:SetSize(s, s)
                    tex:SetDesaturated(false)
                    tex:SetAlpha(1)
                    tex:ClearAllPoints()
                    tex:SetPoint("CENTER", self.overlay, "TOPLEFT", px, -py)
                    Glow(px, py, s)
                    local t = self.texts:Get()
                    t:SetText(tostring(z.count))
                    t:SetTextColor(1, 0.9, 0.3)
                    if t.SetScale then pcall(t.SetScale, t, 1 / math.max(scale, 0.05)) end
                    t:ClearAllPoints()
                    t:SetPoint("TOP", tex, "BOTTOM", 0, -1)
                end
            end
        end
        -- la ruta: la que se está dibujando, la de tu zona o la que hayas cargado para el mapa que miras
        local r = draft or (ns.route and ns.route.map == mapID and ns.route) or (ns.ViewedRoute and ns.ViewedRoute(mapID))
        if (draft or ns.char.routeMap) and r and #r.order >= 2 then
            local thick = 2.5 / math.max(scale, 0.05)
            local cr, cg, cb = 1, 0.82, 0
            if r.color then cr, cg, cb = ns.HexColor(r.color) end
            for i = 1, r.closed and #r.order or #r.order - 1 do
                local a, b = r.order[i], r.order[i % #r.order + 1]
                local x0, y0, x1, y1 = ns.TrimSegment(a.n.x / 10000 * W, a.n.y / 10000 * H, b.n.x / 10000 * W, b.n.y / 10000 * H,
                    a.n.k and size * 0.55 or 0, b.n.k and size * 0.55 or 0)
                if x0 then
                    local line = self.lines:Get()
                    line:SetThickness(thick)
                    line:SetColorTexture(cr, cg, cb, r.color and 0.9 or 0.75)
                    line:SetStartPoint("TOPLEFT", self.overlay, x0, -y0)
                    line:SetEndPoint("TOPLEFT", self.overlay, x1, -y1)
                end
            end
        end
        if draft then
            -- los puntos de la ruta que se está dibujando: un aro en cada uno (el primero, más grande)
            local cr, cg, cb = ns.HexColor(draft.color)
            for i, p in ipairs(draft.order) do
                local tex = self.icons:Get()
                ns.PlainIcon(tex)
                tex:SetTexture(ns.MEDIA .. "ring_herb")
                tex:SetVertexColor(cr, cg, cb)
                tex:SetDesaturated(false)
                tex:SetAlpha(1)
                local s = size * (i == 1 and 2.2 or 1.5)
                tex:SetSize(s, s)
                tex:ClearAllPoints()
                tex:SetPoint("CENTER", self.overlay, "TOPLEFT", p.n.x / 10000 * W, -p.n.y / 10000 * H)
            end
        end
    end
    WorldMapFrame:AddDataProvider(provider)
end

---------------------------------------------------------------------------
-- Dibujo en el minimapa
---------------------------------------------------------------------------
-- Diámetro del minimapa en yardas según el zoom (los valores de siempre del juego)
local OUTDOOR = { [0] = 466 + 2 / 3, 400, 333 + 1 / 3, 266 + 2 / 3, 200, 133 + 1 / 3 }
local INDOOR = { [0] = 300, 240, 180, 120, 80, 50 }

local mini, miniIcons, miniLines, miniGlows
local worldPos = setmetatable({}, { __mode = "k" }) -- caché que no se guarda en disco
local function WorldOf(map, n)
    local c = worldPos[n]
    if not c then
        local a, b = ns.MapToWorld(map, n.x / 10000, n.y / 10000)
        c = { a or false, b or false }
        worldPos[n] = c
    end
    return c[1], c[2]
end

-- Acorta un segmento ra por el principio y rb por el final (nil si no queda nada)
function ns.TrimSegment(x0, y0, x1, y1, ra, rb)
    local dx, dy = x1 - x0, y1 - y0
    local len = math.sqrt(dx * dx + dy * dy)
    if len <= ra + rb + 1 then return nil end
    dx, dy = dx / len, dy / len
    return x0 + dx * ra, y0 + dy * ra, x1 - dx * rb, y1 - dy * rb
end

-- Recorta el segmento (x0,y0)-(x1,y1) al círculo de radio R. nil si queda fuera.
local function Clip(x0, y0, x1, y1, R)
    local dx, dy = x1 - x0, y1 - y0
    local a = dx * dx + dy * dy
    if a == 0 then return nil end
    local b = 2 * (x0 * dx + y0 * dy)
    local c = x0 * x0 + y0 * y0 - R * R
    local disc = b * b - 4 * a * c
    if disc <= 0 then return nil end
    local s = math.sqrt(disc)
    local t0, t1 = (-b - s) / (2 * a), (-b + s) / (2 * a)
    t0, t1 = math.max(t0, 0), math.min(t1, 1)
    if t0 >= t1 then return nil end
    return x0 + dx * t0, y0 + dy * t0, x0 + dx * t1, y0 + dy * t1
end

local miniDrawn, miniHover = {}, {}
local miniRadius = {} -- [nodo] = radio dibujado: la ruta se para en el borde del anillo
ns.miniDrawn = miniDrawn -- (para las pruebas)
local function UpdateMinimap()
    miniIcons:Reset()
    miniLines:Reset()
    miniGlows:Reset()
    wipe(miniDrawn)
    wipe(miniRadius)
    if not (ns.char and (ns.char.showNodes or ns.char.routeMini or ns.SettingOn("showSkin") or ns.search)) then return end
    if ns.char.miniHidden then return end
    local map = ns.PlayerZone()
    if not map then return end
    local pa, pb = ns.PlayerWorld()
    if not pa then return end
    local zoom = Minimap:GetZoom() or 0
    local indoors = IsIndoors and IsIndoors()
    local radius = ((indoors and INDOOR or OUTDOOR)[zoom] or 466) / 2
    local half = Minimap:GetWidth() / 2
    local rotate = GetCVar and GetCVar("rotateMinimap") == "1"
    local sin, cos = 0, 1
    if rotate and GetPlayerFacing then
        local f = GetPlayerFacing() or 0
        sin, cos = math.sin(f), math.cos(f)
    end
    local function ToPixels(n)
        local a, b = WorldOf(map, n)
        if not a then return nil end
        local xd, yd = pb - b, pa - a
        if rotate then xd, yd = xd * cos - yd * sin, xd * sin + yd * cos end
        return xd / radius * half, -yd / radius * half
    end
    local wanted = ns.WantedNodes and ns.WantedNodes() or {}
    local nextNode = ns.NextNode()
    local S = ns.search
    local function Glow(x, y, s)
        local g = miniGlows:Get()
        g:SetSize(s * 2.2, s * 2.2)
        g:ClearAllPoints()
        g:SetPoint("CENTER", Minimap, "CENTER", x, y)
    end
    local view = ns.NodeView("mini")
    local ring = ns.SettingOn("miniRing")
    if view ~= "none" or (S and S.kind == "node") then
        for key, n in pairs(ns.db.nodes[map] or {}) do
            local hit = ns.SearchMatchNode(n)
            if hit or ns.NodeShown(n, view, wanted, key, map) then
                local x, y = ToPixels(n)
                if x and x * x + y * y <= (half - 5) ^ 2 then
                    local tex = miniIcons:Get()
                    local f = ns.ApplyNodeIcon(tex, n.k, ring, n.maybe)
                    local can = ns.CanGather(n.k)
                    local big = (nextNode and nextNode.key == key) or hit
                    local s = big and 16 or (can and 11 or 9)
                    s = s * (ns.char.iconScale or 1)
                    tex:SetSize(s * f, s * f)
                    tex:ClearAllPoints()
                    tex:SetPoint("CENTER", Minimap, "CENTER", x, y)
                    miniRadius[key] = s * f / 2
                    miniDrawn[#miniDrawn + 1] = { x = x, y = -y, r = s / 2, n = n, map = map, key = key }
                    local done = ns.IsGathered(map, key)
                    tex:SetDesaturated(not hit and (done or not can))
                    local a = done and 0.35 or ((can and 0.9 or 0.6) * (n.maybe and 0.65 or 1))
                    if S then a = hit and 1 or a * 0.35 end
                    tex:SetAlpha(a)
                    if hit then Glow(x, y, s) end
                end
            end
        end
    end
    local spots, R
    local skinSearch = ns.SearchIsSkin()
    if skinSearch then spots = ns.SearchSpotsFor(map) else spots, R = ns.SkinSpotsFor(map) end
    for i, sp in ipairs(spots or {}) do
        local x, y = ToPixels(sp)
        if x and x * x + y * y <= (half - 5) ^ 2 then
            local tex = miniIcons:Get()
            ns.PlainIcon(tex)
            tex:SetTexture(skinSearch and S.icon or ns.SKIN_ICON)
            local fits = skinSearch or ns.SkinMobFits(sp.e, R)
            local s = skinSearch and 15 or (fits and 12 or 9)
            tex:SetSize(s, s)
            tex:ClearAllPoints()
            tex:SetPoint("CENTER", Minimap, "CENTER", x, y)
            tex:SetDesaturated(not fits)
            tex:SetAlpha(skinSearch and 1 or ((fits and 0.85 or 0.5) * (S and 0.35 or 1)))
            if skinSearch then Glow(x, y, s) end
            miniDrawn[#miniDrawn + 1] = { x = x, y = -y, r = s / 2, spot = sp, map = map, key = "s" .. i }
        end
    end
    local r = ns.route
    if ns.char.routeMini and r and r.map == map and #r.order >= 2 then
        local R = half - 4
        local cr, cg, cb = 1, 0.82, 0
        if r.color then cr, cg, cb = ns.HexColor(r.color) end
        for i = 1, r.closed and #r.order or #r.order - 1 do
            local A, B = r.order[i], r.order[i % #r.order + 1]
            local x0, y0 = ToPixels(A.n)
            local x1, y1 = ToPixels(B.n)
            if x0 and x1 then
                -- la línea no entra en el anillo: así el punto amarillo del juego se ve limpio
                x0, y0, x1, y1 = ns.TrimSegment(x0, y0, x1, y1, A.n.k and (miniRadius[A.key] or 4) + 1 or 0,
                    B.n.k and (miniRadius[B.key] or 4) + 1 or 0)
            end
            if x0 and x1 then
                local cx0, cy0, cx1, cy1 = Clip(x0, y0, x1, y1, R)
                if cx0 then
                    local line = miniLines:Get()
                    line:SetThickness(2)
                    line:SetColorTexture(cr, cg, cb, r.color and 0.85 or 0.7)
                    line:SetStartPoint("CENTER", Minimap, cx0, cy0)
                    line:SetEndPoint("CENTER", Minimap, cx1, cy1)
                end
            end
        end
    end
end

local function SetupMinimap()
    if mini or not Minimap then return end
    mini = CreateFrame("Frame", nil, Minimap)
    mini:SetAllPoints(Minimap)
    mini:SetFrameLevel(Minimap:GetFrameLevel() + 5)
    ns.miniFrame = mini
    miniIcons = Pool(mini, "tex")
    miniLines = Pool(mini, "line")
    miniGlows = Pool(mini, "glow")
    ns.miniPools = { icons = miniIcons, lines = miniLines } -- (para las pruebas)
    local acc, hacc, failed = 0, 0, false
    mini:SetScript("OnUpdate", function(self, dt)
        acc, hacc = acc + dt, hacc + dt
        if hacc >= 0.05 then
            hacc = 0
            if #miniDrawn > 0 and Minimap:IsMouseOver() then
                local cx, cy = Minimap:GetCenter()
                local sc = Minimap:GetEffectiveScale()
                if cx and sc and sc > 0 then
                    local x, y = GetCursorPosition()
                    -- en el minimapa la y de los iconos se guarda hacia abajo, como en el mapa grande
                    ns.Safe("cuadro minimapa", HoverCheck, self, miniDrawn, miniHover, x / sc - cx, cy - y / sc)
                end
            else
                HoverOff(self, miniHover)
            end
        end
        if acc < 0.1 or failed then return end
        acc = 0
        local ok, err = pcall(UpdateMinimap)
        if not ok then
            failed = true
            ns.Log("minimapa", err)
            ns.Print(ns.L("el dibujo del minimapa se ha parado por un error (queda apuntado en /oficios informe)."))
        end
    end)
end

---------------------------------------------------------------------------
-- Interruptores en el menú de rastreo del minimapa
---------------------------------------------------------------------------
ns.trackingHook = "no"

-- hierbas y menas se ven si no se han apagado (nil = sí)
local DEFAULT_ON = { showHerbNodes = true, showMineNodes = true, showClassic = true, showSkin = true, mapSearch = true,
    miniRing = true, filterButtons = true, routeButton = true, skillChance = true }
function ns.SettingOn(key)
    local v = ns.char[key]
    if v == nil then return DEFAULT_ON[key] or false end
    return v
end

function ns.ToggleSetting(key)
    ns.char[key] = not ns.SettingOn(key)
    if key == "routeMap" or key == "routeMini" then
        if ns.char[key] and (not ns.route or ns.route.map ~= ns.PlayerZone()) then ns.BuildRoute() end
    end
    ns.RequestMapRedraw()
    ns.RequestRefresh(0.1)
end

local ENTRIES = {
    { key = "showNodes", text = "Plan: nodos de recolección" },
    { key = "showHerbNodes", text = "Plan: hierbas", default = true },
    { key = "showMineNodes", text = "Plan: menas", default = true },
    { key = "nodesOnlyMine", text = "Plan: solo de mis profesiones" },
    { key = "showClassic", text = "Plan: puntos posibles (base clásica)" },
    { key = "showSkin", text = "Plan: zonas de desuello" },
    { key = "routeMap", text = "Plan: ruta en el mapa" },
    { key = "routeMini", text = "Plan: ruta en el minimapa" },
}

local function SetupTrackingMenu()
    -- Menú moderno
    if Menu and Menu.ModifyMenu then
        local ok = pcall(Menu.ModifyMenu, "MENU_MINIMAP_TRACKING", function(_, root)
            root:CreateDivider()
            root:CreateTitle(ns.L("Plan de Oficios"))
            for _, e in ipairs(ENTRIES) do
                root:CreateCheckbox(ns.L(e.text), function() return ns.SettingOn(e.key) end, function() ns.ToggleSetting(e.key) end)
            end
        end)
        if ok then ns.trackingHook = ns.L("menú moderno") end
    end
    -- Menú clásico
    if rawget(_G, "MiniMapTrackingDropDown_Initialize") and UIDropDownMenu_AddButton then
        hooksecurefunc("MiniMapTrackingDropDown_Initialize", function(_, level)
            if (level or 1) ~= 1 then return end
            local sep = UIDropDownMenu_CreateInfo()
            sep.text, sep.isTitle, sep.notCheckable = ns.L("Plan de Oficios"), true, true
            UIDropDownMenu_AddButton(sep, 1)
            for _, e in ipairs(ENTRIES) do
                local info = UIDropDownMenu_CreateInfo()
                info.text = ns.L(e.text)
                info.isNotRadio, info.keepShownOnClick = true, true
                info.checked = function() return ns.SettingOn(e.key) end
                info.func = function() ns.ToggleSetting(e.key) end
                UIDropDownMenu_AddButton(info, 1)
            end
        end)
        ns.trackingHook = (ns.trackingHook ~= "no" and (ns.trackingHook .. " + ") or "") .. ns.L("menú clásico")
    end
end

---------------------------------------------------------------------------
-- Arranque
---------------------------------------------------------------------------
function ns.InitNodes()
    ns.MigrateNodes()
    ns.LoadSeedNodes()
    ns.After(1, function() ns.LoadClassicSeed() end)
    ns.After(1.5, function() if ns.LoadSkinSeed then ns.LoadSkinSeed() end end)
    ns.After(2, function() if ns.LoadFarmSeed then ns.LoadFarmSeed() end end)
    ns.Safe("mapa", SetupWorldMap)
    ns.Safe("minimapa", SetupMinimap)
    ns.Safe("rastreo", SetupTrackingMenu)
    if ns.InitSearch then ns.InitSearch() end
    if ns.InitRoutes then ns.Safe("rutas", ns.InitRoutes) end
    if ns.InitFilter then ns.Safe("filtro", ns.InitFilter) end
    if GameTooltip and GameTooltip.HookScript then
        GameTooltip:HookScript("OnShow", function(tt) ns.Safe("descripción", LearnFromTooltip, tt) end)
    end
    ns.After(3, function() ns.BuildRoute() end)
end

ns.On("ZONE_CHANGED_NEW_AREA", function() ns.After(2, function() ns.BuildRoute() end) end)
ns.On("PLAYER_ENTERING_WORLD", function() ns.After(4, function() if ns.char then ns.BuildRoute() end end) end)
