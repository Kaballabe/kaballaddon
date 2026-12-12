-- Plan de Oficios: cuántos nodos se recogen POR HORA en cada zona.
--
-- En cada zona, de cada planta o mineral solo hay unos pocos nodos vivos a la vez (los demás puntos
-- esperan a que alguien recoja uno), y el juego no le dice al addon cuántos hay. Así que se mide:
-- mientras recoges en una zona, se cuentan los minutos y lo que recoges de cada tipo. Eso ya incluye
-- cuántos nodos hay vivos, lo que tardan en volver a salir, la competencia y lo larga que es la ruta.
-- Lo de cada uno se comparte con la hermandad (mensaje «R»). Mientras no hay datos, se estima por los
-- puntos conocidos donde puede salir ese nodo en la zona. Lo viejo pesa menos (la mitad cada 14 días).
local ADDON, ns = ...

local HALF_LIFE = 14 * 86400     -- lo medido hace 14 días cuenta la mitad
local IDLE = 15 * 60             -- sin recoger nada en 15 min, se deja de contar el tiempo...
local IDLE_PLAN = 40 * 60        -- ...o en 40 si el plan te tiene en esa zona (plantas escasas: el
                                 -- rato que pasas buscando sin encontrar también cuenta)
local TICK = 20                  -- cada cuánto se suma el tiempo
local PRIOR_H = 0.5              -- la estimación pesa como media hora medida
-- Estimación sin datos: los nodos vivos se reparten entre todos los puntos de la zona, así que se
-- calcula para la zona entera (todos los nodos que puedes recoger) con un tope realista, y a cada
-- tipo le toca su parte según cuántos puntos tiene. 11 puntos de Gromsanguina entre 150 de la zona
-- dan poco; 33 de Invernalia entre 100, bastante más.
local PRIOR_PER_POINT = 0.3      -- nodos por hora por cada punto conocido de la zona...
local PRIOR_ZONE_CAP = 35        -- ...como mucho, en total por zona y profesión
local SHARE_EVERY = 30 * 60
local MIN_SHARE_MIN = 3          -- no se comparten zonas con menos de 3 minutos medidos
local NET_MAX_AGE = 60 * 86400

ns.RATE = { HALF_LIFE = HALF_LIFE, IDLE = IDLE, IDLE_PLAN = IDLE_PLAN, PRIOR_H = PRIOR_H }

-- Nodos por hora estimados para la zona entera, con P puntos conocidos (de lo que puedes recoger)
function ns.RatePrior(points)
    return math.min(PRIOR_ZONE_CAP, PRIOR_PER_POINT * (points or 0))
end

local function Fade(dt) return 0.5 ^ (math.max(0, dt) / HALF_LIFE) end

-- ns.db.rates[mapa][línea] = { m = minutos recogiendo, at = hora, k = { [nodo] = recogidos } } (lo mío)
-- ns.db.rateNet[quién] = { id, at, z = { [mapa] = { [línea] = { m, k } } } } (lo de cada compañero)
local function DB()
    ns.db.rates = ns.db.rates or {}
    ns.db.rateNet = ns.db.rateNet or {}
    return ns.db.rates
end

-- Lo viejo pesa menos: se rebaja al leerlo
local function Decay(e, now)
    now = now or time()
    local dt = now - (e.at or now)
    if dt > 60 then
        local f = Fade(dt)
        e.m = (e.m or 0) * f
        for k, n in pairs(e.k) do e.k[k] = n * f end
        e.at = now
    end
end

local function Entry(map, line, create)
    local r = DB()
    local zm = r[map]
    if not zm then
        if not create then return nil end
        zm = {}
        r[map] = zm
    end
    local e = zm[line]
    if not e and create then
        e = { m = 0, at = time(), k = {} }
        zm[line] = e
    end
    if e then
        e.k = e.k or {}
        Decay(e)
    end
    return e
end

---------------------------------------------------------------------------
-- Medir
---------------------------------------------------------------------------
local sessions = {} -- [línea] = { map, last }: estás recogiendo de esa profesión en esa zona
ns.rateSessions = sessions

-- Al recoger un nodo (Nodes.lua)
function ns.RateGather(map, key, line)
    if not (map and key and line and ns.db) then return end
    local e = Entry(map, line, true)
    e.k[key] = (e.k[key] or 0) + 1
    sessions[line] = { map = map, last = GetTime() }
end

-- El tiempo en grifo, muerto o fuera de la zona no cuenta
local function Away()
    if UnitOnTaxi and UnitOnTaxi("player") then return true end
    if UnitIsDeadOrGhost and UnitIsDeadOrGhost("player") then return true end
    return false
end

local lastTick
function ns.RateTick()
    local now = GetTime()
    local dt = lastTick and math.min(now - lastTick, TICK * 2) or 0
    lastTick = now
    if dt <= 0 or not ns.db then return end
    local here = ns.PlayerZone()
    for line, s in pairs(sessions) do
        local idle = IDLE
        if ns.PlanZoneFor and ns.PlanZoneFor(line) == s.map then idle = IDLE_PLAN end
        if s.map ~= here or now - s.last > idle then
            sessions[line] = nil
        elseif not Away() then
            local e = Entry(s.map, line, true)
            e.m = e.m + dt / 60
        end
    end
end

