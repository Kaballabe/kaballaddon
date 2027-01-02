-- Campana: busca por su nombre, cada 10 o 5 segundos, los élites y raros que elijas y avisa con sonido.
--
-- Cómo busca: TargetUnit(nombre) está reservada al juego. Cuando la pide un addon, el juego la rechaza y no
-- selecciona nada, pero (en los clientes clásicos) solo avisa del rechazo (ADDON_ACTION_FORBIDDEN) si ese bicho
-- está cargado cerca, aunque no se vea. Ese aviso es la respuesta. Es una EXCEPCIÓN a la regla de no llamar
-- a funciones protegidas desde un temporizador: solo se hace aquí y solo si el jugador enciende una campana.
-- Antes de fiarse se prueba con un nombre inventado: si también «responde», no sirve en este cliente y se para.
local ns = PlanDeMisiones
local E = ns.Equipo
local T = E.T

local B = { nextAt = {}, seen = {} }
E.Bell = B

B.ICON = "Interface\\Icons\\INV_Misc_Bell_01"
local QUIET = 120          -- segundos sin verlo para volver a avisar (y así su cadáver no vuelve a sonar)
local BOGUS = "Kbxqzwv Nadie"

local function Say(text) print("|cffb84dffPlan de Equipo:|r " .. text) end
local function Bells() return E.Settings().bells end

---------------------------------------------------------------------------
-- La pregunta al juego
---------------------------------------------------------------------------
local probing, answered = false, false
local listener = CreateFrame("Frame")
pcall(listener.RegisterEvent, listener, "ADDON_ACTION_FORBIDDEN")
listener:SetScript("OnEvent", function() if probing then answered = true end end)

-- ¿Hay alguien con ese nombre cargado cerca?
function B.Probe(name)
    if type(TargetUnit) ~= "function" or not name or name == "" then return false end
    -- mientras se pregunta, el juego no saca su ventana de «acción bloqueada»
    local had = UIParent and UIParent.IsEventRegistered and UIParent:IsEventRegistered("ADDON_ACTION_FORBIDDEN")
    if had then UIParent:UnregisterEvent("ADDON_ACTION_FORBIDDEN") end
    probing, answered = true, false
    pcall(TargetUnit, name, true)
    probing = false
    if had then UIParent:RegisterEvent("ADDON_ACTION_FORBIDDEN") end
    return answered
end

-- false si en este cliente la respuesta no vale (responde a todo o la función no existe)
function B.Works()
    if B.works == nil then
        B.works = type(TargetUnit) == "function" and not B.Probe(BOGUS)
        if not B.works then
            Say(T("la campana no funciona en este cliente: el juego no deja buscar por nombre.",
                "the bell doesn't work on this client: the game doesn't allow searching by name."))
        end
    end
    return B.works
end

---------------------------------------------------------------------------
-- Encender y apagar: apagada -> 10 s -> 5 s -> apagada
---------------------------------------------------------------------------
function B.CanWatch(npc) return npc ~= nil and npc.id ~= nil and (npc.rank or 0) > 0 end

function B.Seconds(npcId)
    local b = npcId and Bells()[npcId]
    return b and b.sec or nil
end

function B.Name(npcId)
    local ok, name = pcall(ns.NGet, npcId, "name")
    local b = Bells()[npcId]
    return (ok and name) or (b and b.name) or "?"
end

function B.Cycle(npc)
    if not B.CanWatch(npc) then return end
    local bells, cur = Bells(), B.Seconds(npc.id)
    B.nextAt[npc.id] = nil
    if not cur then
        if not B.Works() then return end
        bells[npc.id] = { sec = 10, name = npc.name }
        B.seen[npc.id] = nil
    elseif cur == 10 then
        bells[npc.id].sec = 5
    else
        bells[npc.id] = nil
    end
end

---------------------------------------------------------------------------
-- Vigilar
---------------------------------------------------------------------------
local function Ring()
    if PlaySound then pcall(PlaySound, SOUNDKIT and SOUNDKIT.RAID_WARNING or 8959, "Master") end
end

function B.Alert(name)
    local text = (T("¡%s está cerca!", "%s is nearby!")):format(name)
    Say("|cffffd100" .. text .. "|r " .. (T("Para seleccionarlo: /targetexact %s", "To target it: /targetexact %s")):format(name))
    if RaidNotice_AddMessage and RaidWarningFrame then
        pcall(RaidNotice_AddMessage, RaidWarningFrame, text, { r = 1, g = 0.82, b = 0 })
    end
    if FlashClientIcon then pcall(FlashClientIcon) end
    Ring()
    C_Timer.After(1.5, Ring)
    C_Timer.After(3, Ring)
