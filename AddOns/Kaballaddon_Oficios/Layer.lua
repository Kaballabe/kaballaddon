-- Plan de Oficios: cambiar de layer para encontrar los nodos otra vez.
-- El juego no deja a ningún addon cambiarte de layer directamente: hace falta que alguien de
-- otra copia de tu zona te invite a su grupo. Forever tampoco deja que un addon invite, acepte o
-- salga de un grupo por su cuenta, así que todo pasa por un clic:
--   * Pulsas el botón: se avisa (sin salir en el chat) a los que tienen Plan de Oficios en tu
--     hermandad y tus amigos. A los que están en tu zona les sale "X pide cambiar de layer: clic
--     para invitarle" en su recuadro (el clic hace lo mismo que escribir /invite X).
--   * Aceptas la invitación con el botón del juego. Ya en su layer, clic en la línea del recuadro
--     para salir del grupo: te quedas en el layer nuevo.
--   * No funciona en combate (ni 6 segundos después), en grupo, en mazmorras ni volando.
--   * El juego solo te deja cambiar unas 10 veces por hora en cada zona: el botón lleva la cuenta.
--   * Si tienes Layer-Swap instalado, el botón lo usa a él (tiene muchos más anfitriones).
-- Tú también haces de anfitrión para los tuyos (se puede apagar en Ajustes).
local ADDON, ns = ...

local L = {}
ns.Layer = L
local SEP = "\t"
local REQUEST_TTL = 60
local INVITE_TTL = 60
local HOUR_LIMIT = 10
local HOST_MAX, HOST_WINDOW = 6, 600

local lastCombat = 0
ns.On("PLAYER_REGEN_ENABLED", function() lastCombat = GetTime() end)
ns.On("PLAYER_REGEN_DISABLED", function() lastCombat = GetTime() + 9999 end)

local function InCombat()
    if InCombatLockdown and InCombatLockdown() then return true end
    if UnitAffectingCombat and UnitAffectingCombat("player") then return true end
    return false
end

local function CombatWait()
    if InCombat() then return 6 end
    local left = 6 - (GetTime() - lastCombat)
    return left > 0 and math.ceil(left) or 0
end

local function InGroup()
    if IsInGroup then return IsInGroup() end
    return (GetNumGroupMembers and GetNumGroupMembers() or 0) > 0
end

local function InInstance()
    if not IsInInstance then return false end
    local inside, kind = IsInInstance()
    return inside and kind ~= "none"
end

local function OnTaxi() return UnitOnTaxi and UnitOnTaxi("player") end

---------------------------------------------------------------------------
-- Huella del layer: Forever casi siempre la esconde, pero si se ve, se usa
---------------------------------------------------------------------------
L.print = {} -- [zona] = { v, t }
local function ReadPrint(unit)
    if not UnitGUID then return end
    local ok, guid = pcall(UnitGUID, unit)
    if not ok or type(guid) ~= "string" or ns.IsSecret(guid) then return end
    local kind, _, _, _, zoneUID = strsplit("-", guid)
    if (kind == "Creature" or kind == "Vehicle") and zoneUID and zoneUID ~= "0" then
        local zone = ns.PlayerZone()
        if zone then L.print[zone] = { v = zoneUID, t = GetTime() } end
    end
end
ns.On("PLAYER_TARGET_CHANGED", function() ReadPrint("target") end)
ns.On("UPDATE_MOUSEOVER_UNIT", function() ReadPrint("mouseover") end)

local function MyPrint()
    local zone = ns.PlayerZone()
    local p = zone and L.print[zone]
    if p and GetTime() - p.t < 300 then return p.v end
    return "-"
end

