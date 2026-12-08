-- Kaballaddon: la red común. Todos los módulos hablan por aquí.
-- Mensajes invisibles de addon (no salen en el chat), solo por la hermandad o en susurro.
--   Formato:  módulo <TAB> tipo <TAB> campo <TAB> campo ...
--   Los mensajes largos se trocean solos ("~id:parte:total:trozo") y se juntan al llegar.
local ADDON, K = ...

local Comm = {}
K.Comm = Comm

local PREFIX = "Kaballaddon"
local SEP = "\t"
local RATE = 0.3        -- segundos entre mensajes propios
local CHUNK = 220       -- tamaño de cada trozo
local MAX = 245         -- más largo que esto se trocea

local handlers = {}     -- [módulo] = { [tipo] = fn(remitente, ...) }
Comm.channel = nil      -- canal del mensaje que se está leyendo

---------------------------------------------------------------------------
-- Quién soy. Forever añade el apellido al nombre en los mensajes ("Nombre Apellido"),
-- así que cada sesión lleva un código propio: cuando mi saludo vuelve por la hermandad
-- con mi código, sé cómo llega mi nombre (K.selfSender).
---------------------------------------------------------------------------
local DIGITS = "0123456789abcdefghijklmnopqrstuvwxyz"
function K.B36(n)
    n = math.floor(n or 0)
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
function K.N36(s) return tonumber(s or "", 36) end

K.nonce = K.nonce or K.B36(math.random(36 ^ 4, 36 ^ 5 - 1))

function K.Short(name)
    if type(name) ~= "string" then return name end
    return name:match("^([^%-]+)") or name
end

function K.IsMe(sender)
    if K.selfSender and sender == K.selfSender then return true end
    local me = UnitName and UnitName("player")
    return sender == me or K.Short(sender) == me
end

---------------------------------------------------------------------------
-- Envío con cola (para no saturar)
---------------------------------------------------------------------------
local queue, pumping = {}, false

function Comm.Locked()
    if C_ChatInfo and C_ChatInfo.InChatMessagingLockdown then
        local ok, l = pcall(C_ChatInfo.InChatMessagingLockdown)
        if not ok or K.IsSecret(l) or l == true then return true end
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
    if Comm.Locked() then K.After(2, Pump); return end
    local m = table.remove(queue, 1)
    local ok, res = pcall(C_ChatInfo.SendAddonMessage, PREFIX, m.text, m.kind, m.target)
    if ok and IsThrottle(res) and (m.tries or 0) < 5 then
        m.tries = (m.tries or 0) + 1
        table.insert(queue, 1, m)
        K.After(1.5, Pump)
        return
    end
    if not ok then K.Log("envío", res) end
    K.db.netStats.sent = (K.db.netStats.sent or 0) + 1
    K.After(RATE, Pump)
end

local function Push(text, kind, target, urgent)
    local m = { text = text, kind = kind, target = target }
    if urgent then table.insert(queue, 1, m) else queue[#queue + 1] = m end
    if #queue > 800 then table.remove(queue) end
    if not pumping then pumping = true; Pump() end
end

local msgId = 0
local function SendRaw(text, kind, target, urgent)
    if not (C_ChatInfo and C_ChatInfo.SendAddonMessage) then return end
    if #text <= MAX then Push(text, kind, target, urgent); return end
    msgId = (msgId + 1) % 1296
    local id = K.B36(msgId)
    local n = math.ceil(#text / CHUNK)
    for i = 1, n do
        Push(("~%s:%d:%d:%s"):format(id, i, n, text:sub((i - 1) * CHUNK + 1, i * CHUNK)), kind, target, urgent)
    end
end

-- Comm.Send(módulo, tipo, {campos}, canal, destino)
--   canal: "GUILD" (por defecto) o "WHISPER" con destino
function Comm.Send(module, kind, fields, channel, target, urgent)
    local parts = { module, kind }
    for _, f in ipairs(fields or {}) do parts[#parts + 1] = tostring(f) end
    local text = table.concat(parts, SEP)
    channel = channel or "GUILD"
    if channel == "GUILD" and not (IsInGuild and IsInGuild()) then return false end
    SendRaw(text, channel, target, urgent)
    return true
end

function Comm.QueueSize() return #queue end

-- Comm.Register(módulo, tipo, fn(remitente, campo1, campo2, ...))
function Comm.Register(module, kind, fn)
    handlers[module] = handlers[module] or {}
    handlers[module][kind] = fn
end

---------------------------------------------------------------------------
-- Recepción
---------------------------------------------------------------------------
local parts = {}   -- [remitente .. id] = { n, got, t, [i] = trozo }

local function Dispatch(text, channel, sender)
    local fields = {}
    for f in (text .. SEP):gmatch("(.-)" .. SEP) do fields[#fields + 1] = f end
    local byKind = handlers[fields[1]]
    local fn = byKind and byKind[fields[2]]
    if not fn then return end
    K.db.netStats.recv = (K.db.netStats.recv or 0) + 1
    Comm.channel = channel
    K.Safe("red " .. tostring(fields[1]) .. " " .. tostring(fields[2]), fn, sender, unpack(fields, 3))
    Comm.channel = nil
end

local function Receive(text, channel, sender)
    if text:sub(1, 1) ~= "~" then Dispatch(text, channel, sender); return end
    local id, i, n, chunk = text:match("^~([^:]+):(%d+):(%d+):(.*)$")
    i, n = tonumber(i), tonumber(n)
    if not (id and i and n) or n > 60 then return end
    local key = sender .. "\1" .. id
    local p = parts[key]
    if not p or p.n ~= n then p = { n = n, got = 0, t = GetTime() }; parts[key] = p end
    if not p[i] then p[i] = chunk; p.got = p.got + 1 end
    if p.got < n then return end
    parts[key] = nil
    Dispatch(table.concat(p, "", 1, n), channel, sender)
end

K.On("CHAT_MSG_ADDON", function(prefix, text, channel, sender)
    if prefix ~= PREFIX or K.IsSecret(text) or K.IsSecret(sender) then return end
    if not K.db or type(text) ~= "string" or type(sender) ~= "string" then return end
    -- mi propio saludo de vuelta sí se lee (para saber cómo llega mi nombre); lo demás mío, no
    if K.IsMe(sender) and not text:find("^k\tH") and not text:find("^k\th") then return end
    if C_FriendList and C_FriendList.IsIgnored then
        local ok, ign = pcall(C_FriendList.IsIgnored, K.Short(sender))
        if ok and ign then return end
    end
    Receive(text, channel, sender)
end)

function Comm.Init()
    if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then
        pcall(C_ChatInfo.RegisterAddonMessagePrefix, PREFIX)
    end
    -- trozos a medias de hace más de un minuto: fuera
    local function Clean()
        local now = GetTime()
        for k, p in pairs(parts) do if now - p.t > 60 then parts[k] = nil end end
        K.After(60, Clean)
    end
    K.After(60, Clean)
end
