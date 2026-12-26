-- Prueba de las rutas dibujadas de Plan de Oficios: lua5.1 (o texlua) tools/simulador/prueba_rutas.lua
local HERE = (arg[0]:match("(.*[/\\])") or "./")
package.path = HERE .. "?.lua;" .. package.path
local W = require("wow")
local ROOT = arg[1] or (HERE .. "../../AddOns")
local fails, checks = 0, 0
local function ok(cond, msg)
    checks = checks + 1
    if not cond then fails = fails + 1; print("FALLO: " .. msg) else print("ok   " .. msg) end
end

W.class, W.race, W.level, W.map = "WARRIOR", "Human", 50, 1416
local me, guildName = "Seladrin", "Kaballabe"
_G.UnitName = function(u) if u == "player" then return me end end
_G.GetGuildInfo = function() return guildName end

-- un mapa grande de mentira: 1000 x 1000, el ratón en W.cx, W.cy
local ALTERAC, OTRA = 1416, 1443
local viewed = ALTERAC
local canvas = CreateFrame("Frame"); canvas:SetSize(1000, 1000)
local wm = CreateFrame("Frame", "WorldMapFrame")
wm.ScrollContainer = CreateFrame("Frame", nil, wm)
local prov
_G.MapCanvasDataProviderMixin = { OnAdded = function(self, map) self.map = map end, GetMap = function(self) return self.map end }
_G.CreateFromMixins = function(m) local t = {}; for k, v in pairs(m) do t[k] = v end; return t end
function wm:AddDataProvider(p) prov = p; p:OnAdded(self) end
function wm:GetCanvas() return canvas end
function wm:GetMapID() return viewed end
function wm:GetCanvasScale() return 1 end