---------------------------------------------------------------------------
-- Cuenta de cambios por hora y zona
---------------------------------------------------------------------------
local function SwapsLastHour(zone)
    local list = ns.char.layerSwaps[zone] or {}
    local now, n, keep = time(), 0, {}
    for _, t in ipairs(list) do
        if now - t < 3600 then n = n + 1; keep[#keep + 1] = t end
    end
    ns.char.layerSwaps[zone] = keep
    return n
end
L.SwapsLastHour = SwapsLastHour

local function NoteSwap(zone)
    if not zone then return end
    ns.char.layerSwaps[zone] = ns.char.layerSwaps[zone] or {}
    table.insert(ns.char.layerSwaps[zone], time())
end

-- Compañeros con el addon en tu zona
function L.HostsHere()
    local zone = ns.PlayerZone()
    local out = {}
    if not (zone and ns.Net) then return out end
    for name, p in pairs(ns.Net.Peers(10 * 60)) do
        if p.zone == zone then out[#out + 1] = ns.Net.Short(name) end
    end
    return out
end

---------------------------------------------------------------------------
-- Layer-Swap: si lo tienes, el botón lo usa
---------------------------------------------------------------------------
local function LayerSwapCommand()
    local loaded = false
    if C_AddOns and C_AddOns.IsAddOnLoaded then
        loaded = C_AddOns.IsAddOnLoaded("LayerSwap") or C_AddOns.IsAddOnLoaded("Layer-Swap") or C_AddOns.IsAddOnLoaded("Layer")
    elseif IsAddOnLoaded then
        loaded = IsAddOnLoaded("LayerSwap")
    end
    for key, fn in pairs(SlashCmdList) do
        for i = 1, 4 do
            local cmd = rawget(_G, "SLASH_" .. key .. i)
            if cmd == nil then break end
            if type(cmd) == "string" and cmd:lower() == "/ls" and (loaded or key:upper():find("LAYER")) then
                return fn
            end
        end
    end
    return nil
end
function L.HasLayerSwap() return LayerSwapCommand() ~= nil end

---------------------------------------------------------------------------
-- Pedir un cambio
---------------------------------------------------------------------------
L.pending = nil

function L.Status()
    local zone = ns.PlayerZone()
    if InInstance() then return false, ns.L("no se puede en una mazmorra") end
    if OnTaxi() then return false, ns.L("no se puede volando") end
    if InGroup() then return false, ns.L("sal del grupo primero") end
    local wait = CombatWait()
    if wait > 0 then return false, (ns.L("espera %d s (combate)")):format(wait) end
    if zone and SwapsLastHour(zone) >= HOUR_LIMIT then
        return false, ns.L("ya has cambiado 10 veces esta hora en esta zona")
    end
    if L.pending and GetTime() - L.pending.at < REQUEST_TTL then return false, ns.L("buscando quién te invite...") end
    return true
end

-- Se llama desde el botón (tu clic). Si tienes Layer-Swap, el propio botón escribe "/ls swap".
function L.Request()
    local ok, why = L.Status()
    if not ok then ns.Print(ns.L("cambio de layer: ") .. why .. "."); return end
    local zone = ns.PlayerZone()
    if not zone then ns.Print(ns.L("no sé en qué zona estás.")); return end
    local hosts = L.HostsHere()
    local id = ns.B36(math.random(36 ^ 3, 36 ^ 4 - 1))
    L.pending = { id = id, at = GetTime(), zone = zone, hosts = {} }
    ns.Net.Broadcast(table.concat({ "L", ns.B36(zone), MyPrint(), id, ns.nonce }, SEP), true)
    if #hosts == 0 then
        ns.Print(ns.L("he pedido el cambio, pero ahora no veo a nadie con Plan de Oficios en tu zona. Si nadie te invita en unos segundos, prueba más tarde o instala Layer-Swap (más anfitriones)."))
    else
        ns.Print(#hosts == 1 and ns.L("pidiendo cambio de layer (1 compañero en tu zona)...")
            or (ns.L("pidiendo cambio de layer (%d compañeros en tu zona)...")):format(#hosts))
    end
    ns.After(REQUEST_TTL, function()
        if L.pending and L.pending.id == id and not L.pending.invitedBy then
            ns.Print(ns.L("nadie ha podido invitarte. Prueba otra vez en un rato."))
            L.pending = nil
            ns.RequestRefresh(0)
        end
    end)
    ns.RequestRefresh(0)
end

-- Un compañero va a invitarte
ns.Net.handlers.A = function(sender, id)
    if L.pending and L.pending.id == id then
        L.pending.hosts[ns.Net.Short(sender)] = true
        ns.Print((ns.L("%s te va a invitar: acepta la invitación.")):format(ns.Net.Short(sender)))
    end
end

-- La invitación: la aceptas tú con el botón del juego
ns.On("PARTY_INVITE_REQUEST", function(name)
    local p = L.pending
    if not p or p.invitedBy or type(name) ~= "string" or ns.IsSecret(name) then return end
    p.invitedBy = ns.Net.Short(name)
    ns.Print((ns.L("%s te invita para cambiar de layer: pulsa Aceptar.")):format(p.invitedBy))
end)

ns.On("GROUP_ROSTER_UPDATE", function()
    local p = L.pending
    if p and p.invitedBy and not p.joined and InGroup() then
        p.joined = GetTime()
        NoteSwap(p.zone)
        ns.ClearGathered()
        ns.Print((ns.L("ya estás en el layer de %s. Sal del grupo con un clic en la línea del recuadro (o clic derecho en tu retrato).")):format(p.invitedBy))
    elseif p and p.joined and not InGroup() then
        ns.Print((ns.L("¡cambio de layer hecho! Te quedan %d cambios esta hora en esta zona.")):format(HOUR_LIMIT - SwapsLastHour(p.zone)))
        L.pending = nil
    end
    if L.invite and L.invite.sent and not InGroup() and GetTime() - L.invite.at > 5 then L.invite = nil end
    ns.RequestRefresh(0.2)
end)

-- Salir del grupo tras el cambio (solo con tu clic)
function L.LeaveGroup()
    if C_PartyInfo and C_PartyInfo.LeaveParty then C_PartyInfo.LeaveParty()
    elseif LeaveParty then LeaveParty() end
end

---------------------------------------------------------------------------
-- Hacer de anfitrión para los tuyos (también con un clic)
---------------------------------------------------------------------------
local invited = {} -- [nombre] = hora
local recentInvites = {}
L.invite = nil     -- { who, id, at, sent }

local function CanHost(zone, theirPrint)
    if not ns.db.layerHost then return false end
    if InGroup() or InInstance() or OnTaxi() or InCombat() then return false end
    if zone ~= ns.PlayerZone() then return false end
    local mine = MyPrint()
    if theirPrint ~= "-" and mine ~= "-" and theirPrint == mine then return false end -- mismo layer
    local now, n = GetTime(), 0
    for i = #recentInvites, 1, -1 do
        if now - recentInvites[i] > HOST_WINDOW then table.remove(recentInvites, i) else n = n + 1 end
    end
    return n < HOST_MAX
end

ns.Net.handlers.L = function(sender, zone36, theirPrint, id, nonce)
    if (nonce and nonce == ns.nonce) or ns.Net.IsMe(sender) then return end -- mi propia petición
    local zone = ns.N36(zone36 or "")
    if not (zone and id) then return end
    local who = ns.Net.Short(sender)
    if invited[who] and GetTime() - invited[who] < 60 then return end
    if not CanHost(zone, theirPrint or "-") then return end
    L.invite = { who = sender, id = id, at = GetTime() }
    if PlaySound and SOUNDKIT and SOUNDKIT.TELL_MESSAGE then pcall(PlaySound, SOUNDKIT.TELL_MESSAGE) end
    ns.Print((ns.L("%s pide cambiar de layer: clic en la línea del recuadro para invitarle.")):format(who))
    ns.RequestRefresh(0)
end

-- Tras el clic de invitar (la invitación la hace la macro /invite, como si la escribieras tú)
function L.InviteClicked()
    local inv = L.invite
    if not inv or inv.sent then return end
    inv.sent = true
    invited[ns.Net.Short(inv.who)] = GetTime()
    table.insert(recentInvites, GetTime())
    ns.Net.Whisper(inv.who, table.concat({ "A", inv.id }, SEP), true)
    ns.After(INVITE_TTL, function() if L.invite == inv then L.invite = nil; ns.RequestRefresh(0) end end)
    ns.RequestRefresh(0.2)
end

-- Lo que el recuadro tiene que enseñar del layer
function L.Alert()
    if L.pending and L.pending.joined and InGroup() then
        return { kind = "leave", text = ns.L("Ya estás en el otro layer: clic para salir del grupo") }
    end
    local inv = L.invite
    if inv and not inv.sent and GetTime() - inv.at < INVITE_TTL and not InGroup() then
        return { kind = "invite", who = inv.who,
            text = (ns.L("%s pide cambiar de layer: clic para invitarle")):format(ns.Net.Short(inv.who)) }
    end
    return nil
end

function L.InviteMacro(who)
    local cmd = rawget(_G, "SLASH_INVITE1") or "/invite"
    return cmd .. " " .. who
end
