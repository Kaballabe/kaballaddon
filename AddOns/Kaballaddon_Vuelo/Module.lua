-- Plan de Vuelo: arranque y registro en Kaballaddon (página del módulo, órdenes y novedades).
local ADDON, ns = ...
local K = Kaballaddon
local L = function(s) return ns.L(s) end

local function OnOff(v) return v and L("sí") or L("no") end

-- texto corto de cada opción: "Puntos en el mapa: sí"
local LABEL = { unknown = "Puntos en el mapa", times = "Tiempos de vuelo", counter = "Cuenta atrás", minimap = "Botón en el minimapa" }
local function Label(opt) return L(LABEL[opt]) .. ": " .. OnOff(ns.db.opts[opt]) end

function ns.ToggleOpt(opt)
    ns.db.opts[opt] = not ns.db.opts[opt]
    if opt == "unknown" then ns.RefreshMap() end
    if opt == "minimap" then ns.ShowMinimapButton(ns.db.opts.minimap) end
    if K.RefreshMain then K.RefreshMain() end
end
local function Toggle(opt) ns.ToggleOpt(opt); ns.Print(Label(opt)) end

-- Frequent Flier: detectado solo o marcado a mano (por personaje)
local function FlierLabel()
    local has, auto = ns.HasFlier()
    if auto then return L("Frequent Flier: sí (detectado)") end
    return L("Frequent Flier") .. ": " .. OnOff(has)
end
local function ToggleFlier()
    local _, auto = ns.HasFlier()
    if auto then return end -- detectado: no hace falta marcarlo
    ns.char.flier = not ns.char.flier or nil
    if K.RefreshMain then K.RefreshMain() end
end

local function Report()
    local known = ns.CountKnown()
    local total = ns.CountTimes()
    ns.Print((L("versión %s · puntos conocidos %d · vuelos medidos %d · mapa %s · tiempos %s · cuenta atrás %s")):format(
        ns.VERSION, known, total, OnOff(ns.db.opts.unknown), OnOff(ns.db.opts.times), OnOff(ns.db.opts.counter)))
end

local function Slash(msg)
    local cmd = (msg or ""):lower():match("^(%S*)")
    if cmd == "mapa" or cmd == "map" then Toggle("unknown")
    elseif cmd == "tiempos" or cmd == "times" then Toggle("times")
    elseif cmd == "cuenta" or cmd == "countdown" then Toggle("counter")
    elseif cmd == "minimapa" or cmd == "minimap" then Toggle("minimap")
    elseif cmd == "mover" or cmd == "move" then ns.ToggleMove()
    elseif cmd == "flier" or cmd == "talento" then ToggleFlier(); ns.Print(FlierLabel())
    elseif cmd == "informe" or cmd == "report" then Report()
    elseif cmd == "" then K.ShowMain("mod:vuelo")
    else ns.Print(L("/kb vuelo · mapa · tiempos · cuenta · minimapa · mover · talento · informe")) end
end

K.TITLES.vuelo = K.TITLES.vuelo or { "Plan de Vuelo", "Flight Plan" }