W.Load(ROOT, "Kaballaddon")
local Ofi = W.Load(ROOT, "Kaballaddon_Oficios")
W.Fire("PLAYER_LOGIN"); W.Fire("PLAYER_ENTERING_WORLD", true, false)
W.Advance(40)
ok(#W.errors == 0 and #Ofi.db.errors == 0, "carga sin errores")
ok(prov and Ofi.routePanel and Ofi.routeButton, "botón y ventana de rutas creados")
if not (prov and Ofi.routePanel) then os.exit(1) end
local o = Ofi.mapOverlay
o._w, o._h = 1000, 1000
rawset(o, "GetLeft", function() return 0 end)
rawset(o, "GetTop", function() return 1000 end)
_G.GetCursorPosition = function() return W.cx or 0, W.cy or 0 end

local function View(map) viewed = map; prov:RefreshAllData() end
local function Lines()
    prov:RefreshAllData()
    return prov.lines.used
end
-- clic en el mapa, en % (0-100)
local function Click(x, y, button)
    W.cx, W.cy = x * 10, 1000 - y * 10
    Ofi.routeCatcher:GetScript("OnClick")(Ofi.routeCatcher, button or "LeftButton")
    W.Advance(1)
end
local P = Ofi.routePanel

-- 0. El botón, debajo de los iconos que haya a la izquierda (3 de 32 cada 38)
do
    local sc = wm.ScrollContainer
    sc._w, sc._h = 1000, 700
    rawset(sc, "GetLeft", function() return 0 end); rawset(sc, "GetTop", function() return 700 end)
    for i = 0, 2 do
        local b = CreateFrame("Button", nil, wm); b:SetSize(32, 32)
        rawset(b, "GetCenter", function() return 18, 700 - 18 - 38 * i end)
    end
    local y
    rawset(Ofi.routeButton, "SetPoint", function(_, _, _, _, _, v) y = v end)
    Ofi.PlaceRouteButton()
    rawset(Ofi.routeButton, "SetPoint", nil)
    ok(y == -(18 + 76 + 16 + 4), "botón debajo del tercer icono: " .. tostring(y))
end

-- 1. Automática
Ofi.db.nodes[ALTERAC] = {}
local HERB = 3819
for i, xy in ipairs({ { 20, 20 }, { 80, 20 }, { 80, 80 }, { 20, 80 }, { 50, 50 } }) do
    Ofi.AddNode(ALTERAC, HERB, xy[1] * 100, xy[2] * 100, time(), "yo")
end
Ofi.WantedNodes = function() return { [HERB] = 1 } end
Ofi.BuildRoute()
ok(Ofi.route and #Ofi.route.order == 5 and Ofi.route.closed and Lines() == 5, "automática: vuelta cerrada como siempre")

-- 2. Dibujar con clics
View(ALTERAC)
Ofi.routeButton:GetScript("OnClick")(Ofi.routeButton)
ok(P:IsShown() and P.list:IsShown() and not Ofi.routeCatcher:IsShown(), "el botón abre la lista y el mapa sigue libre")
P.list.create:GetScript("OnClick")(P.list.create)
ok(P.editor:IsShown() and Ofi.routeTracker:IsShown(), "Crear ruta: editor abierto y atento al ratón")
rawset(wm.ScrollContainer, "IsMouseOver", function() return true end)
local function Hover(x, y)
    W.cx, W.cy = x * 10, 1000 - y * 10
    Ofi.routeTracker:GetScript("OnUpdate")(Ofi.routeTracker, 0.02)
    return Ofi.routeCatcher:IsShown()
end
local ctrl, held = false, false
_G.IsControlKeyDown = function() return ctrl end
_G.IsMouseButtonDown = function() return held end
Lines()
ok(not Hover(50, 10), "sitio vacío: el mapa se arrastra con normalidad")
ok(Hover(20.3, 20.2), "encima de un nodo: se puede pulsar")
Hover(50, 10); held = true
ok(not Hover(20, 20), "arrastrando por encima de un nodo: no se corta el arrastre")
held = false
Click(50, 10)
ok(#Ofi.RouteDraft(ALTERAC).order == 0, "clic en vacío sin Ctrl: no pone nada")
ok(not P:IsShown(), "al dibujar, la lista se quita del mapa")
Click(20.3, 20.2)
ctrl = true
ok(Hover(50, 10), "con Ctrl, también en un sitio vacío")
Click(50, 10)
ctrl = false
Click(80, 20)
Lines()
ok(Hover(50, 10), "encima de un punto de paso ya puesto: se puede pulsar")
local d = Ofi.RouteDraft(ALTERAC)
ok(#d.order == 3, "tres clics, tres puntos")
ok(d.order[1].n.k == HERB and d.order[1].n.x == 2000, "cerca de un nodo: se engancha a él")
ok(d.order[2].n.k == nil and d.order[2].n.x == 5000, "lejos de todo: punto de paso")
ok(Lines() == 2, "abierta: dos tramos")
Click(20, 20)
ok(Ofi.RouteDraft(ALTERAC).closed and Lines() == 3, "clic en el primero: cierra la vuelta")
_G.IsShiftKeyDown = function() return true end
ctrl = true
Click(50, 22)
ctrl = false
_G.IsShiftKeyDown = function() return false end
d = Ofi.RouteDraft(ALTERAC)
ok(#d.order == 4 and d.order[4].n.y == 2200, "Mayús+clic: punto en el tramo más cercano")
Click(50, 22, "RightButton")
ok(#Ofi.RouteDraft(ALTERAC).order == 3, "clic derecho en un punto: lo quita")
P.editor.undo:GetScript("OnClick")(P.editor.undo)
ok(#Ofi.RouteDraft(ALTERAC).order == 4, "Deshacer")
P.editor.undo:GetScript("OnClick")(P.editor.undo)
-- herramienta «Trazo libre»
do
    local e = P.editor
    -- con la vuelta cerrada (como está ahora) no se ponen más líneas
    local c = #Ofi.RouteDraft(ALTERAC).order
    Click(80, 80)
    ok(#Ofi.RouteDraft(ALTERAC).order == c and not Hover(80, 80), "vuelta cerrada: un clic en otro nodo no añade nada")
    e.toolFree:GetScript("OnClick")(e.toolFree)
    ok(not Ofi.RouteDraft(ALTERAC).closed, "Trazo libre con la vuelta cerrada: la abre para seguir")
    Click(20, 20)
    ok(Ofi.RouteDraft(ALTERAC).closed and e.toolNodes.selected and not Ofi.routeFrame:IsShown() and not Hover(35, 60), "cerrar la vuelta quita el trazo libre")
    e.undo:GetScript("OnClick")(e.undo)
    ok(not Ofi.RouteDraft(ALTERAC).closed and e.toolFree.selected, "deshacer el cierre: vuelve el trazo libre")
    e.undo:GetScript("OnClick")(e.undo)
    ok(Ofi.RouteDraft(ALTERAC).closed and e.toolNodes.selected, "deshacer la apertura: cerrada y sin trazo libre")
    e.toolNodes:GetScript("OnClick")(e.toolNodes)
    ok(e.toolNodes.selected and not e.toolFree.selected and not Ofi.routeFrame:IsShown(), "empieza en «Unir nodos»")
    e.toolFree:GetScript("OnClick")(e.toolFree)
    ok(e.toolFree.selected and Ofi.routeFrame:IsShown(), "Trazo libre: botón marcado y borde en el mapa")
    ok(Hover(35, 60), "Trazo libre: se puede pulsar en cualquier sitio")
    local n = #Ofi.RouteDraft(ALTERAC).order
    Click(35, 60)
    ok(#Ofi.RouteDraft(ALTERAC).order == n + 1, "un clic sin teclas pone el punto")
    Click(35, 90, "RightButton")
    ok(#Ofi.RouteDraft(ALTERAC).order == n, "clic derecho en vacío: deshace")
    View(OTRA)
    ok(not Ofi.routeFrame:IsShown(), "en otro mapa no hay borde")
    View(ALTERAC)
    e.toolNodes:GetScript("OnClick")(e.toolNodes)
    e.undo:GetScript("OnClick")(e.undo)
    ok(not Ofi.routeFrame:IsShown() and not Hover(35, 60), "Unir nodos: el mapa se vuelve a arrastrar")
end
P.editor.name:SetText("Vuelta de la señora")
P.editor.name:GetScript("OnTextChanged")(P.editor.name, true)
P.editor.colors[5]:GetScript("OnClick")(P.editor.colors[5])
-- a mitad de dibujo, otro mapa: no se pierde ni se dibuja allí
View(OTRA)
ok(not Ofi.routeTracker:IsShown() and not Ofi.routeCatcher:IsShown() and Ofi.RouteDraft(OTRA) == nil and Ofi.RouteDraft(ALTERAC), "otro mapa: el dibujo espera")
View(ALTERAC)
P.editor.save:GetScript("OnClick")(P.editor.save)
local mine = Ofi.RoutesOf(ALTERAC)
local r = mine[1]
ok(#mine == 1 and r.name == "Vuelta de la señora" and r.color == "30d5ff" and r.closed and #r.pts == 3, "guardada con nombre y color")
ok(Ofi.route.custom == r.id and Ofi.char.routePick[ALTERAC] == r.id, "y cargada: es la que se sigue")
ok(#(Ofi.RoutesOf(OTRA)) == 0, "por zonas: en otra zona no sale")
ok(Lines() == 3, "se dibuja en el mapa")
local nxt = Ofi.NextNode()
ok(nxt and Ofi.NodePoint(nxt).name, "la flecha la sigue")

-- 3. Automática y vuelta a la tuya
Ofi.LoadRoute(ALTERAC, nil)
ok(not Ofi.route.custom and #Ofi.route.order == 5, "cargar la automática")
Ofi.LoadRoute(ALTERAC, r.id)

-- 4. Compartir: lo que se manda, recibido por otro jugador
local function Sent(fn)
    W.sent = {}
    fn()
    W.Advance(40)
    local out = {}
    for _, m in ipairs(W.sent) do if m[1] == "Kaballaddon" and (m[2]:find("oficios\t") or m[2]:sub(1, 1) == "~") then out[#out + 1] = m[2] end end
    return out
end
local function Feed(list, from)
    for _, t in ipairs(list) do W.Fire("CHAT_MSG_ADDON", "Kaballaddon", t, "GUILD", from) end
    W.Advance(1)
end
ok(#Sent(function() Ofi.EditRoute(r.id); Ofi.SaveRoute() end) == 0, "sin compartir no se manda nada")
local msgs = Sent(function() Ofi.ShareRoute(r.id, true) end)
ok(#msgs >= 1 and r.shared, "compartida: se manda")
local long = true
for _, t in ipairs(msgs) do if #t > 255 or t:find("[\128-\255]") then long = false end end
ok(long, "mensajes cortos y sin letras partidas")

-- cambio de jugador: Marta, con sus propios datos
local seladrin, pick = Ofi.db.routes, Ofi.char.routePick
local function As(name, routes, picks) me, Ofi.db.routes, Ofi.char.routePick = name, routes, picks; Ofi.BuildRoute() end
local marta, mpick = { mine = {}, guild = {} }, {}
As("Marta", marta, mpick)
W.chat = {}
Feed(msgs, "Seladrin Apellido")
W.Advance(10)
local _, g = Ofi.RoutesOf(ALTERAC)
ok(#g == 1 and g[1].name == "Vuelta de la señora" and g[1].author == "Seladrin" and #g[1].pts == 3 and g[1].closed, "le llega entera, con su autor")
ok(table.concat(W.chat, "\n"):find("Vuelta de la señora"), "y un aviso en el chat")
Ofi.ToggleRoutes(true)
local seen
for _, b in ipairs(P.list.rows) do if b.entry and b.entry.id == r.id then seen = b end end
ok(seen and seen.right:GetText():find("Seladrin"), "la lista dice quién la ha sugerido")
seen:GetScript("OnClick")(seen)
ok(Ofi.route.custom == r.id, "cargar la de la hermandad")
Ofi.EditRoute(r.id)
ok(Ofi.RouteDraft(ALTERAC) == nil, "no se puede editar la de otro")
P.list.edit:GetScript("OnClick")(P.list.edit)
local copy = Ofi.SaveRoute()
ok(copy and copy.id ~= r.id and copy.author == "Marta" and copy.name:find("copia") and #copy.pts == 3, "copiar y editar: una nueva suya")
Ofi.LoadRoute(ALTERAC, r.id)

-- Seladrin la cambia
As("Seladrin", seladrin, pick)
W.Advance(5)
msgs = Sent(function() Ofi.EditRoute(r.id); Ofi.RouteClick(5000, 9000, nil, "LeftButton", true); Ofi.SaveRoute() end)
As("Marta", marta, mpick)
Feed(msgs, "Seladrin Apellido")
ok(#Ofi.FindRoute(r.id).pts == 4 and #Ofi.route.order == 4, "los cambios del autor llegan solos")
-- otro intenta pisarla con su nombre, o llega basura
local rev = Ofi.B36(time() + 100)
Feed({ ("oficios\tRT\t%s\t%s\t%s\tMalo\tff0000\t0\tx\t1,1;2,2"):format(r.id, rev, Ofi.B36(ALTERAC)) }, "Malo Malo")
ok(Ofi.FindRoute(r.id).author == "Seladrin", "otro autor no la pisa")
Feed({ "oficios\tRT\tzz1\t" .. rev, "oficios\tRT\tzz2\t" .. rev .. "\t13c\tMalo\tff0000\t0\tx\t1,1;zzzzz,2", "oficios\tRI", "oficios\tRX", "oficios\tRQ" }, "Malo Malo")
ok(not Ofi.FindRoute("zz1") and not Ofi.FindRoute("zz2") and #W.errors == 0, "los mensajes rotos se ignoran")

-- 5. Un tercero entra cuando el autor no está: Marta se la manda
local list = Sent(function() me = "Pepe"; Ofi.db.routes = { mine = {}, guild = {} }; Ofi.SendRouteList() end)
ok(#list == 1, "al entrar cuenta lo que tiene")
As("Marta", marta, mpick)
msgs = Sent(function() Feed(list, "Pepe") end)
ok(#msgs == 1, "Marta contesta con la que falta (y no con su copia privada): " .. #msgs)
local pepe = { mine = {}, guild = {} }
As("Pepe", pepe, {})
Feed(msgs, "Marta")
ok(Ofi.FindRoute(r.id) and Ofi.FindRoute(r.id).author == "Seladrin", "Pepe la recibe con su autor de verdad")
-- si otro contesta antes, Marta se calla
As("Marta", marta, mpick)
local quiet = Sent(function() Feed(list, "Pepe"); Feed(msgs, "Juan") end)
ok(#quiet == 0, "si otro ya ha contestado, no se repite")

-- 6. Dejar de compartir y borrar
As("Seladrin", seladrin, pick)
W.Advance(5)
msgs = Sent(function() Ofi.DeleteRoute(r.id) end)
ok(not Ofi.FindRoute(r.id) and not Ofi.route.custom, "borrada: vuelve la automática")
As("Marta", marta, mpick)
Feed(msgs, "Seladrin Apellido")
ok(not Ofi.FindRoute(r.id) and not Ofi.route.custom, "a la hermandad también se le quita")
As("Pepe", pepe, {})
list = Sent(function() Ofi.SendRouteList() end)
As("Marta", marta, mpick)
msgs = Sent(function() Feed(list, "Pepe") end)
As("Pepe", pepe, {})
Feed(msgs, "Marta")
ok(not Ofi.FindRoute(r.id), "a quien no estaba le llega después que ya no se comparte")

-- 7. Otra hermandad no ve las de esta; con «compartir» apagado no entra ni sale nada
As("Seladrin", seladrin, pick)
Ofi.StartRoute(ALTERAC); Ofi.RouteClick(1000, 1000, nil, "LeftButton"); Ofi.RouteClick(3000, 3000, nil, "LeftButton")
local r2 = Ofi.SaveRoute()
Ofi.ShareRoute(r2.id, true); W.Advance(20)
guildName = "Otra"
ok(#Sent(function() Ofi.SendRouteList() end) == 1 and not W.sent[1][2]:find(r2.id), "en otra hermandad no se cuenta")
guildName = "Kaballabe"
Ofi.db.share = false
ok(#Sent(function() Ofi.SendRouteList(); Ofi.EditRoute(r2.id); Ofi.SaveRoute() end) == 0, "compartir apagado: silencio")
Ofi.db.share = true

-- una ruta al máximo (200 puntos) va en trozos y llega entera
Ofi.StartRoute(ALTERAC)
for i = 1, 205 do Ofi.RouteClick(100 + (i % 20) * 480, 100 + math.floor(i / 20) * 800, nil, "LeftButton") end
local big = Ofi.SaveRoute()
msgs = Sent(function() Ofi.ShareRoute(big.id, true) end)
As("Marta", marta, mpick)
Feed(msgs, "Seladrin Apellido")
ok(#big.pts == 200 and #msgs > 1 and Ofi.FindRoute(big.id) and #Ofi.FindRoute(big.id).pts == 200, "200 puntos en " .. #msgs .. " trozos: llega entera")

-- con los botones de filtro ocultos, el de rutas sigue; y tiene su propia opción
Ofi.char.filterButtons = false; Ofi.UpdateFilterButtons(); prov:RefreshAllData()
ok(Ofi.routeButton:IsShown(), "filtro oculto: el botón de rutas sigue a la vista")
Ofi.char.routeButton = false; Ofi.UpdateFilterButtons()
ok(not Ofi.routeButton:IsShown(), "se puede ocultar desde las opciones")
Ofi.char.routeButton = nil; Ofi.UpdateFilterButtons()

-- Profesión de cada ruta y filtro de la lista
do
    As("Seladrin", { mine = {}, guild = {} }, {})
    local ORE = 2770 -- mineral de cobre
    local function New(name, k)
        local e = Ofi.StartRoute(ALTERAC)
        e.name = name
        Ofi.RouteClick(1000, 1000, k, "LeftButton"); Ofi.RouteClick(3000, 3000, k, "LeftButton")
        return e
    end
    New("Hierbas", HERB); local h = Ofi.SaveRoute()
    New("Menas", ORE); local m = Ofi.SaveRoute()
    New("Libre", nil); local x = Ofi.SaveRoute()
    ok(Ofi.RouteKinds(h) == "h" and Ofi.RouteKinds(m) == "m" and Ofi.RouteKinds(x) == "", "profesión según los nodos que une")
    New("Pieles", nil); W.Advance(1)
    P.editor.chips[3]:GetScript("OnClick")(P.editor.chips[3])
    P.editor.chips[1]:GetScript("OnClick")(P.editor.chips[1])
    ok(P.editor.chips[3].on and P.editor.chips[1].on and not P.editor.chips[2].on, "se eligen con los iconos, varias a la vez")
    local s = Ofi.SaveRoute()
    ok(s.kinds == "ms", "y se guardan")
    Ofi.LoadRoute(ALTERAC, nil)
    local function Listed()
        Ofi.PaintRoutes()
        local t = {}
        for _, b in ipairs(P.list.rows) do if b.entry and b.entry.id then t[b.entry.id] = true end end
        return t
    end
    Ofi.ToggleRoutes(true)
    local t = Listed()
    ok(t[h.id] and t[m.id] and t[x.id] and t[s.id], "sin filtro se ven todas")
    P.list.chips[1]:GetScript("OnClick")(P.list.chips[1])
    t = Listed()
    ok(t[h.id] and not t[m.id] and t[x.id] and t[s.id], "Minería apagada: fuera la de menas; la de varias profesiones sigue")
    Ofi.LoadRoute(ALTERAC, m.id)
    ok(Listed()[m.id], "la cargada se ve siempre")
    Ofi.char.routeHide = nil
    msgs = Sent(function() Ofi.ShareRoute(s.id, true) end)
    As("Marta", { mine = {}, guild = {} }, {})
    Ofi.char.routeHide = "ms"; W.chat = {}
    Feed(msgs, "Seladrin Apellido"); W.Advance(10)
    ok(Ofi.FindRoute(s.id).kinds == "ms" and not table.concat(W.chat, "\n"):find("Pieles"), "la profesión viaja con la ruta; si la tienes apagada, no avisa")
    Ofi.char.routeHide = nil
    Feed({ ("oficios\tRT\tviejo\t%s\t%s\tPepe\tff0000\t0\tx\t1,1,%s;2,2"):format(Ofi.B36(time()), Ofi.B36(ALTERAC), Ofi.B36(ORE)) }, "Pepe")
    ok(Ofi.RouteKinds(Ofi.FindRoute("viejo")) == "m", "sin profesión en el mensaje: sale de sus nodos")
end

-- Qué se encuentra: a mano (sin unir ningún nodo) y por los nodos
do
    local MITH, TRUE, THOR = 3858, 7911, 10620
    As("Seladrin", { mine = {}, guild = {} }, {})
    local e = Ofi.StartRoute(ALTERAC)
    e.name = "Minado Risky"
    Ofi.RouteClick(1000, 1000, nil, "LeftButton"); Ofi.RouteClick(3000, 3000, nil, "LeftButton")
    local menu = Ofi.RouteItemMenu()
    local ores
    for _, it in ipairs(menu) do if it.sub and it.text == "Todas las menas" then ores = it.sub end end
    ok(ores and #ores == 9, "el menú tiene todas las menas")
    ok(menu[2].text:find("Invernalia"), "y primero lo que se conoce de la zona")
    for _, it in ipairs(ores) do
        if it.text:find("mitril") or it.text:find("veraplata") or it.text:find("torio") then it.func(); ok(it.checked(), "marcar " .. it.text:gsub("|T.-|t ", "")) end
    end
    W.Advance(1)
    ok(P.editor.itemIcons[1].item == MITH and P.editor.itemIcons[3].item == THOR and not P.editor.itemIcons[4]:IsShown(), "salen sus iconos en la barra")
    ok(P.editor.chips[1].on, "y Minería se enciende sola")
    Ofi.RouteClick(4000, 4000, HERB, "LeftButton")
    ok(#Ofi.RouteItems(e) == 4, "al unir un nodo, se suma")
    Ofi.ToggleRouteItem(HERB)
    ok(#Ofi.RouteItems(e) == 4, "lo de los nodos no se quita a mano")
    P.editor.itemIcons[2]:GetScript("OnClick")(P.editor.itemIcons[2])
    ok(#Ofi.RouteItems(e) == 3, "clic en un icono: lo quita")
    Ofi.ToggleRouteItem(TRUE)
    local r = Ofi.SaveRoute()
    ok(#r.items == 3 and Ofi.RouteKinds(r) == "mh", "se guarda")
    msgs = Sent(function() Ofi.ShareRoute(r.id, true) end)
    As("Marta", { mine = {}, guild = {} }, {})
    Feed(msgs, "Seladrin Apellido")
    local g = Ofi.FindRoute(r.id)
    ok(g and table.concat(Ofi.RouteItems(g), ",") == table.concat({ MITH, TRUE, THOR, HERB }, ","), "y le llega a la hermandad, en orden")
    Ofi.ToggleRoutes(true); Ofi.PaintRoutes()
    for _, b in ipairs(P.list.rows) do
        if b.entry and b.entry.id == r.id then
            local lines = {}
            GameTooltip.AddLine = function(_, t) lines[#lines + 1] = t end
            b:GetScript("OnEnter")(b)
            GameTooltip.AddLine = nil
            ok(table.concat(lines, " "):find("mitril") and select(2, b.right:GetText():gsub("|T", "")) == 4, "la lista enseña los iconos y el cuadro, los nombres")
        end
    end
end

-- Huellas de desuello: los clics se enganchan y la ruta sale de Desuello
do
    local spots = { { x = 4000, y = 4000, e = 1, n = 5 }, { x = 6000, y = 4000, e = 1, n = 5 } }
    local old = Ofi.SkinSpotsFor
    Ofi.SkinSpotsFor = function() return spots, { s = 300, min = 1, max = 60 } end
    local fits = Ofi.SkinMobFits
    Ofi.SkinMobFits = function() return true end
    As("Seladrin", { mine = {}, guild = {} }, {})
    Ofi.StartRoute(ALTERAC)
    Lines()
    ok(Hover(40.2, 40.1), "encima de una huella: se puede pulsar")
    Click(40.2, 40.1); Lines(); Click(60.1, 40)
    local d = Ofi.RouteDraft(ALTERAC)
    ok(#d.order == 2 and d.order[1].n.x == 4000 and d.order[1].n.skin, "se engancha a la huella")
    local s = Ofi.SaveRoute()
    ok(Ofi.RouteKinds(s) == "s", "la ruta sale de Desuello sola")
    msgs = Sent(function() Ofi.ShareRoute(s.id, true) end)
    As("Marta", { mine = {}, guild = {} }, {})
    Feed(msgs, "Seladrin Apellido")
    local g = Ofi.FindRoute(s.id)
    ok(g and #g.pts == 2 and g.pts[1].s and not g.pts[1].k, "y así le llega a la hermandad")
    Ofi.SkinSpotsFor, Ofi.SkinMobFits = old, fits
end

-- Apartados que se pliegan
do
    As("Seladrin", { mine = {}, guild = {} }, {})
    Ofi.StartRoute(ALTERAC); Ofi.RouteClick(1000, 1000, nil, "LeftButton"); Ofi.RouteClick(3000, 3000, nil, "LeftButton")
    local r = Ofi.SaveRoute()
    Ofi.ToggleRoutes(true); Ofi.PaintRoutes()
    local function Row(fn) for _, b in ipairs(P.list.rows) do if b:IsShown() and b.entry and fn(b.entry) then return b end end end
    local function Mine() return Row(function(e) return e.section == "mine" end) end
    ok(Mine() and Mine().text:GetText():find("%(1%)") and Row(function(e) return e.id == r.id end), "Mis rutas, desplegada y con su número")
    local tall = P:GetHeight()
    Mine():GetScript("OnClick")(Mine())
    ok(not Row(function(e) return e.id == r.id end) and Mine().right:GetText() == r.name, "plegada: no salen y dice cuál llevas cargada")
    ok(P:GetHeight() < tall, "y la ventana encoge")
    local h = P.list.opts.head
    h:GetScript("OnClick")(h)
    ok(not P.list.opts.body:IsShown() and h.right:GetText():find("|T"), "ajustes plegados: resumen de lo que se ve")
    h:GetScript("OnClick")(h); Mine():GetScript("OnClick")(Mine())
    ok(P.list.opts.body:IsShown() and P:GetHeight() == tall, "y todo vuelve a desplegarse")
    local was = Ofi.char.routeMini
    P.list.checks[2]:GetScript("OnClick")(P.list.checks[2])
    ok(Ofi.char.routeMini == not was, "casilla: ruta en el minimapa")
    P.list.checks[2]:GetScript("OnClick")(P.list.checks[2])
end

-- 8. Todos los textos tienen traducción
Kaballaddon.SetLanguage("en")
local f = io.open(ROOT .. "/Kaballaddon_Oficios/Rutas.lua"):read("*a")
local missing = {}
for s in f:gmatch('ns%.L%("(.-)"%)') do
    s = s:gsub("\\n", "\n")
    if Ofi.L(s) == s then missing[#missing + 1] = s end
end
for args in f:gmatch("%f[%w]Tip%(%w+, (.-)%)\n") do
    for s in args:gmatch('"(.-)"') do if Ofi.L((s:gsub("\\n", "\n"))) == s:gsub("\\n", "\n") then missing[#missing + 1] = s end end
end
for s in f:gmatch('Chip%(%w+, kind, "(.-)"') do if Ofi.L(s) == s then missing[#missing + 1] = s end end
for s in f:gmatch('All%("(.-)"') do if Ofi.L(s) == s then missing[#missing + 1] = s end end
for s in f:gmatch('Tool%(%d+, %a+, "(.-)"%)') do if Ofi.L((s:gsub("\\n", "\n"))) == s:gsub("\\n", "\n") then missing[#missing + 1] = s end end
ok(Ofi.lang == "en" and #missing == 0, "en inglés: todo traducido " .. table.concat(missing, " / "))
Ofi.PaintRoutes(); W.Advance(5)

ok(#W.errors == 0 and #Ofi.db.errors == 0, "sin errores (" .. #W.errors + #Ofi.db.errors .. ")")
for _, e in ipairs(Ofi.db.errors) do print(type(e) == "table" and (e.e or e.err or e[2] or e.msg) or e) end
print(("\n%d comprobaciones, %d fallos"):format(checks, fails))
os.exit(fails == 0 and 0 or 1)
