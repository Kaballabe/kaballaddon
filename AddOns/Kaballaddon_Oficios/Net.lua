-- Plan de Oficios: compartir con tus amigos y tu hermandad.
-- Los addons se hablan con mensajes invisibles (no salen en el chat). Solo con quien
-- tenga Plan de Oficios: tu hermandad y tus amigos conectados.
-- Se comparte: precios de los escaneos, nodos recogidos, en qué zona estás (para el
-- cambio de layer) y las peticiones de cambio de layer.
local ADDON, ns = ...

local Net = {}
ns.Net = Net

local PREFIX = "PlanOficios"
local SEP = "\t"
local RATE = 0.35            -- segundos entre mensajes propios
local MAX_PAYLOAD = 230
local PEER_TTL = 15 * 60     -- un compañero cuenta como conectado si le oímos hace menos de esto
local MAX_PRICES = 4000      -- como mucho, por petición

Net.handlers = {}

---------------------------------------------------------------------------
-- Quién soy y quiénes están
---------------------------------------------------------------------------
local function Short(name)
    if type(name) ~= "string" then return name end
    return name:match("^([^%-]+)") or name
end
Net.Short = Short

-- Forever añade el apellido al nombre en los mensajes ("Nombre Apellido"), así que no basta con
-- UnitName. Cada sesión lleva un código propio: el saludo que vuelve por la hermandad con mi código
-- dice cuál es mi nombre tal como llega.
ns.nonce = ns.nonce or ns.B36(math.random(36 ^ 4, 36 ^ 5 - 1))
local myName
local function IsMe(sender)
    if ns.selfSender and sender == ns.selfSender then return true end
    myName = myName or UnitName("player")
    return sender == myName or Short(sender) == myName
end
Net.IsMe = IsMe

