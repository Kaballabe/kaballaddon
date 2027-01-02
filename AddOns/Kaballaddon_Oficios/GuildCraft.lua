-- Plan de Oficios: qué piezas de equipo sabe fabricar cada uno de la hermandad.
-- Cada uno cuenta por la hermandad las recetas de equipo que sabe (las que ha visto al abrir la ventana
-- de su profesión). Se guarda con la fecha, así que cuentan también los que no están conectados.
-- Lo usa Plan de Equipo para decirte «te lo hace Fulano».
local ADDON, ns = ...
local Net = ns.Net

local SEP = "\t"
local MAX_PAYLOAD = 230
local FORGET = 60 * 86400     -- a quien no se oye en 60 días, se le olvida
local RESHARE = 10 * 60       -- como mucho, cada 10 minutos (salvo que cambien mis recetas)

---------------------------------------------------------------------------
-- Lo que sé hacer yo: { [línea] = { rank, items = { id, ... } } }
---------------------------------------------------------------------------
function ns.MyGearCrafts()
    local out = {}
    if not (ns.char and ns.char.recipes) then return out end
    local d = ns.CraftData()
    for line, p in pairs(ns.profs or {}) do
        local meta = ns.PROFS[line]
        local book = ns.char.recipes[line]
        if meta and meta.kind == "craft" and book and next(book) then
            local items, seen = {}, {}
            for _, rec in ipairs(d.byLine[line] or {}) do
                if rec.p and not seen[rec.p] and ns.IsGearItem(rec.p) and ns.KnowsRecipe(line, rec) then
                    seen[rec.p] = true
                    items[#items + 1] = rec.p
                end
            end
            table.sort(items)
            out[line] = { rank = p.rank or 0, items = items }
        end
    end
    return out
end

local function Signature(mine)
    local parts = {}
    for line, e in pairs(mine) do parts[#parts + 1] = line .. ":" .. table.concat(e.items, ",") end
    table.sort(parts)
    return table.concat(parts, "|")
end

---------------------------------------------------------------------------
-- Enviar: RL (qué profesiones tengo) y R (una profesión, en trozos)
--   RL  sello  línea,línea...
--   R   sello  línea  habilidad  id,id,id...
-- El sello cambia cuando cambian mis recetas: quien lo recibe empieza esa profesión de cero.
---------------------------------------------------------------------------
local lastShare, lastSig = 0, nil

function ns.ShareGearCrafts(force)
    if not (ns.db and Net and Net.Guild) then return end
    if not (IsInGuild and IsInGuild()) then return end
    local mine = ns.MyGearCrafts()
    local sig = Signature(mine)
    local now = time()
    if not force and sig == lastSig and now - lastShare < RESHARE then return end
    if sig ~= lastSig then ns.db.gearStamp = now end
    lastShare, lastSig = now, sig
    local stamp = ns.B36(ns.db.gearStamp or now)
    local lines = {}
    for line in pairs(mine) do lines[#lines + 1] = ns.B36(line) end
    table.sort(lines)
    Net.Guild(table.concat({ "RL", stamp, table.concat(lines, ",") }, SEP))
    for line, e in pairs(mine) do
        local head = table.concat({ "R", stamp, ns.B36(line), ns.B36(e.rank) }, SEP) .. SEP
        local buf, len = {}, #head
        local function Flush(always)
            if #buf == 0 and not always then return end
            Net.Guild(head .. table.concat(buf, ","))
            buf, len = {}, #head
        end
        for _, id in ipairs(e.items) do
            local part = ns.B36(id)
            if len + #part + 1 > MAX_PAYLOAD then Flush() end
            buf[#buf + 1] = part
            len = len + #part + 1
        end
        Flush(true) -- aunque no sepa nada de equipo: así se sabe la habilidad
    end
end

-- Cuando se leen las recetas al abrir la ventana de una profesión
local sharePending = false
function ns.GearCraftsChanged()
    if sharePending then return end
    sharePending = true
    ns.After(8, function()
        sharePending = false
        local sig = Signature(ns.MyGearCrafts())
        if sig ~= lastSig then ns.ShareGearCrafts(true) end
    end)
end

---------------------------------------------------------------------------
-- Recibir (solo por la hermandad)
---------------------------------------------------------------------------
local index -- [objeto] = { { who, line, rank } } — se rehace cuando llega algo

local function Entry(sender)
    local g = ns.db.guildCrafts
    local e = g[sender]
    if not e then
        e = { profs = {} }
        g[sender] = e
    end
    e.t = time()
    return e
end

Net.handlers.RL = function(sender, stamp36, body)
    if Net.channel ~= "GUILD" then return end
    local e = Entry(sender)
    local keep = {}
    for l36 in (body or ""):gmatch("%w+") do
        local line = ns.N36(l36)
        if line then keep[line] = true end
    end
    for line in pairs(e.profs) do
        if not keep[line] then e.profs[line] = nil end
    end
    index = nil
end

-- «R» lo usan dos mensajes: las recetas (sello, línea, habilidad, ids) y el ritmo por hora de Rates.lua
-- (id, «mapa:línea:minutos:...»). Ya los mandan así las versiones repartidas, así que no se cambia el envío:
-- se distinguen por los dos puntos, que una línea de profesión en base 36 nunca lleva.
Net.handlers.R = function(sender, stamp36, line36, rank36, body)
    if line36 and line36:find(":", 1, true) then return ns.RateReceive(sender, stamp36, line36) end
    if Net.channel ~= "GUILD" then return end
    local line, stamp = ns.N36(line36 or ""), ns.N36(stamp36 or "")
    if not (line and stamp) then return end
    local e = Entry(sender)
    local p = e.profs[line]
    if not p or p.stamp ~= stamp then
        p = { stamp = stamp, items = {} }
        e.profs[line] = p
    end
    p.rank = ns.N36(rank36 or "0") or 0
    for id36 in (body or ""):gmatch("%w+") do
        local id = ns.N36(id36)
        if id then p.items[id] = true end
    end
    index = nil
    if ns.OnGuildCrafts then ns.OnGuildCrafts() end
end

---------------------------------------------------------------------------
-- Quién está conectado: la lista de la hermandad (y, si no, a quién hemos oído hace poco)
---------------------------------------------------------------------------
local roster, rosterAt = {}, 0
local function Roster()
    if GetTime() - rosterAt < 30 then return roster end
    rosterAt = GetTime()
    roster = {}
    local num = rawget(_G, "GetNumGuildMembers")
    local info = rawget(_G, "GetGuildRosterInfo")
    if num and info then
        local ok, n = pcall(num)
        for i = 1, (ok and tonumber(n) or 0) do
            local okI, name, _, _, _, _, _, _, _, online = pcall(info, i)
            if okI and type(name) == "string" then roster[Net.Short(name)] = online and true or false end
        end
    end
    return roster
end

local function Online(who)
    local r = Roster()
    local short = Net.Short(who)
    if r[short] ~= nil then return r[short] end
    if r[(short:match("^(%S+)") or short)] ~= nil then return r[short:match("^(%S+)")] end
    local p = ns.db.peers[who]
    return p and time() - (p.seen or 0) < 15 * 60 or false
end

local function Index()
    if index then return index end
    index = {}
    local now = time()
    for who, e in pairs(ns.db.guildCrafts or {}) do
        if now - (e.t or 0) > FORGET then
            ns.db.guildCrafts[who] = nil
        else
            for line, p in pairs(e.profs or {}) do
                for id in pairs(p.items or {}) do
                    index[id] = index[id] or {}
                    table.insert(index[id], { who = who, line = line, rank = p.rank or 0, t = e.t })
                end
            end
        end
    end
    return index
end

-- Quién de la hermandad sabe hacer un objeto: { { name, who, online, seen, line, prof } }, conectados primero
function ns.GuildCrafters(id)
    local list = Index()[id]
    if not list then return nil end
    local out = {}
    for _, c in ipairs(list) do
        local short = Net.Short(c.who)
        out[#out + 1] = { name = short:match("^(%S+)") or short, who = c.who, online = Online(c.who),
            seen = c.t, line = c.line, prof = ns.ProfName(c.line), rank = c.rank }
    end
    table.sort(out, function(a, b)
        if a.online ~= b.online then return a.online end
        return (a.seen or 0) > (b.seen or 0)
    end)
    return out
end

-- Para Plan de Equipo: piezas de equipo que sabe hacer alguien de la hermandad.
-- accept(objeto, hueco) opcional. { { item, line, prof, crafters = {...} } }
function ns.GuildGear(accept)
    local out = {}
    for id in pairs(Index()) do
        local loc = ns.IsGearItem(id)
        if loc and (not accept or accept(id, loc)) then
            local crafters = ns.GuildCrafters(id)
            if crafters and crafters[1] then
                out[#out + 1] = { item = id, line = crafters[1].line, prof = crafters[1].prof, crafters = crafters }
            end
        end
    end
    return out
end

-- Cuántos de la hermandad han contado sus recetas (para el estado)
function ns.GuildCraftCount()
    local n = 0
    for _ in pairs(ns.db and ns.db.guildCrafts or {}) do n = n + 1 end
    return n
end

---------------------------------------------------------------------------
-- Cuándo se cuenta: al entrar (después del saludo), cuando entra alguien de la hermandad y cuando
-- cambian mis recetas.
---------------------------------------------------------------------------
local helloH = Net.handlers.H
Net.handlers.H = function(sender, ...)
    helloH(sender, ...)
    if Net.channel == "GUILD" then
        ns.After(3 + math.random() * 8, function() ns.ShareGearCrafts(false) end)
    end
end

local init = Net.Init
function Net.Init(...)
    init(...)
    ns.After(25, function() ns.ShareGearCrafts(true) end)
end
