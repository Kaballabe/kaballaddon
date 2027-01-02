-- Prueba de Plan de Vuelo en el simulador: puntos conocidos, tiempo de cada destino, cuenta atrás y vuelo medido.
-- Uso: texlua tools/simulador/prueba_vuelo.lua  (o lua5.1)
local HERE = (arg[0]:match("(.*[/\\])") or "./")
package.path = HERE .. "?.lua;" .. package.path
local W = require("wow")
local ROOT = arg[1] or (HERE .. "../../AddOns")
local fails, checks = 0, 0
local function ok(cond, msg)
    checks = checks + 1
    if not cond then fails = fails + 1; print("FALLO: " .. msg) else print("ok   " .. msg) end
end

-- Mundo de prueba: tres puntos de la Alianza (Ventormenta, Villa del Lago, Villa Oscura), uno de la Horda
-- y uno sin descubrir (Colina del Centinela). Cada uno en el centro de su mapa (salvo Ventormenta).
local NODES = {
    [1429] = { { nodeID = 2, name = "Ventormenta, Elwynn", faction = 2, position = { x = 0.4, y = 0.4 } } },
    [1433] = { { nodeID = 5, name = "Villa del Lago, Montañas Crestagrana", faction = 2, position = { x = 0.5, y = 0.5 } },
        { nodeID = 99, name = "Pueblo Horda, Montañas", faction = 1, position = { x = 0.2, y = 0.2 } } },
    [1431] = { { nodeID = 12, name = "Villa Oscura, Bosque del Ocaso", faction = 2, position = { x = 0.5, y = 0.5 } } },
    [1436] = { { nodeID = 4, name = "Colina del Centinela, Páramos de Poniente", faction = 2, position = { x = 0.5, y = 0.5 } } },
}
_G.C_TaxiMap = { GetTaxiNodesForMap = function(m) return NODES[m] or {} end }
C_Map.GetMapChildrenInfo = function(c)
    if c ~= 1415 then return {} end
    return { { mapID = 1429 }, { mapID = 1433 }, { mapID = 1431 }, { mapID = 1436 } }
end
-- Mapa del maestro de vuelo en Ventormenta: Villa Oscura pasa por Villa del Lago
local TAXI = {
    { name = "Ventormenta, Elwynn", kind = "CURRENT", x = 0.40, y = 0.60 },
    { name = "Villa del Lago, Montañas Crestagrana", kind = "REACHABLE", x = 0.55, y = 0.70 },
    { name = "Villa Oscura, Bosque del Ocaso", kind = "REACHABLE", x = 0.45, y = 0.80 },
    { name = "Colina del Centinela, Páramos de Poniente", kind = "NONE", x = 0.30, y = 0.80 },
}
local HOPS = { [2] = { { 1, 2 } }, [3] = { { 1, 2 }, { 2, 3 } } }
_G.NumTaxiNodes = function() return #TAXI end
_G.TaxiNodeName = function(i) return TAXI[i].name end
_G.TaxiNodeGetType = function(i) return TAXI[i].kind end
_G.TaxiNodePosition = function(i) return TAXI[i].x, TAXI[i].y end
_G.GetNumRoutes = function(i) return #(HOPS[i] or {}) end
_G.TaxiGetSrcX = function(i, h) return TAXI[HOPS[i][h][1]].x end
_G.TaxiGetSrcY = function(i, h) return TAXI[HOPS[i][h][1]].y end
_G.TaxiGetDestX = function(i, h) return TAXI[HOPS[i][h][2]].x end
_G.TaxiGetDestY = function(i, h) return TAXI[HOPS[i][h][2]].y end
_G.TakeTaxiNode = function() end
_G.UnitOnTaxi = function() return W.onTaxi or false end
_G.ERR_NEWTAXIPATH = "Nueva ruta de vuelo descubierta"