K.RegisterModule({
    key = "vuelo", title = "Plan de Vuelo", folder = ADDON, version = ns.VERSION,
    icon = ns.ICON,
    desc = {
        "Los puntos de vuelo que te faltan en el mapa, cuánto dura cada vuelo en el mapa del maestro de vuelo y una cuenta atrás mientras vuelas.",
        "Missing flight points on the map, how long each flight takes on the flight master map, and a countdown while you fly.",
    },
    status = function()
        local known, missing = ns.CountKnown()
        local total, mine, net = ns.CountTimes()
        return {
            ns.Scanned() and (L("Puntos de vuelo conocidos: %d · por descubrir en tu facción: %d")):format(known, missing)
                or L("Aún no sé qué puntos de vuelo tienes: habla con cualquier maestro de vuelo."),
            (L("Vuelos medidos: %d (tuyos %d, de la hermandad %d)")):format(total, mine, net),
        }
    end,
    actions = function()
        return {
            { text = Label("unknown"), keepOpen = true, func = function() ns.ToggleOpt("unknown") end,
                tip = L("Pone en el mapa del mundo, con el icono del maestro de vuelo, los puntos de vuelo de tu facción que aún no has descubierto.") },
            { text = Label("times"), keepOpen = true, func = function() ns.ToggleOpt("times") end,
                tip = L("Al hablar con un maestro de vuelo, encima de cada destino sale cuánto se tarda.") },
            { text = Label("counter"), keepOpen = true, func = function() ns.ToggleOpt("counter") end,
                tip = L("Mientras vuelas, encima de tu personaje sale el tiempo que falta para llegar.") },
            { text = FlierLabel(), keepOpen = true, func = ToggleFlier,
                tip = L("Talento de Legado «Frequent Flier»: tu grifo vuela un 20% más rápido y los tiempos se ajustan. Se busca solo; si no lo detecta y lo tienes, márcalo aquí.") },
            { text = L("Mover cuenta atrás"), func = function() ns.ToggleMove() end,
                tip = L("Enseña la cuenta atrás para que la arrastres donde quieras. Al soltarla se queda fijada.") },
            { text = Label("minimap"), keepOpen = true, func = function() ns.ToggleOpt("minimap") end,
                tip = L("El hipogrifo del minimapa. Con Kaballaddon puedes abrirlo todo desde la caballa y quitar este botón.") },
        }
    end,
    slash = Slash,
    report = Report,
    menu = function()
        return {
            { text = L("Opciones de Plan de Vuelo"), func = function() K.ShowMain("mod:vuelo") end },
        }
    end,
    changelog = {
        {
            v = "1.1.1", d = "2026-12-15",
            items = {
                { "M", "En la lista de AddOns sale como «Plan de Vuelo», dentro de Kaballaddon, sin repetir «Kaballaddon ·» delante.", "In the AddOns list it shows as \"Flight Plan\" under Kaballaddon, without repeating \"Kaballaddon ·\" in front." },
            },
        },
        {
            v = "1.1.0", d = "2026-12-13",
            items = {
                { "N", "Tiene en cuenta el talento de Legado «Frequent Flier» (vuelas un 20% más rápido): los tiempos del mapa de vuelo y la cuenta atrás se ajustan. Se detecta solo y, si no, se marca en la página de Plan de Vuelo.",
                    "Takes the Legacy talent «Frequent Flier» into account (you fly 20% faster): flight map times and the countdown adjust. It's detected automatically, or you can tick it in the Flight Plan page." },
                { "M", "Quien tenga el talento comparte sus vuelos como si no lo tuviera, así los tiempos de la hermandad siguen valiendo para todos.",
                    "Whoever has the talent shares their flights as if they didn't, so guild times stay right for everyone." },
                { "A", "La cuenta atrás del vuelo ya no se queda parada ni sube en las curvas: baja siempre segundo a segundo y se reajusta al pasar cada parada.",
                    "The flight countdown no longer stalls or goes up on bends: it always ticks down second by second and readjusts as you pass each stop." },
            },
        },
        {
            v = "1.0.0", d = "2026-12-13",
            items = {
                { "N", "Llega Plan de Vuelo: en el mapa del mundo salen, con el icono del maestro de vuelo, los puntos de vuelo de tu facción que aún no has descubierto (se enciende en su página o con clic derecho en su botón).",
                    "Flight Plan arrives: the world map shows, with the flight master icon, the flight points of your faction you haven't discovered yet (turn it on in its page or by right-clicking its button)." },
                { "N", "En el mapa del maestro de vuelo, encima de cada destino sale cuánto se tarda (con «~» si es calculado por la distancia), y al pasar el ratón, «Plan de Vuelo: 5:22».",
                    "On the flight master map, how long it takes shows above each destination (with «~» if estimated from the distance), and on hover, «Flight Plan: 5:22»." },
                { "N", "Mientras vuelas, encima de tu personaje sale una cuenta atrás hasta el destino (y, en pequeño, hasta la siguiente parada si las hay). Se puede mover.",
                    "While flying, a countdown to your destination shows above your character (and, smaller, to the next stop if there are any). It can be moved." },
                { "N", "Su propio botón en el minimapa (el hipogrifo): clic, su página; clic derecho, puntos en el mapa sí/no. Viene apagado: se enciende en esta página.",
                    "Its own minimap button (the hippogryph): click, its page; right-click, map points on/off. Off by default: turn it on from this page." },
                { "N", "Cada vuelo que haces se mide y se comparte con la hermandad, así los tiempos son cada vez más exactos.",
                    "Every flight you take is measured and shared with the guild, so times get more accurate over time." },
            },
        },
    },
})

---------------------------------------------------------------------------
-- Arranque
---------------------------------------------------------------------------
local f = CreateFrame("Frame")
f:RegisterEvent("ADDON_LOADED")
f:RegisterEvent("PLAYER_LOGIN")
f:SetScript("OnEvent", function(_, event, name)
    if event == "ADDON_LOADED" and name == ADDON then
        K.Safe("vuelo base", ns.InitDB)
    elseif event == "PLAYER_LOGIN" then
        if not ns.db then K.Safe("vuelo base", ns.InitDB) end
        K.Safe("vuelo red", ns.InitNet)
        K.Safe("vuelo mapa", ns.InitMap)
        K.Safe("vuelo taxi", ns.InitTaxi)
        K.Safe("vuelo minimapa", ns.InitMinimap)
        SLASH_KBVUELO1 = "/vuelo"
        SlashCmdList.KBVUELO = function(msg) K.Safe("vuelo orden", Slash, msg) end
    end
end)
