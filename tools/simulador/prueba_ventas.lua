-- Prueba de Plan de Oficios en el simulador: ventana «¿Vendo o espero?», su gráfica de 2 semanas y el botón de la subasta.
-- Uso: lua5.1 tools/simulador/prueba_ventas.lua
local HERE = (arg[0]:match("(.*[/\\])") or "./")
package.path = HERE .. "?.lua;" .. package.path
local W = require("wow")
local ROOT = arg[1] or (HERE .. "../../AddOns")
local fails, checks = 0, 0
local function ok(cond, msg)
    checks = checks + 1
    if not cond then fails = fails + 1; print("FALLO: " .. msg) else print("ok   " .. msg) end
end

W.Load(ROOT, "Kaballaddon")
local ns = W.Load(ROOT, "Kaballaddon_Oficios")
W.Fire("PLAYER_LOGIN")
W.Advance(5)

-- en las bolsas: un objeto caro hoy (VENDE), uno barato hoy (ESPERA) y uno sin historial
local SELL, WAIT, NEW = 2770, 2771, 4306
ns.SellableBagItems = function() return { [SELL] = 10, [WAIT] = 5, [NEW] = 3 } end
local m = ns.Market()
local today = math.floor(time() / ns.DAY)
for d = 1, 13 do
    m.days[SELL] = m.days[SELL] or {}; m.days[SELL][today - d] = 100
    m.days[WAIT] = m.days[WAIT] or {}; m.days[WAIT][today - d] = 500
end
m.days[SELL][today - 6] = nil   -- un día sin datos
m.cur[SELL] = { p = 150, t = time(), s = "yo" }
m.cur[WAIT] = { p = 300, t = time(), s = "yo" }
m.cur[NEW] = { p = 40, t = time(), s = "yo" }
m.days[NEW] = { [today] = 40 }
m.days[SELL][today] = 150
m.days[WAIT][today] = 300