W.Load(ROOT, "Kaballaddon")
local K = Kaballaddon
local V = W.Load(ROOT, "Kaballaddon_Vuelo")
W.Fire("PLAYER_LOGIN")
W.Advance(5)
ok(#W.errors == 0, "carga sin errores (" .. #W.errors .. ")")
ok(K.Module("vuelo") and K.TitleOf("vuelo") == "Plan de Vuelo", "registrado como Plan de Vuelo")

-- nodos del juego
local all = V.AllNodes()
ok(#all.list == 4, "4 puntos de la Alianza (sin el de la Horda): " .. #all.list)
ok(V.Node("ventormenta, elwynn") and V.Node("Ventormenta, Elwynn").wx ~= nil, "posición en el mundo de cada punto")
ok(not V.Scanned(), "antes de hablar con un maestro de vuelo no se sabe cuáles tienes")

-- abrir el mapa de vuelo
W.Fire("TAXIMAP_OPENED")
W.Advance(1)
ok(V.Known("Ventormenta, Elwynn") and V.Known("Villa Oscura, Bosque del Ocaso"), "apunta los puntos conocidos")
ok(not V.Known("Colina del Centinela, Páramos de Poniente"), "el que no tienes queda sin descubrir")
local known, missing = V.CountKnown()
ok(known == 3 and missing == 1, ("conocidos %d, por descubrir %d"):format(known, missing))

-- tiempo calculado de una ruta con parada
local route = { "Ventormenta, Elwynn", "Villa del Lago, Montañas Crestagrana", "Villa Oscura, Bosque del Ocaso" }
local s, measured = V.RouteTime(route)
ok(s and s > 10 and not measured, "tiempo calculado por la distancia: " .. tostring(s and V.Clock(s)))

-- página del módulo
local st = K.Module("vuelo").status()
ok(st[1]:find("3") and st[1]:find("1"), "la página dice conocidos y por descubrir: " .. st[1])
-- los botones se buscan por su texto: así, añadir otro no rompe la prueba
local function Button(pat)
    for _, a in ipairs(K.Module("vuelo").actions()) do if a.text:find(pat, 1, true) then return a end end
    return { text = "(no está: " .. pat .. ")", func = function() end }
end
ok(#K.Module("vuelo").actions() == 6, "6 botones en la página")
ok(V.db.opts.unknown == false, "de serie, sin puntos en el mapa")
ok(K.Module("vuelo").actions()[1].text == "Puntos en el mapa: no", "botones con texto corto: " .. K.Module("vuelo").actions()[1].text)
ok(V.db.opts.minimap == false and not (_G.KbVueloMinimapButton and KbVueloMinimapButton:IsShown()), "de serie, sin botón en el minimapa")
ok(Button("inimapa").text:find(": no", 1, true), "su botón dice «no»: " .. Button("inimapa").text)
Button("inimapa").func()
ok(_G.KbVueloMinimapButton and KbVueloMinimapButton:IsShown(), "el botón del minimapa se puede poner")
Button("inimapa").func()
ok(not KbVueloMinimapButton:IsShown(), "y quitar")
ok(V.Clock(75 * 60) == "75:00", "más de una hora se cuenta en minutos: " .. V.Clock(75 * 60))
-- mover la cuenta atrás: al soltarla se queda fijada y se esconde
V.ToggleMove()
ok(KbVueloCounter:IsShown(), "al moverla se enseña")
KbVueloCounter._scripts.OnDragStop(KbVueloCounter)
ok(not KbVueloCounter:IsShown() and not KbVueloCounter.moving, "al soltarla se fija y se esconde")

-- despegar hacia Villa Oscura, volar y aterrizar
local ticker
for _, f in ipairs(W.frames) do if f._scripts.OnUpdate and not f._name then ticker = f end end
local function Tick(sec) for _ = 1, math.floor(sec / 0.25) do W.Advance(0.25); ticker._scripts.OnUpdate(ticker, 0.25) end end
W.map = 1429
TakeTaxiNode(3)
W.onTaxi = true
Tick(2)
local c = _G.KbVueloCounter
ok(c and c:IsShown(), "sale la cuenta atrás al despegar")
ok(c and c.title:GetText():find("Villa Oscura"), "en grande, el destino: " .. tostring(c and c.title:GetText()))
ok(c and c.sub:GetText():find("Villa del Lago"), "en pequeño, la siguiente parada: " .. tostring(c and c.sub:GetText()))
W.map = 1433   -- pasa por Villa del Lago
Tick(1)
ok(c.title:GetText():find("Villa Oscura") and c.sub:GetText() == "", "pasada la parada, solo queda el destino")
W.map = 1431   -- llega a Villa Oscura
Tick(90)
W.onTaxi = false
Tick(1)
ok(not c:IsShown(), "al aterrizar se quita la cuenta atrás")
local ms = V.Measured("Ventormenta, Elwynn", "Villa Oscura, Bosque del Ocaso")
ok(ms and ms > 80 and ms < 100, "vuelo medido y guardado: " .. tostring(ms))
ok(select(2, V.RouteTime(route)), "el tiempo de esa ruta ya es medido")
local shared = false
for _, m in ipairs(W.sent or {}) do if tostring(m[2]):find("^v\tT") then shared = true end end
ok(shared, "el vuelo se comparte con la hermandad")

-- un compañero mide otro vuelo
V.SaveTime("Ventormenta, Elwynn", "Villa del Lago, Montañas Crestagrana", 75, "Ana")
local s2, m2, t2 = V.RouteTime({ "Ventormenta, Elwynn", "Villa del Lago, Montañas Crestagrana" })
ok(s2 == 75 and m2 and t2.net == "Ana", "guarda el tiempo de un compañero")
V.SaveTime("Ventormenta, Elwynn", "Villa Oscura, Bosque del Ocaso", 300, "Ana")
ok(V.Measured("Ventormenta, Elwynn", "Villa Oscura, Bosque del Ocaso") < 100, "lo de un compañero no pisa lo que has medido tú")

-- descubrir un punto nuevo
W.map = 1436
W.Fire("UI_INFO_MESSAGE", 0, "Nueva ruta de vuelo descubierta")
W.Advance(1)
ok(V.Known("Colina del Centinela, Páramos de Poniente"), "al descubrir un punto se apunta solo")

-- en inglés
K.lang = "en"
ok(K.Module("vuelo").actions()[1].text == "Map points: off", "botones en inglés: " .. K.Module("vuelo").actions()[1].text)
K.lang = "es"

ok(#W.errors == 0, "sin errores al final (" .. #W.errors .. ")")
print(("\n%d comprobaciones, %d fallos"):format(checks, fails))
os.exit(fails == 0 and 0 or 1)