end

function B.Tick()
    local bells = Bells()
    if not next(bells) then return end
    -- en combate o en mazmorra no se busca
    if (InCombatLockdown and InCombatLockdown()) or (IsInInstance and IsInInstance()) then return end
    if not B.Works() then return end
    local now = GetTime()
    for id, b in pairs(bells) do
        if now >= (B.nextAt[id] or 0) then
            B.nextAt[id] = now + (b.sec or 10)
            local name = B.Name(id)
            if B.Probe(name) then
                local last = B.seen[id]
                B.seen[id] = now
                if not last or now - last > QUIET then B.Alert(name) end
            end
        end
    end
end

---------------------------------------------------------------------------
-- El botón de cada fila
---------------------------------------------------------------------------
function B.CreateButton(row, onChange)
    local b = CreateFrame("Button", nil, row)
    b:SetSize(18, 18)
    b.tex = b:CreateTexture(nil, "ARTWORK")
    b.tex:SetAllPoints()
    b.tex:SetTexture(B.ICON)
    b.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    b.sec = b:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
    b.sec:SetPoint("BOTTOMRIGHT", 3, -3)
    local function Tip(self)
        local npc = row.entry and row.entry.npc
        if not npc then return end
        local sec = B.Seconds(npc.id)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:AddLine(sec and (T("Campana: busca cada %d s", "Bell: searches every %d s")):format(sec) or T("Campana apagada", "Bell off"), 1, 0.82, 0)
        GameTooltip:AddLine(T("Suena si este bicho está cerca, aunque no lo veas. No cubre la zona entera.",
            "Rings if this mob is nearby, even out of sight. It doesn't cover the whole zone."), 1, 1, 1, true)
        GameTooltip:AddLine(T("Clic: 10 s, 5 s, apagada.", "Click: 10 s, 5 s, off."), 0.7, 0.7, 0.7)
        GameTooltip:Show()
    end
    b:SetScript("OnClick", function(self)
        local npc = row.entry and row.entry.npc
        if not npc then return end
        B.Cycle(npc)
        onChange()
        Tip(self)
    end)
    b:SetScript("OnEnter", Tip)
    b:SetScript("OnLeave", GameTooltip_Hide)
    function b:Update(npc)
        local on = B.CanWatch(npc)
        self:SetShown(on)
        if not on then return end
        local sec = B.Seconds(npc.id)
        self.tex:SetDesaturated(not sec)
        self.tex:SetAlpha(sec and 1 or 0.35)
        self.sec:SetText(sec and tostring(sec) or "")
    end
    return b
end

---------------------------------------------------------------------------
-- /equipo campana [off | prueba [nombre]]
---------------------------------------------------------------------------
function B.List()
    local names = {}
    for id, b in pairs(Bells()) do names[#names + 1] = ("%s (%d s)"):format(B.Name(id), b.sec or 10) end
    table.sort(names)
    return names
end

function B.Command(arg)
    arg = strtrim(arg or "")
    local word, rest = arg:match("^(%S*)%s*(.-)$")
    word = word:lower()
    if word == "off" or word == "no" then
        wipe(Bells())
        Say(T("campanas apagadas.", "all bells off."))
    elseif word == "prueba" or word == "test" then
        local name = rest ~= "" and rest or UnitName("target") or UnitName("player")
        if ns.IsSecret and ns.IsSecret(name) or (issecretvalue and issecretvalue(name)) then return end
        B.works = nil
        if not B.Works() then return end
        Say(B.Probe(name) and (T("|cff40ff40encontrado|r: %s", "|cff40ff40found|r: %s")):format(name)
            or (T("|cffff6040sin respuesta|r: %s", "|cffff6040no answer|r: %s")):format(name))
    else
        local names = B.List()
        Say(#names > 0 and (T("campanas: %s. Para apagarlas: /equipo campana off", "bells: %s. To turn them off: /equipo bell off")):format(table.concat(names, ", "))
            or T("no hay campanas encendidas.", "no bells on."))
    end
end

local ev = CreateFrame("Frame")
pcall(ev.RegisterEvent, ev, "PLAYER_LOGIN")
ev:SetScript("OnEvent", function()
    C_Timer.NewTicker(1, B.Tick)
    C_Timer.After(5, function() if next(Bells()) then B.Command("") end end)
end)