local function OnlineFriends()
    local out = {}
    if C_FriendList and C_FriendList.GetNumFriends and C_FriendList.GetFriendInfoByIndex then
        local ok, n = pcall(C_FriendList.GetNumFriends)
        for i = 1, (ok and n or 0) do
            local okI, info = pcall(C_FriendList.GetFriendInfoByIndex, i)
            if okI and type(info) == "table" and info.connected and info.name then out[#out + 1] = info.name end
        end
    elseif GetNumFriends and GetFriendInfo then
        for i = 1, (GetNumFriends() or 0) do
            local name, _, _, _, connected = GetFriendInfo(i)
            if name and connected then out[#out + 1] = name end
        end
    end
    return out
end

function Net.Peers(maxAge)
    local out, now = {}, time()
    for name, p in pairs(ns.db.peers) do
        if now - (p.seen or 0) <= (maxAge or PEER_TTL) and p.f == ns.Faction() then out[name] = p end
    end
    return out
end

---------------------------------------------------------------------------
-- Envío con cola (para no saturar)
---------------------------------------------------------------------------
local queue, pumping = {}, false
local function Locked()
    if C_ChatInfo and C_ChatInfo.InChatMessagingLockdown then
        local ok, l = pcall(C_ChatInfo.InChatMessagingLockdown)
        if not ok or ns.IsSecret(l) or l == true then return true end
    end
    return false
end

local function IsThrottle(res)
    if type(res) ~= "number" or res == 0 then return false end
    local E = Enum and Enum.SendAddonMessageResult
    if E then return res == E.AddonMessageThrottle or res == E.ChannelThrottle end
    return res == 3 or res == 8
end

local function Pump()
    if #queue == 0 then pumping = false; return end
    if Locked() then ns.After(2, Pump); return end
    local m = table.remove(queue, 1)
    local ok, res = pcall(C_ChatInfo.SendAddonMessage, PREFIX, m.text, m.kind, m.target)
    if ok and IsThrottle(res) and (m.tries or 0) < 5 then
        m.tries = (m.tries or 0) + 1
        table.insert(queue, 1, m)
        ns.After(1.5, Pump)
        return
    end
    if not ok then ns.Log("envío", res) end
    ns.db.netStats.sent = (ns.db.netStats.sent or 0) + 1
    ns.After(RATE, Pump)
end

local function Send(text, kind, target, urgent)
    if not (C_ChatInfo and C_ChatInfo.SendAddonMessage) then return end
    if #text > 250 then text = text:sub(1, 250) end
    local m = { text = text, kind = kind, target = target }
    if urgent then table.insert(queue, 1, m) else queue[#queue + 1] = m end
    if #queue > 600 then table.remove(queue) end
    if not pumping then pumping = true; Pump() end
end

-- A todos: hermandad y amigos conectados
function Net.Broadcast(text, urgent)
    local k = text:sub(1, 1)
    if not ns.db.share and (k == "N" or k == "M" or k == "O" or k == "P") then return end
    if IsInGuild and IsInGuild() then Send(text, "GUILD", nil, urgent) end
    for _, name in ipairs(OnlineFriends()) do Send(text, "WHISPER", name, urgent) end
end

function Net.Whisper(target, text, urgent) Send(text, "WHISPER", target, urgent) end

-- Solo a la hermandad
function Net.Guild(text) if IsInGuild and IsInGuild() then Send(text, "GUILD") end end

function Net.QueueSize() return #queue end

---------------------------------------------------------------------------
-- Saludo: versión, bando, último escaneo, zona y mi código de sesión
---------------------------------------------------------------------------
-- Las respuestas van por la hermandad cuando la pregunta llegó por la hermandad: así funciona
-- aunque el susurro a un nombre con apellido no llegue, y de paso lo reciben todos los demás.
Net.channel = nil -- canal del mensaje que se está leyendo ("GUILD", "WHISPER"...)

local function NodeStamp()
    local best = 0
    for _, t in pairs(ns.db.origins or {}) do if t > best then best = t end end
    return best
end

local function Hello(kind)
    local m = ns.Market()
    return table.concat({ kind, ns.VERSION, ns.Faction(), ns.B36(m.newest or 0), ns.B36(NodeStamp()),
        ns.B36(ns.PlayerZone() or 0), ns.nonce }, SEP)
end

-- Lo que sé de cada recolector: [origen] = hora de su nodo más nuevo que tengo
local function OriginsText()
    local parts = {}
    for o, t in pairs(ns.db.origins or {}) do
        if o ~= "semilla" and o ~= "cmangos" then parts[#parts + 1] = o .. "=" .. ns.B36(t) end
    end
    return parts
end

local function SendOrigins(kind, target)
    local head = "O" .. SEP .. ns.nonce .. SEP
    local buf, len = {}, #head
    local function Flush()
        if #buf == 0 then return end
        local text = head .. table.concat(buf, ";")
        if target then Net.Whisper(target, text) else Net.Broadcast(text) end
        buf, len = {}, #head
    end
    for _, part in ipairs(OriginsText()) do
        if len + #part + 1 > MAX_PAYLOAD then Flush() end
        buf[#buf + 1] = part
        len = len + #part + 1
    end
    Flush()
end

local lastAnnounce = 0
function Net.Announce(force)
    if not ns.db then return end
    local now = GetTime()
    if now - lastAnnounce < (force and 10 or 60) then return end
    lastAnnounce = now
    Net.Broadcast(Hello("H"))
    if ns.db.share then ns.After(2, function() SendOrigins() end) end
end

-- Pedir algo a un compañero concreto (por su código): por la hermandad si le oímos por ahí
local asked = {}
local function Ask(sender, kind, arg, since)
    local p = ns.db.peers[sender]
    local key = sender .. kind .. (arg or "")
    if asked[key] and GetTime() - asked[key] < 90 then return end
    asked[key] = GetTime()
    local text = table.concat({ "Q2", p and p.nonce or "-", kind, arg or "-", ns.B36(since or 0) }, SEP)
    if p and p.guild and IsInGuild and IsInGuild() then Send(text, "GUILD") else Net.Whisper(sender, text) end
end

local function OnHello(sender, kind, ver, faction, price36, node36, zone36, nonce)
    if nonce and nonce == ns.nonce then
        -- es mi propio saludo de vuelta: así sé cómo llega mi nombre
        ns.selfSender = sender
        ns.db.peers[sender] = nil
        return
    end
    local p = ns.db.peers[sender] or {}
    ns.db.peers[sender] = p
    p.seen, p.v, p.f, p.nonce = time(), ver, faction, nonce
    p.price, p.node = ns.N36(price36 or "0") or 0, ns.N36(node36 or "0") or 0
    p.zone = ns.N36(zone36 or "0")
    if Net.channel == "GUILD" then p.guild = true end
    if kind == "H" then
        -- respondo por donde me ha llegado; y le cuento qué nodos tengo
        if Net.channel == "GUILD" then Send(Hello("h"), "GUILD") else Net.Whisper(sender, Hello("h")) end
        if ns.db.share then ns.After(1 + math.random() * 3, function()
            if Net.channel == "GUILD" or p.guild then SendOrigins() else SendOrigins(nil, sender) end
        end) end
    end
    if faction ~= ns.Faction() or not ns.db.share then return end
    local m = ns.Market()
    if p.price > (m.newest or 0) + 60 then Ask(sender, "P", nil, m.newest or 0) end
    if ns.UpdateLayerButton then ns.UpdateLayerButton() end
end
Net.handlers.H = function(sender, ...) OnHello(sender, "H", ...) end
Net.handlers.h = function(sender, ...) OnHello(sender, "h", ...) end

Net.handlers.Z = function(sender, zone36)
    local p = ns.db.peers[sender]
    if p then p.zone, p.seen = ns.N36(zone36 or "0"), time() end
    if ns.UpdateLayerButton then ns.UpdateLayerButton() end
end

local lastZoneSent = 0
ns.On("ZONE_CHANGED_NEW_AREA", function()
    if GetTime() - lastZoneSent < 20 then return end
    lastZoneSent = GetTime()
    ns.After(3, function() Net.Broadcast(table.concat({ "Z", ns.B36(ns.PlayerZone() or 0) }, SEP)) end)
end)

---------------------------------------------------------------------------
-- Precios
---------------------------------------------------------------------------
local function SendPrices(target, since, guild)
    local m = ns.Market()
    local byTime, count = {}, 0
    -- lo más nuevo primero, sin los precios de partida (todos los tienen ya)
    local list = {}
    for id, c in pairs(m.cur) do
        local src = c.s or ""
        if c.t > since and src ~= "semilla" and src ~= "Plan de Oro" and src ~= "Plan de Forja" then
            list[#list + 1] = { id = id, p = c.p, t = c.t }
        end
    end
    table.sort(list, function(a, b) return a.t > b.t end)
    for i = 1, math.min(#list, MAX_PRICES) do
        local e = list[i]
        byTime[e.t] = byTime[e.t] or {}
        table.insert(byTime[e.t], ns.B36(e.id) .. ":" .. ns.B36(e.p))
        count = count + 1
    end
    local function Out(text) if guild then Send(text, "GUILD") else Net.Whisper(target, text) end end
    for t, items in pairs(byTime) do
        local head = "P" .. SEP .. ns.B36(t) .. SEP
        local buf = {}
        local len = #head
        for _, it in ipairs(items) do
            if len + #it + 1 > MAX_PAYLOAD then
                Out(head .. table.concat(buf, ","))
                buf, len = {}, #head
            end
            buf[#buf + 1] = it
            len = len + #it + 1
        end
        if #buf > 0 then Out(head .. table.concat(buf, ",")) end
    end
    return count
end

local received = {} -- [sender..tipo] = { n, at }
local function Notice(sender, kind, n, extra)
    local key = sender .. kind
    local r = received[key] or { n = 0 }
    received[key] = r
    r.n, r.at = r.n + n, GetTime()
    ns.After(6, function()
        if received[key] == r and GetTime() - r.at >= 5.5 then
            received[key] = nil
            if kind == "P" then
                -- si ninguno era más nuevo que los tuyos, no hay nada que contar
                if r.n > 0 then
                    ns.Print((ns.L("%s ha compartido %d precios más nuevos que los tuyos (%s).")):format(Short(sender), r.n, extra or ""))
                end
                ns.TrimPrices()
                if ns.RefreshVentas then ns.RefreshVentas() end
            else
                ns.Print((ns.L("%s ha compartido %d nodos nuevos.")):format(Short(sender), r.n))
            end
            ns.RequestRefresh(0.5)
        end
    end)
end

Net.handlers.P = function(sender, t36, body)
    local p = ns.db.peers[sender]
    -- por la hermandad siempre es tu bando; por susurro, solo de compañeros de tu bando
    if not ns.db.share then return end
    if Net.channel ~= "GUILD" and not (p and p.f == ns.Faction()) then return end
    local t = ns.N36(t36 or "")
    if not t or t > time() + 7200 then return end
    local n = 0
    for id36, p36 in (body or ""):gmatch("(%w+):(%w+)") do
        -- solo cuentan los que eran más nuevos que los tuyos (los demás solo van al historial)
        if ns.Observe(ns.N36(id36), ns.N36(p36), t, "red:" .. Short(sender)) then n = n + 1 end
    end
    Notice(sender, "P", n, ns.Ago(t))
end

---------------------------------------------------------------------------
-- Nodos: una base de datos común. Cada nodo recuerda quién lo recogió (su "origen") y cuándo.
-- Al conectarse, cada uno cuenta de qué recolectores tiene nodos y hasta cuándo; a quien le falte
-- algo, lo pide. Así, poco a poco, todos acaban con los nodos de todos.
---------------------------------------------------------------------------
local PROF_CODE = { [182] = "h", [186] = "m" }
local CODE_PROF = { h = 182, m = 186 }

local function NodeText(n)
    local p = PROF_CODE[n.p or 0] or "?"
    return ns.B36(n.k) .. "," .. ns.B36(n.x) .. "," .. ns.B36(n.y) .. "," .. ns.B36(n.t or 0) .. "," .. p
end

-- Envía nodos: de un origen (o de todos) y más nuevos que since
local function SendNodes(target, origin, since, guild)
    local count = 0
    local function Out(text) if guild then Send(text, "GUILD") else Net.Whisper(target, text) end end
    for map, list in pairs(ns.db.nodes) do
        local groups = {}
        for _, n in pairs(list) do
            local o = n.o or "?"
            if (n.t or 0) > since and (not origin or o == origin) and o ~= "semilla" and o ~= "cmangos" then
                groups[o] = groups[o] or {}
                table.insert(groups[o], NodeText(n))
            end
        end
        for o, items in pairs(groups) do
            local head = "M" .. SEP .. ns.B36(map) .. SEP .. o .. SEP
            local buf, len = {}, #head
            for _, txt in ipairs(items) do
                if len + #txt + 1 > MAX_PAYLOAD then
                    Out(head .. table.concat(buf, ";"))
                    buf, len = {}, #head
                end
                buf[#buf + 1] = txt
                len = len + #txt + 1
                count = count + 1
            end
            if #buf > 0 then Out(head .. table.concat(buf, ";")) end
        end
    end
    return count
end

-- Un nodo recién recogido: a todos en el momento
function Net.ShareNode(map, n)
    Net.Broadcast(table.concat({ "M", ns.B36(map), n.o or ns.MyOrigin(), NodeText(n) }, SEP))
end

local function TakeNodes(sender, map36, origin, body)
    if not ns.db.share then return end
    local map = ns.N36(map36 or "")
    if not map then return end
    local added = 0
    for k36, x36, y36, t36, pc in (body or ""):gmatch("(%w+),(%w+),(%w+),(%w+),?(%a?)") do
        local t = ns.N36(t36)
        if t and t <= time() + 7200 then
            if ns.AddNode(map, ns.N36(k36), ns.N36(x36), ns.N36(y36), t, "red", origin, CODE_PROF[pc]) then
                added = added + 1
            end
        end
    end
    if added > 0 then
        ns.db.netStats.nodesIn = (ns.db.netStats.nodesIn or 0) + added
        Notice(sender, "M", added)
        if ns.NodesChanged then ns.NodesChanged(map) end
    end
end

Net.handlers.M = function(sender, map36, origin, body)
    if not origin or origin == "" then origin = Short(sender) end
    TakeNodes(sender, map36, origin, body)
end
-- versiones 3.0 a 3.2
Net.handlers.N = function(sender, map36, body) TakeNodes(sender, map36, Short(sender), body) end

-- Lo que tiene un compañero: pido lo que me falte (si otro ya lo ha pedido por la hermandad, espero)
local pendingOrigin = {} -- [origen] = { since, at }
Net.handlers.O = function(sender, nonce, body)
    if not ns.db.share then return end
    local p = ns.db.peers[sender]
    if not p then
        p = { seen = time() }
        ns.db.peers[sender] = p
    end
    if nonce and nonce ~= "" then p.nonce = nonce end
    if Net.channel == "GUILD" then p.guild = true end
    for o, t36 in (body or ""):gmatch("([^=;]+)=(%w+)") do
        local theirs = ns.N36(t36) or 0
        local mine = (ns.db.origins or {})[o] or 0
        if theirs > mine + 30 and o ~= ns.MyOrigin() then
            local wait = 0.5 + math.random() * 3
            pendingOrigin[o] = { since = mine, at = GetTime() + wait }
            ns.After(wait, function()
                local po = pendingOrigin[o]
                if not po or po.covered then pendingOrigin[o] = nil; return end
                pendingOrigin[o] = nil
                Ask(sender, "M", o, mine)
            end)
        end
    end
end

---------------------------------------------------------------------------
-- Peticiones
---------------------------------------------------------------------------
local function Answer(sender, kind, arg, since, guild)
    if kind == "P" then
        local n = SendPrices(sender, since, guild)
        if n > 0 then ns.db.netStats.pricesOut = (ns.db.netStats.pricesOut or 0) + n end
    elseif kind == "M" then
        local n = SendNodes(sender, arg ~= "-" and arg or nil, since, guild)
        if n > 0 then ns.db.netStats.nodesOut = (ns.db.netStats.nodesOut or 0) + n end
    end
end

-- Q2: código del destinatario, qué, de qué origen, desde cuándo
Net.handlers.Q2 = function(sender, target, kind, arg, since36)
    local since = ns.N36(since36 or "0") or 0
    if target ~= ns.nonce then
        -- es para otro: si yo iba a pedir lo mismo, la respuesta por la hermandad me llegará también
        if Net.channel == "GUILD" and kind == "M" and pendingOrigin[arg] and since <= pendingOrigin[arg].since then
            pendingOrigin[arg].covered = true
        end
        return
    end
    if not ns.db.share then return end
    local p = ns.db.peers[sender]
    if kind == "P" and Net.channel ~= "GUILD" and not (p and p.f == ns.Faction()) then return end
    Answer(sender, kind, arg, since, Net.channel == "GUILD")
end

-- versiones 3.0 a 3.2: Q tipo desde
Net.handlers.Q = function(sender, kind, since36)
    local p = ns.db.peers[sender]
    if not (p and p.f == ns.Faction() and ns.db.share) then return end
    Answer(sender, kind == "N" and "M" or kind, "-", ns.N36(since36 or "0") or 0, false)
end

---------------------------------------------------------------------------
-- Recepción
---------------------------------------------------------------------------
ns.On("CHAT_MSG_ADDON", function(prefix, text, channel, sender)
    if prefix ~= PREFIX or ns.IsSecret(text) or ns.IsSecret(sender) then return end
    if not ns.db or IsMe(sender) then return end
    if C_FriendList and C_FriendList.IsIgnored then
        local ok, ign = pcall(C_FriendList.IsIgnored, Short(sender))
        if ok and ign then return end
    end
    local fields = {}
    for f in (text .. SEP):gmatch("(.-)" .. SEP) do fields[#fields + 1] = f end
    local fn = Net.handlers[fields[1]]
    if fn then
        ns.db.netStats.recv = (ns.db.netStats.recv or 0) + 1
        Net.channel = channel
        ns.Safe("red " .. fields[1], fn, sender, unpack(fields, 2))
        Net.channel = nil
    end
end)

function Net.Init()
    if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then
        pcall(C_ChatInfo.RegisterAddonMessagePrefix, PREFIX)
    end
    ns.After(12, function() Net.Announce(true) end)
    local function Every()
        Net.Announce(false)
        ns.After(20 * 60, Every)
    end
    ns.After(20 * 60, Every)
end
