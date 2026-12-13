-- Plan de Vuelo: el mapa del maestro de vuelo (tiempo encima de cada destino) y la cuenta atrás al volar.
--
-- Al abrir el mapa se calcula la ruta de cada destino (con sus paradas) y su tiempo: medido si alguien ya
-- hizo ese vuelo, o calculado por la distancia. Al despegar se apunta la ruta; mientras dura el vuelo,
-- encima del personaje sale lo que falta hasta el siguiente punto, y al aterrizar se guarda lo que ha
-- tardado (y se comparte con la hermandad).
local ADDON, ns = ...
local K = Kaballaddon
local L = function(s) return ns.L(s) end

local routes = {}      -- [índice del destino] = { names = {origen, ..., destino}, segs = {unidades}, units, key }
local labels = {}
local pending, flight

---------------------------------------------------------------------------
-- Rutas en el mapa de vuelo
---------------------------------------------------------------------------
local function Call(fn, ...)
    if type(fn) ~= "function" then return nil end
    local res = { pcall(fn, ...) }
    if res[1] then return unpack(res, 2) end
end

local function Aspect()
    if TaxiMap and TaxiMap.GetHeight and TaxiMap:GetHeight() > 0 then return TaxiMap:GetWidth() / TaxiMap:GetHeight() end
    return 1
end

local function Dist(ax, ay, bx, by, aspect)
    local dx, dy = (ax - bx) * aspect, ay - by
    return math.sqrt(dx * dx + dy * dy)
end

