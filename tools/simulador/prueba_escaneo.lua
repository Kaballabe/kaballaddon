-- Prueba de Plan de Oficios en el simulador: el % del escaneo de la subasta.
-- Uso: lua5.1 tools/simulador/prueba_escaneo.lua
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
ns.SellableBagItems = function() return { [2770] = 1 } end
_G.AuctionHouseFrame = CreateFrame("Frame", "AuctionHouseFrame")
local rows, full = {}, false
C_AuctionHouse = {
    SendBrowseQuery = function() end, GetBrowseResults = function() return rows end,
    HasFullBrowseResults = function() return full end, RequestMoreBrowseResults = function() end,
}
local function Read(n)
    for i = #rows + 1, n do rows[i] = { itemKey = { itemID = 2770 + i - 1 }, minPrice = 100 } end
    W.Fire("AUCTION_HOUSE_BROWSE_RESULTS_ADDED")
end
local function Start() rows, full = {}, false; ns.StartScan() end
W.map = 1453
AuctionHouseFrame:Show()
W.Fire("AUCTION_HOUSE_SHOW")
local v = _G.KbOficiosVentas
v:Show()

local m = ns.Market()
ok(ns.ScanProgress() == nil and select(3, ns.ScanProgress()) == nil, "sin escanear no hay progreso")
-- el último escaneo guardado en tu bando fue en realidad de una neutral, más pequeña
m.scans = { { t = time() - 9000, n = 7600, who = "yo" }, { t = time() - 5000, n = 4500, who = "yo" } }
m.lastRows = 6000
Start(); Read(6000)
local pct = ns.ScanProgress()
ok(pct == 59, "con 6000 filas de unas 10100 va por el 59%, no por el 99%: " .. tostring(pct))
ok(v.sub:GetText():find("59%%"), "y la ventana lo dice: " .. v.sub:GetText())
Read(10500)
local p, _, n = ns.ScanProgress()
ok(p == nil and n == 10500, "si pasa de lo esperado, filas leídas en vez de %")
ok(v.sub:GetText():find("10500"), "también en la ventana: " .. v.sub:GetText())
full = true; Read(10600)
ok(ns.ScanProgress() == nil and m.lastRows == 10600, "al terminar se guarda el total de verdad")
Start(); Read(5300)
ok(ns.ScanProgress() == 50, "y el siguiente escaneo va por el 50% a la mitad")
full = true; Read(10600)
-- primera vez: por tiempo, y a los 30 s deja de inventarse el %
m.scans, m.lastRows = {}, nil
Start(); Read(100); W.Advance(10); Read(200)
local p1, approx = ns.ScanProgress()
ok(p1 and approx, "la primera vez el % es aproximado: " .. tostring(p1))
W.Advance(10); Read(300); W.Advance(12); Read(400)
ok(ns.ScanProgress() == nil and select(3, ns.ScanProgress()) == 400, "y si tarda más, cuenta lo leído")
ok(#W.errors == 0, "sin errores" .. (W.errors[1] and (": " .. tostring(W.errors[1])) or ""))
print(("%d comprobaciones, %d fallos"):format(checks, fails))
os.exit(fails == 0 and 0 or 1)
