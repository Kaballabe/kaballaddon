-- Prueba de Plan de Oficios en el simulador: las subastas neutrales van aparte de la de tu bando.
-- Uso: lua5.1 tools/simulador/prueba_neutral.lua
local HERE = (arg[0]:match("(.*[/\\])") or "./")
package.path = HERE .. "?.lua;" .. package.path
local W = require("wow")
local ROOT = arg[1] or (HERE .. "../../AddOns")
local fails, checks = 0, 0
local function ok(cond, msg)
    checks = checks + 1
    if not cond then fails = fails + 1; print("FALLO: " .. msg) else print("ok   " .. msg) end
end
-- Auctionator de mentira, con su opción encendida como viene de serie
_G.AUCTIONATOR_CONFIG = { auction_tooltips = true }
_G.Auctionator = { Config = { Options = { AUCTION_TOOLTIPS = "auction_tooltips" },
    Get = function(k) return AUCTIONATOR_CONFIG[k] end, Set = function(k, v) AUCTIONATOR_CONFIG[k] = v end } }
W.Load(ROOT, "Kaballaddon")
local ns = W.Load(ROOT, "Kaballaddon_Oficios")
W.Fire("PLAYER_LOGIN")
W.Advance(5)

local ID = 2770
ns.SellableBagItems = function() return { [ID] = 1 } end
ns.char.ventasGroups = true
local announced = 0
ns.Net.Announce = function() announced = announced + 1 end
_G.AuctionHouseFrame = CreateFrame("Frame", "AuctionHouseFrame")
local rows = {}
C_AuctionHouse = {
    SendBrowseQuery = function() end, GetBrowseResults = function() return rows end,
    HasFullBrowseResults = function() return true end, RequestMoreBrowseResults = function() end,
}
local function Scan(map, n, price)
    W.map = map
    rows = {}
    for i = 1, n do rows[i] = { itemKey = { itemID = ID + i - 1 }, minPrice = price } end
    AuctionHouseFrame:Show()
    W.Fire("AUCTION_HOUSE_SHOW")
    ns.StartScan()
    W.Fire("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
end
local function Close() AuctionHouseFrame:Hide(); W.Fire("AUCTION_HOUSE_CLOSED") end

Scan(1453, 1000, 100)
ok(#ns.Market().scans == 1 and ns.Price(ID) == 100 and announced == 1, "Ventormenta: se guarda y se anuncia")
Close()
ns.Market().scans[1].t = time() - 17 * 3600

Scan(1446, 600, 900)
ok(ns.AtNeutralAH(), "Gadgetzan es neutral")
ok(time() - (ns.LastCompleteScan() or 0) < 60, "el escaneo de Gadgetzan cuenta como completo, aunque sea más pequeño")
ok(ns.Price(ID, ns.HereMarket()) == 900, "allí se ven los precios de allí")
ok(ns.Price(ID) == 100 and #ns.Market().scans == 1, "los de tu bando no cambian")
ok(announced == 1, "no se comparte")
local v = _G.KbOficiosVentas
v:Show(); ns.RefreshVentas()
ok(v.view == "neutral" and v.tabs.neutral.selected and not v.tabs.bando.selected, "se abre en la pestaña neutral: " .. v.sub:GetText())
ok(_G.KbOficiosVentas.rows[2].entry.info.current == 900, "y aconseja con el precio de allí")
v.tabs.bando:GetScript("OnClick")(v.tabs.bando)
ok(v.rows[2].entry.info.current == 100 and v.sub:GetText():find("17 h"), "la otra pestaña enseña la de tu bando: " .. v.sub:GetText())
_G.AUCTIONATOR_SAVEDVARS = { TimeOfLastBrowseScan = time() }
Close()
ok(not ns.AtNeutralAH() and ns.HereMarket() == ns.Market(), "al cerrar, vuelve a la de tu bando")
ok(time() - ns.LastCompleteScan() > 16 * 3600, "cuyo último escaneo sigue siendo el de hace 17 h")
-- precio al pasar el ratón
local tip = { AddDoubleLine = function(self, l, r) self[#self + 1] = l .. " = " .. r end }
local function Tip() for i = #tip, 1, -1 do tip[i] = nil end; ns.AddPriceTip(tip, ID); return table.concat(tip, " | ") end
ok(ns.db.tipFaction == true and ns.db.tipNeutral == false, "de serie: la de tu bando sí, la neutral no")
ok(#tip == 0 and Tip():find("facción") and not Tip():find("neutral"), "sale solo la de tu bando: " .. Tip())
v.tipNeutral:SetChecked(true); v.tipNeutral:GetScript("OnClick")(v.tipNeutral)
ok(#tip == 1 and Tip():find("neutral") and #tip == 2, "al marcar la neutral salen las dos: " .. Tip())
v.tipFaction:SetChecked(false); v.tipFaction:GetScript("OnClick")(v.tipFaction)
ok(not Tip():find("facción") and #tip == 1, "y al quitar la de tu bando, solo la neutral")
ns.AddPriceTip(tip, 999999)
ok(#tip == 1, "un objeto sin precio no añade líneas")
-- la línea de Auctionator
ok(AUCTIONATOR_CONFIG.auction_tooltips == false and ns.db.auctionatorTipOff, "la de Auctionator se apaga al entrar")
v:Show(); ns.RefreshVentas()
ok(v.tipAuctionator and not v.tipAuctionator:GetChecked(), "su casilla sale sin marcar")
v.tipAuctionator:SetChecked(true); v.tipAuctionator:GetScript("OnClick")(v.tipAuctionator)
ok(AUCTIONATOR_CONFIG.auction_tooltips == true, "al marcarla, vuelve a salir")
W.Fire("PLAYER_LOGIN"); W.Advance(5)
ok(AUCTIONATOR_CONFIG.auction_tooltips == true, "y al volver a entrar se respeta lo elegido")
-- abrir la ventana
v:Hide(); ns.ToggleVentas()
ok(v.view == "bando", "lejos de la subasta se abre en la de tu bando")
W.map = 1446; AuctionHouseFrame:Show(); W.Fire("AUCTION_HOUSE_SHOW")
ok(v.view == "neutral", "con la ventana ya abierta, al abrir la de Gadgetzan pasa a la neutral")
Close()
W.map = 1453; AuctionHouseFrame:Show(); W.Fire("AUCTION_HOUSE_SHOW")
ok(v.view == "bando", "y en Ventormenta, a la de tu bando")
Close()
-- pestaña Opciones
v:Show(); ns.RefreshVentas()
ok(not v.opts:IsShown() and v.box:IsShown(), "las opciones no molestan en la lista")
v.optsTab:GetScript("OnClick")(v.optsTab)
ok(v.opts:IsShown() and not v.box:IsShown() and not v.chart:IsShown() and v.optsTab.selected and not v.tabs.bando.selected, "el botón Opciones abre su pestaña")
v.groupCheck.hit:GetScript("OnClick")(v.groupCheck.hit)
ok(ns.char.ventasGroups == false and not v.groupCheck:GetChecked(), "se pueden quitar los grupos")
v.tabs.bando:GetScript("OnClick")(v.tabs.bando)
ok(v.box:IsShown() and not v.opts:IsShown() and v.rows[1].entry and #v.lines == #v.list, "al volver, la lista sale seguida, sin títulos")
v.groupCheck.hit:GetScript("OnClick")(v.groupCheck.hit)
ok(v.rows[1].entry == nil and v.groupCheck:GetChecked(), "y se pueden volver a poner")
-- fichas: qué es cada subasta y dónde está
local lines = {}
GameTooltip.AddLine = function(_, l) lines[#lines + 1] = l end
local function Hover(f) lines = {}; f:GetScript("OnEnter")(f); return table.concat(lines, " / ") end
ok(Hover(v.tabs.neutral):find("Gadgetzan"), "ficha de la pestaña neutral: " .. Hover(v.tabs.neutral))
ok(Hover(v.tipFaction.hit):find("Ventormenta"), "ficha de la casilla de tu bando: " .. Hover(v.tipFaction.hit))
ok(Hover(v.tipAuctionator):find("Auctionator"), "ficha de Auctionator")
local was = ns.db.tipNeutral
v.tipNeutral.hit:GetScript("OnClick")(v.tipNeutral.hit)
ok(ns.db.tipNeutral ~= was and v.tipNeutral:GetChecked() == ns.db.tipNeutral, "pulsar el nombre también marca la casilla")
ns.db.market.Neutral = nil
v:Show(); v.tabs.neutral:GetScript("OnClick")(v.tabs.neutral)
ok(#v.list == 0 and v.empty:GetText():find("Gadgetzan"), "sin escaneos neutrales, explica qué hacer")
-- botón del minimapa
ok(not ns.SellButtonShown() and not _G.KbOficiosSellMinimapButton, "de serie, sin botón en el minimapa")
ns.ToggleSellButton()
local mb = _G.KbOficiosSellMinimapButton
ok(mb and mb:IsShown() and _G.KbOficiosMinimapButton:IsShown(), "se puede poner, junto al del plan")
v:Hide(); mb:GetScript("OnClick")(mb, "LeftButton")
ok(v:IsShown(), "y abre la ventana")
ns.ToggleSellButton()
ok(not mb:IsShown() and _G.KbOficiosMinimapButton:IsShown(), "y quitar, sin tocar el del plan")
ns.ShowWindow("opciones")
ok(#W.errors == 0, "sin errores" .. (W.errors[1] and (": " .. tostring(W.errors[1])) or ""))
print(("%d comprobaciones, %d fallos"):format(checks, fails))
os.exit(fails == 0 and 0 or 1)