local function BuildRoutes()
    routes = {}
    local n = tonumber(Call(NumTaxiNodes)) or 0
    local nodes, origin = {}, nil
    for i = 1, n do
        local x, y = Call(TaxiNodePosition, i)
        local name = Call(TaxiNodeName, i)
        local kind = Call(TaxiNodeGetType, i)
        if type(name) == "string" and K.IsSecret(name) then name = nil end
        nodes[i] = { x = tonumber(x), y = tonumber(y), name = name, kind = kind }
        if kind == "CURRENT" then origin = i end
    end
    if not origin then return end
    local aspect = Aspect()
    local here = ns.Node(nodes[origin].name)
    local key = "c" .. tostring(here and here.cont or "?")
    local function Nearest(x, y)
        local best, bestD
        for i, nd in pairs(nodes) do
            if nd.x and nd.name then
                local d = Dist(x, y, nd.x, nd.y, aspect)
                if not bestD or d < bestD then best, bestD = i, d end
            end
        end
        return best
    end
    for i, nd in pairs(nodes) do
        if nd.kind == "REACHABLE" and nd.name then
            local r = { names = { nodes[origin].name }, segs = {}, units = 0, key = key }
            local hops = tonumber(Call(GetNumRoutes, i)) or 0
            for h = 1, hops do
                local sx, sy = Call(TaxiGetSrcX, i, h), Call(TaxiGetSrcY, i, h)
                local dx, dy = Call(TaxiGetDestX, i, h), Call(TaxiGetDestY, i, h)
                if sx and sy and dx and dy then
                    local u = Dist(sx, sy, dx, dy, aspect)
                    r.segs[#r.segs + 1] = u
                    r.units = r.units + u
                    local stop = Nearest(dx, dy)
                    if stop and nodes[stop].name ~= r.names[#r.names] then r.names[#r.names + 1] = nodes[stop].name end
                end
            end
            if r.names[#r.names] ~= nd.name then r.names[#r.names + 1] = nd.name end
            if #r.segs == 0 and nd.x and nodes[origin].x then
                r.units = Dist(nodes[origin].x, nodes[origin].y, nd.x, nd.y, aspect)
                r.segs[1] = r.units
            end
            routes[i] = r
        end
    end
end

local function TimeText(r)
    local s, measured, t = ns.RouteTime(r.names, r.units, r.key)
    if not s then return nil end
    return measured and ns.Clock(s) or ("~" .. ns.Clock(s)), measured, s, t
end

---------------------------------------------------------------------------
-- Tiempo encima de cada destino
---------------------------------------------------------------------------
local function HideLabels() for _, l in pairs(labels) do l:Hide() end end

local function Label(button)
    local l = labels[button]
    if l then return l end
    l = button:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    local font = l:GetFont()
    l:SetFont(font, 11, "OUTLINE")
    l:SetPoint("BOTTOM", button, "TOP", 0, 1)
    labels[button] = l
    return l
end

local function DrawLabels()
    HideLabels()
    if not ns.db.opts.times then return end
    for i, r in pairs(routes) do
        local button = _G["TaxiButton" .. i]
        if button and button:IsShown() then
            local text, measured = TimeText(r)
            if text then
                local l = Label(button)
                l:SetText(text)
                l:SetTextColor(1, 1, 1)      -- en blanco; con «~» si es calculado
                l:Show()
            end
        end
    end
end

local function OnTaxiOpened()
    ns.ScanTaxi()
    BuildRoutes()
    K.After(0, DrawLabels)    -- los botones del mapa se colocan al enseñarse la ventana
end

-- Al pasar el ratón por un destino: su tiempo en la ficha
local function OnButtonEnter(button)
    if not (ns.db and ns.db.opts.times and button and button.GetID) then return end
    local r = routes[button:GetID()]
    if not r then return end
    local _, measured, s, t = TimeText(r)
    if not s then return end
    -- como «Plan de Equipo: +12%»: el nombre del plan en su color y el tiempo
    local note
    if measured then
        note = t and t.net and L("medido por la hermandad") or (L("medido %d veces")):format(t and t.n or 1)
    else
        note = L("calculado")
    end
    if ns.HasFlier() then note = note .. ", " .. L("con Frequent Flier") end
    GameTooltip:AddLine(("|cff%s%s:|r |cffffffff%s%s|r |cff999999(%s)|r"):format(ns.COLOR, K.TitleOf("vuelo"),
        measured and "" or "~", ns.Clock(s), note))
    GameTooltip:Show()
end

---------------------------------------------------------------------------
-- Cuenta atrás encima del personaje
---------------------------------------------------------------------------
local counter
local function Counter()
    if counter then return counter end
    local f = CreateFrame("Frame", "KbVueloCounter", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    f:SetSize(150, 44)
    f:SetFrameStrata("MEDIUM")
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    local pos = ns.db.counterPos
    if pos then f:SetPoint("CENTER", UIParent, "CENTER", pos[1], pos[2]) else f:SetPoint("CENTER", UIParent, "CENTER", 0, 170) end
    local function Font(size, r, g, b)
        local t = K.Text(f, size, r, g, b)
        t:SetFont(t:GetFont(), size, "OUTLINE")
        t:SetJustifyH("CENTER")
        return t
    end
    f.title = Font(10, 1, 0.82, 0)      -- el amarillo de siempre
    f.title:SetPoint("TOP", 7, -3)
    f.icon = f:CreateTexture(nil, "ARTWORK")
    f.icon:SetSize(14, 14)
    f.icon:SetTexture(ns.ICON)
    f.icon:SetPoint("RIGHT", f.title, "LEFT", -3, 0)
    f.clock = Font(17, 1, 1, 1)
    f.clock:SetPoint("TOP", f.title, "BOTTOM", -7, -1)
    f.sub = Font(9, 0.8, 0.8, 0.8)
    f.sub:SetPoint("TOP", f.clock, "BOTTOM", 0, -1)
    f:SetScript("OnDragStart", function(self) self:StartMoving() end)
    f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local cx, cy = self:GetCenter()
        local ux, uy = UIParent:GetCenter()
        local s = self:GetEffectiveScale() / UIParent:GetEffectiveScale()
        ns.db.counterPos = { math.floor(cx * s - ux + 0.5), math.floor(cy * s - uy + 0.5) }
        self:ClearAllPoints()
        self:SetPoint("CENTER", UIParent, "CENTER", ns.db.counterPos[1], ns.db.counterPos[2])
        ns.LockCounter()      -- al soltarla queda fijada (y se quita si no estás volando)
    end)
    f:SetScript("OnMouseUp", function(_, button) if button == "RightButton" then ns.LockCounter() end end)
    f:Hide()
    counter = f
    return f
end

-- Fijar la cuenta atrás: sin fondo, sin ratón y, si no estás volando, escondida
function ns.LockCounter()
    local f = Counter()
    f.moving = false
    f:EnableMouse(false)
    if f.SetBackdrop then f:SetBackdrop(nil) end
    if not flight then f:Hide() end
end

-- Mover la cuenta atrás: se enseña con fondo y se arrastra; al soltarla (o con otro clic) queda fijada
function ns.ToggleMove()
    local f = Counter()
    if f.moving then ns.LockCounter(); return end
    f.moving = true
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    if f.SetBackdrop then
        f:SetBackdrop({ bgFile = "Interface\\Tooltips\\UI-Tooltip-Background", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
            edgeSize = 12, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
        f:SetBackdropColor(0, 0, 0, 0.6)
        f:SetBackdropBorderColor(0.83, 0.63, 0.09, 0.95)
    end
    if not flight then
        f.title:SetText(L("Arrástrame"))
        f.clock:SetText("1:23")
        f.sub:SetText("")
    end
    f:Show()
end

-- Cuánto dura cada tramo (de una parada a la siguiente): el total repartido según lo largo de cada tramo
-- (en yardas si sabemos dónde están las paradas; si no, según el mapa de vuelos).
local function SegmentTimes(fl)
    local n = #fl.names - 1
    local lens, sum = {}, 0
    for i = 1, n do
        local d = ns.Yards(ns.Node(fl.names[i]), ns.Node(fl.names[i + 1]))
        if not d then lens = nil break end
        lens[i] = d
        sum = sum + d
    end
    if not lens or sum <= 0 then
        lens, sum = {}, 0
        for i = 1, n do
            lens[i] = math.max((fl.segs and fl.segs[i]) or 1, 0.0001)
            sum = sum + lens[i]
        end
    end
    local out = {}
    for i = 1, n do out[i] = lens[i] / sum * fl.total end
    return out
end

-- El reloj cuenta siempre hacia abajo con el tiempo real. La posición solo sirve para saber cuándo pasas
-- una parada, y entonces se reajusta lo que falta. (Antes se medía la distancia en línea recta, y como el
-- grifo da curvas el contador se quedaba parado o subía.)
local function Remaining()
    local now = GetTime()
    local names, segT = flight.names, flight.segT
    local me = ns.PlayerWorld()
    if me then
        while flight.next < #names do
            local d = ns.Yards(me, ns.Node(names[flight.next]))
            if not d then break end
            flight.minD = math.min(flight.minD or d, d)
            if d < 120 or (flight.minD < 500 and d > flight.minD + 150) then
                flight.next = flight.next + 1
                flight.minD = nil
                flight.segStart = now
            else
                break
            end
        end
    end
    -- sin posiciones, pasamos de parada cuando se acaba el tiempo del tramo (con posiciones, si llevamos
    -- medio minuto de más y no la hemos visto pasar)
    local grace = me and 30 or 0
    while flight.next < #names and now - flight.segStart >= segT[flight.next - 1] + grace do
        flight.segStart = flight.segStart + segT[flight.next - 1]
        flight.next = flight.next + 1
        flight.minD = nil
    end
    local toNext = segT[flight.next - 1] - (now - flight.segStart)
    local rest = toNext
    for i = flight.next, #names - 1 do rest = rest + segT[i] end
    return math.max(toNext, 0), math.max(rest, 0)
end

local function UpdateCounter()
    local f = Counter()
    if not ns.db.opts.counter then f:Hide(); return end
    local toNext, rest = Remaining()
    local names = flight.names
    -- en grande, lo que falta hasta el destino; en pequeño, hasta la siguiente parada (si la hay)
    f.title:SetText((L("Hacia %s")):format(ns.Place(names[#names])))
    f.clock:SetText(ns.Clock(rest))
    if flight.next < #names then
        f.sub:SetText((L("Siguiente parada %s: %s")):format(ns.Place(names[flight.next]), ns.Clock(toNext)))
    else
        f.sub:SetText("")
    end
    f:Show()
end

---------------------------------------------------------------------------
-- Despegar, volar, aterrizar
---------------------------------------------------------------------------
local function OnTakeTaxi(index)
    local r = routes[index]
    if not r then return end
    local s = ns.RouteTime(r.names, r.units, r.key)
    pending = { names = r.names, segs = r.segs, units = r.units, key = r.key, total = s or 60, at = GetTime() }
end

local function Land()
    local fl = flight
    flight = nil
    if counter and not counter.moving then counter:Hide() end
    local sec = GetTime() - fl.start
    local from, to = fl.names[1], fl.names[#fl.names]
    -- solo vale si has llegado al destino (y no te han bajado antes)
    local me, dest = ns.PlayerWorld(), ns.Node(to)
    local d = ns.Yards(me, dest)
    if d and d > 400 then return end
    if sec < 5 then return end
    -- se guarda y se comparte "sin talento": con Frequent Flier has tardado 1/1,2 de lo normal
    local base = sec * ns.SpeedFactor()
    ns.SaveTime(from, to, base)
    ns.Learn(fl.names, base, fl.units, fl.key)
    ns.Share(from, to, base)
    ns.Print((L("vuelo de %s a %s: %s.")):format(ns.Place(from), ns.Place(to), ns.Clock(sec)))
end

local ticker, acc = CreateFrame("Frame"), 0
ticker:SetScript("OnUpdate", function(_, elapsed)
    acc = acc + elapsed
    if acc < 0.2 then return end
    acc = 0
    if not (pending or flight) then return end
    local onTaxi = UnitOnTaxi and UnitOnTaxi("player")
    if pending and onTaxi and not flight then
        flight = pending
        pending = nil
        flight.start = GetTime()
        flight.next = 2
        flight.segStart = flight.start
        flight.segT = SegmentTimes(flight)
    elseif pending and GetTime() - pending.at > 15 then
        pending = nil
    end
    if flight then
        if onTaxi then K.Safe("vuelo cuenta", UpdateCounter) else K.Safe("vuelo aterrizar", Land) end
    end
end)

function ns.InitTaxi()
    K.Safe("vuelo talento", ns.DetectFlier)
    local detectAt = 0
    for _, e in ipairs({ "SPELLS_CHANGED", "LEARNED_SPELL_IN_TAB", "PLAYER_ENTERING_WORLD" }) do
        K.On(e, function()
            if GetTime() - detectAt < 2 then return end
            detectAt = GetTime()
            K.After(1, function() K.Safe("vuelo talento", ns.DetectFlier) end)
        end)
    end
    K.On("TAXIMAP_OPENED", OnTaxiOpened)
    K.On("TAXIMAP_CLOSED", HideLabels)
    if type(TakeTaxiNode) == "function" then
        hooksecurefunc("TakeTaxiNode", function(i) K.Safe("vuelo despegar", OnTakeTaxi, i) end)
    end
    if type(TaxiNodeOnButtonEnter) == "function" then
        hooksecurefunc("TaxiNodeOnButtonEnter", function(b) K.Safe("vuelo ficha", OnButtonEnter, b) end)
    end
    K.On("UI_INFO_MESSAGE", function(a, b)
        local msg = type(b) == "string" and b or a
        if ERR_NEWTAXIPATH and msg == ERR_NEWTAXIPATH then K.After(0.5, ns.Discovered) end
    end)
    -- si se recarga en pleno vuelo, no hay ruta: no sale la cuenta atrás hasta el siguiente vuelo
end
