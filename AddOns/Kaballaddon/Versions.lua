-- Kaballaddon: control de versiones.
-- Al entrar, cada uno manda por la hermandad qué versión tiene del núcleo y de cada módulo.
-- Si alguien tiene una más nueva (o un módulo que tú no tienes), te avisa una vez por sesión.
local ADDON, K = ...

local V = {}
K.Versions = V

local ONLINE = 35 * 60          -- se cuenta como conectado si le oímos hace menos de esto
local SHOW = 14 * K.DAY         -- en la lista, la gente vista en los últimos 14 días
local FORGET = 60 * K.DAY       -- se olvida a quien no se ve en 60 días

K.newer = {}                    -- [módulo] = { v = versión, from = remitente }
local told = {}                 -- avisos ya dados en esta sesión

local function MyList()
    local parts = {}
    for _, m in ipairs(K.Modules()) do
        if m.version then parts[#parts + 1] = m.key .. "=" .. m.version end
    end
    return table.concat(parts, ",")
end

local function ParseList(list)
    local v = {}
    for key, ver in tostring(list or ""):gmatch("([%w_]+)=([%w%.%-]+)") do v[key:lower()] = ver end
    return v
end

local function Pretty(key)
    local m = K.Module(key)
    if m then return m.title end
    return (key:gsub("^%l", string.upper))
end
V.Pretty = Pretty

-- La versión más alta conocida de un módulo (la mía o la de cualquiera)
function V.Latest(key)
    local m = K.Module(key)
    local best = m and m.version
    for _, p in pairs(K.db.peers) do
        local v = p.v and p.v[key]
        if v and (not best or K.CompareVersions(v, best) > 0) then best = v end
    end
    return best
end

local function Check(sender, p)
    for key, ver in pairs(p.v) do
        local m = K.Module(key)
        if m and m.version and K.CompareVersions(ver, m.version) > 0 then
            local cur = K.newer[key]
            if not cur or K.CompareVersions(ver, cur.v) > 0 then K.newer[key] = { v = ver, from = sender } end
            local tag = key .. "=" .. ver
            if not told[tag] then
                told[tag] = true
                K.Print((K.L("Hay una versión nueva de %s: %s (tú tienes %s). La tiene %s. Descárgala en /kb versiones (enlace para copiar)."))
                    :format(m.title, ver, m.version, K.Short(sender)))
            end
        elseif not m then
            local tag = "falta:" .. key
            if not told[tag] then
                told[tag] = true
                K.newer[key] = { v = ver, from = sender, missing = true }
                K.Print((K.L("%s tiene el módulo %s (%s), que tú no tienes.")):format(K.Short(sender), Pretty(key), ver))
            end
        end
    end
    if K.UpdateBadge then K.UpdateBadge() end
end

local function Hello(kind)
    K.Comm.Send("k", kind, { K.nonce, MyList() })
end

local function OnHello(kind, sender, nonce, list)
    if nonce == K.nonce then
        -- mi propio saludo de vuelta: así sé cómo llega mi nombre
        K.selfSender = sender
        K.db.peers[sender] = nil
        return
    end
    if K.IsMe(sender) then return end
    local p = K.db.peers[sender] or {}
    K.db.peers[sender] = p
    p.seen, p.nonce, p.v = time(), nonce, ParseList(list)
    if kind == "H" then
        -- contesto por la hermandad, con un poco de espera para no contestar todos a la vez
        K.After(0.5 + math.random() * 2.5, function() Hello("h") end)
    end
    Check(sender, p)
    if K.RefreshMain then K.RefreshMain() end
end

K.Comm.Register("k", "H", function(sender, ...) OnHello("H", sender, ...) end)
K.Comm.Register("k", "h", function(sender, ...) OnHello("h", sender, ...) end)

local lastAsk = 0
function V.Ask(force)
    local now = GetTime()
    if now - lastAsk < (force and 10 or 60) then return end
    lastAsk = now
    Hello("H")
end

function V.Counts()
    local online, seen, now = 0, 0, time()
    for _, p in pairs(K.db.peers) do
        local age = now - (p.seen or 0)
        if age <= ONLINE then online = online + 1 end
        if age <= SHOW then seen = seen + 1 end
    end
    return online, seen
end

-- Filas para la pestaña Versiones: gente con Kaballaddon y gente que solo tiene un addon antiguo
function V.Rows()
    local rows, now, byShort = {}, time(), {}
    for name, p in pairs(K.db.peers) do
        if now - (p.seen or 0) <= SHOW then
            rows[#rows + 1] = { name = name, seen = p.seen, v = p.v, online = now - (p.seen or 0) <= ONLINE }
            byShort[K.Short(name)] = true
            byShort[name] = true
        end
    end
    -- versiones antiguas que conoce cada módulo (por ejemplo, Plan de Oficios 3.x sin Kaballaddon)
    for _, m in ipairs(K.Modules()) do
        if m.peers then
            local list = K.Safe("versiones " .. m.key, m.peers) or {}
            for name, info in pairs(list) do
                if not byShort[name] and not byShort[K.Short(name)] and now - (info.seen or 0) <= SHOW then
                    rows[#rows + 1] = { name = name, seen = info.seen, legacy = info.title or m.title, legacyV = info.v,
                        online = now - (info.seen or 0) <= ONLINE }
                    byShort[name] = true
                end
            end
        end
    end
    table.sort(rows, function(a, b) return tostring(a.name) < tostring(b.name) end)
    return rows
end

function V.Init()
    local now = time()
    for name, p in pairs(K.db.peers) do
        if now - (p.seen or 0) > FORGET then K.db.peers[name] = nil end
    end
    K.After(10, function() V.Ask(true) end)
    local function Every()
        V.Ask(false)
        K.After(30 * 60, Every)
    end
    K.After(30 * 60, Every)
end