---------------------------------------------------------------------------
-- Consultar
---------------------------------------------------------------------------
-- Minutos medidos y recogidos de un nodo en una zona (tuyo + hermandad, con lo viejo rebajado)
local function Measured(map, key, line)
    local mins, n = 0, 0
    local e = Entry(map, line)
    if e then
        mins = mins + (e.m or 0)
        n = n + (e.k[key] or 0)
    end
    local now = time()
    for _, p in pairs(ns.db.rateNet or {}) do
        local z = p.z and p.z[map]
        local x = z and z[line]
        if x then
            local f = Fade(now - (p.at or now))
            mins = mins + (x.m or 0) * f
            n = n + ((x.k and x.k[key]) or 0) * f
        end
    end
    return mins, n
end

-- Nodos de ese tipo que se recogen por hora en la zona. prior = la estimación (nodos por hora) para
-- cuando no hay datos; lo medido la va sustituyendo (pesa como PRIOR_H horas).
-- Devuelve: ritmo, horas medidas (0 = solo estimación).
function ns.NodeRate(map, key, line, prior)
    local mins, n = Measured(map, key, line)
    local hours = mins / 60
    return (n + (prior or 0) * PRIOR_H) / (hours + PRIOR_H), hours
end

-- Horas medidas de una profesión en una zona (tuyas y de la hermandad)
function ns.RateHours(map, line)
    local mins = 0
    local e = Entry(map, line)
    if e then mins = mins + (e.m or 0) end
    local now = time()
    for _, p in pairs(ns.db.rateNet or {}) do
        local x = p.z and p.z[map] and p.z[map][line]
        if x then mins = mins + (x.m or 0) * Fade(now - (p.at or now)) end
    end
    return mins / 60
end

-- Para /oficios informe: zonas medidas por ti, tus horas y de cuántos compañeros hay datos
function ns.RateSummary()
    local zones, mins, peers = 0, 0, 0
    for _, zm in pairs(DB()) do
        local any = false
        for _, e in pairs(zm) do
            Decay(e)
            if (e.m or 0) > 0 then mins = mins + e.m; any = true end
        end
        if any then zones = zones + 1 end
    end
    for _ in pairs(ns.db.rateNet or {}) do peers = peers + 1 end
    return zones, mins / 60, peers
end

---------------------------------------------------------------------------
-- Compartir con la hermandad: «R», id, entradas «mapa:línea:minutos:nodo=décimas,nodo=décimas»
-- (base 36). Las versiones viejas no conocen «R» y lo ignoran.
---------------------------------------------------------------------------
local SEP = "\t"
local MAX_PAYLOAD = 220

function ns.RateShare()
    if not (ns.db and ns.db.share and ns.Net and ns.Net.Broadcast) then return 0 end
    local id = ns.B36(time())
    local head = "R" .. SEP .. id .. SEP
    local buf, len, sent = {}, #head, 0
    local function Flush()
        if #buf == 0 then return end
        ns.Net.Broadcast(head .. table.concat(buf, ";"))
        sent = sent + 1
        buf, len = {}, #head
    end
    for map, zm in pairs(DB()) do
        for line, e in pairs(zm) do
            Decay(e)
            if (e.m or 0) >= MIN_SHARE_MIN then
                local ks = {}
                for k, n in pairs(e.k) do
                    local tenths = math.floor(n * 10 + 0.5)
                    if tenths > 0 then ks[#ks + 1] = ns.B36(k) .. "=" .. ns.B36(tenths) end
                end
                local part = table.concat({ ns.B36(map), ns.B36(line), ns.B36(math.floor(e.m + 0.5)), table.concat(ks, ",") }, ":")
                if #part <= MAX_PAYLOAD - #head then
                    if len + #part + 1 > MAX_PAYLOAD then Flush() end
                    buf[#buf + 1] = part
                    len = len + #part + 1
                end
            end
        end
    end
    Flush()
    return sent
end

-- Lo que llega de un compañero: sustituye lo suyo anterior (un envío nuevo = un id nuevo)
function ns.RateReceive(sender, id, body)
    if not (ns.db and sender and id and body) then return end
    DB()
    local p = ns.db.rateNet[sender]
    if not p or p.id ~= id then
        p = { id = id, at = time(), z = {} }
        ns.db.rateNet[sender] = p
    end
    for part in (body .. ";"):gmatch("(.-);") do
        local map36, line36, m36, ks = part:match("^([%w]+):([%w]+):([%w]+):(.*)$")
        local map, line, m = map36 and ns.N36(map36), line36 and ns.N36(line36), m36 and ns.N36(m36)
        if map and line and m and m > 0 and m < 100000 then
            local x = { m = m, k = {} }
            for k36, n36 in ks:gmatch("([%w]+)=([%w]+)") do
                local k, n = ns.N36(k36), ns.N36(n36)
                if k and n then x.k[k] = n / 10 end
            end
            p.z[map] = p.z[map] or {}
            p.z[map][line] = x
        end
    end
end

local function Prune()
    local now = time()
    for who, p in pairs(ns.db.rateNet or {}) do
        if now - (p.at or 0) > NET_MAX_AGE then ns.db.rateNet[who] = nil end
    end
end

local started
local function Start()
    if started or not ns.db then return end
    started = true
    DB()
    Prune()
    if ns.Net and ns.Net.handlers then
        ns.Net.handlers.R = function(sender, id, body) ns.RateReceive(sender, id, body) end
    end
    if C_Timer and C_Timer.NewTicker then C_Timer.NewTicker(TICK, function() ns.Safe("ritmo", ns.RateTick) end) end
    local function Every()
        ns.Safe("ritmo compartir", ns.RateShare)
        ns.After(SHARE_EVERY, Every)
    end
    ns.After(90, Every)
end

ns.On("PLAYER_LOGIN", function() ns.After(5, Start) end)
ns.On("PLAYER_ENTERING_WORLD", function() ns.After(6, Start) end)