ns.ToggleVentas()
local v = _G.KbOficiosVentas
ok(#v.lines == 3 and v.rows[1].entry and v.rows[1].entry.id == SELL, "de serie, la lista sale seguida, sin grupos")
ns.char.ventasGroups = true; ns.RefreshVentas()
ok(v and v:IsShown(), "la ventana se abre")
ok(#W.errors == 0, "sin errores al pintarla" .. (W.errors[1] and (": " .. tostring(W.errors[1])) or ""))
local function RowOf(id) for _, r in ipairs(v.rows) do if r.entry and r.entry.id == id then return r end end end
ok(v.rows[1].entry == nil and v.rows[1].header:GetText():find("Vender ya"), "la lista va en grupos con su título")
local first = v.rows[2].entry
ok(first and first.id == SELL and first.info.code == "sell", "primero lo que hay que vender ya")
ok(v.rows[4].entry and v.rows[4].entry.id == WAIT and v.rows[6].entry.id == NEW, "después lo de esperar y al final lo que no tiene historial")
ok(v.sum == nil, "sin la franja de resumen arriba")
ok(v.selected == SELL and v.rows[2].sel:IsShown(), "la gráfica sale del primer objeto, marcado en la lista")

local c = v.chart
local days = c.days
ok(#days == 14, "14 días: 2 semanas")
ok(days[14].price == 150 and days[14].isToday, "el último punto es hoy con el precio de ahora")
ok(days[14].y > days[13].y, "hoy (más caro) sale más alto que ayer")
ok(days[8].price == nil and not days[8].dot:IsShown(), "un día sin datos no lleva punto")
local lines = 0
for _, l in pairs(c.lines) do if l:IsShown() then lines = lines + 1 end end
ok(lines == 12, "líneas entre los 13 puntos con datos: " .. lines)
ok(c.norm:IsShown() and c.normText:GetText():find("normal"), "línea de lo normal: " .. c.normText:GetText())
ok(days[14].wd:GetText() == "hoy", "el último día pone «hoy»")
local wds = {}
for i = 1, 13 do wds[days[i].wd:GetText()] = true end
local nwd = 0; for _ in pairs(wds) do nwd = nwd + 1 end
ok(nwd == 7, "debajo de cada punto, el día de la semana (los 7)")

-- plegar y desplegar un grupo
v.rows[1]:GetScript("OnClick")(v.rows[1])
ok(RowOf(SELL) == nil and RowOf(WAIT) and v.rows[1].header:GetText():find("Plus") and v.rows[1].header:GetText():find("%(1%)"), "clic en el título: el grupo se pliega y dice cuántos tiene")
ok(v.selected == SELL and days[14].price == 150, "la gráfica no cambia al plegar")
ok(ns.char.ventasFold["Vender ya"], "se recuerda")
v.rows[1]:GetScript("OnClick")(v.rows[1])
ok(RowOf(SELL) and v.rows[1].header:GetText():find("Minus"), "otro clic: se despliega")

-- clic en otra fila: cambia la gráfica
RowOf(WAIT):GetScript("OnClick")(RowOf(WAIT))
ok(v.selected == WAIT and days[14].price == 300, "al pinchar otra fila, la gráfica es la suya")
ok(not v.rows[2].sel:IsShown() and RowOf(WAIT).sel:IsShown(), "la fila elegida queda marcada")

-- objeto sin días anteriores: la gráfica lo dice
RowOf(NEW):GetScript("OnClick")(RowOf(NEW))
ok(v.selected == NEW and c.norm:IsShown() == false and days[14].price == 40, "sin historial: solo la barra de hoy y sin línea de lo normal")

-- mejor día: un objeto que cada sábado vale el doble
local SAT = 2589
local bag = { [SELL] = 10, [WAIT] = 5, [NEW] = 3, [SAT] = 1 }
ns.SellableBagItems = function() return bag end
m.days[SAT] = {}
for d = 0, 13 do
    local day = today - d
    m.days[SAT][day] = (tonumber(date("%w", day * ns.DAY + 43200)) == 6) and 200 or 100
end
m.cur[SAT] = { p = m.days[SAT][today], t = time(), s = "yo" }
ns.RefreshVentas()
RowOf(SAT):GetScript("OnClick")(RowOf(SAT))
ok(c.legend:GetText():find("sábado"), "mejor día para vender: " .. c.legend:GetText())

-- muchos objetos: la lista se desplaza
for i = 1, 30 do
    local id = 10000 + i
    bag[id] = 1
    m.cur[id] = { p = 100 + i, t = time(), s = "yo" }
end
ns.RefreshVentas()
local vis = 0
for _, r in ipairs(v.rows) do if r:IsShown() then vis = vis + 1 end end
ok(#v.list == 34 and vis < 34 and v.scroll:IsShown(), ("34 objetos, %d a la vista y barra de desplazamiento"):format(vis))
local firstId = v.rows[2].entry.id
v:GetScript("OnMouseWheel")(v, -1)
ok(v.offset == 3 and not (v.rows[2].entry and v.rows[2].entry.id == firstId), "la rueda del ratón baja la lista")
for _ = 1, 20 do v:GetScript("OnMouseWheel")(v, -1) end
ok(v.rows[vis].entry == v.list[#v.list], "se puede bajar hasta el último")
v:GetScript("OnMouseWheel")(v, 50)
ok(v.offset == 0, "y volver arriba")
-- más alta: caben más filas
v:SetHeight(900); ns.RefreshVentas()
local vis2 = 0
for _, r in ipairs(v.rows) do if r:IsShown() then vis2 = vis2 + 1 end end
ok(vis2 > vis, ("al estirarla caben más filas (%d → %d)"):format(vis, vis2))

-- botón de escanear: gris sin la subasta abierta
local enabled
v.scan.Enable = function() enabled = true end
v.scan.Disable = function() enabled = false end
ns.RefreshVentas()
ok(enabled == false, "sin la subasta abierta, «Escanear subasta» está en gris")

-- botón de la subasta
_G.AuctionHouseFrame = CreateFrame("Frame", "AuctionHouseFrame")
ns.OnAuctionShow()
local btn
for _, f in ipairs(W.frames) do if f._parent == _G.AuctionHouseFrame and f._kind == "Button" then btn = f end end
ok(btn and btn:GetText():find("Vendo o espero") and btn:GetText():find("INV_Misc_Coin_01"), "el botón de la subasta dice ¿Vendo o espero? con la moneda")
ok(enabled == true, "con la subasta abierta, «Escanear subasta» se puede pulsar")
ns.char.pos.ventas = { "CENTER", "CENTER", 0, 0 }   -- movida: sigue abierta al cerrar la subasta
ns.OnAuctionClosed()
ok(v:IsShown() and enabled == false, "al cerrar la subasta, el botón vuelve a gris")
ns.OnAuctionShow()
local shown = v:IsShown()
_G.IsShiftKeyDown = function() return false end
btn:GetScript("OnClick")(btn)
ok(v:IsShown() ~= shown, "clic en el botón: abre o cierra la ventana")
local scanned = false
local orig = ns.StartScan
ns.StartScan = function() scanned = true end
_G.IsShiftKeyDown = function() return true end
btn:GetScript("OnClick")(btn)
ok(scanned, "mayús+clic: escanea")
ns.StartScan = orig

-- inglés
Kaballaddon.SetLanguage("en")
v:Show(); ns.RefreshVentas()
ok(c.legend:GetText():find("best day to sell") and days[1].wd:GetText():match("^%u%l$"), "en inglés: " .. c.legend:GetText())
ok(#W.errors == 0, "sin errores al final")

print(("%d comprobaciones, %d fallos"):format(checks, fails))
os.exit(fails == 0 and 0 or 1)
