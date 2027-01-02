-- Prueba de Plan de Oficios en el simulador: coste y beneficio debajo de la receta, con los precios de «¿Vendo o espero?».
-- Uso: lua5.1 tools/simulador/prueba_beneficio.lua
local HERE = (arg[0]:match("(.*[/\\])") or "./")
package.path = HERE .. "?.lua;" .. package.path
local W = require("wow")
local ROOT = arg[1] or (HERE .. "../../AddOns")
local fails, checks = 0, 0
local function ok(cond, msg)
    checks = checks + 1
    if not cond then fails = fails + 1; print("FALLO: " .. msg) else print("ok   " .. msg) end
end

-- Auctionator de mentira, con sus opciones encendidas como vienen de serie
_G.AUCTIONATOR_CONFIG = { tip = true, cost = true, profit = true }
_G.Auctionator = { Config = {
    Options = { AUCTION_TOOLTIPS = "tip", CRAFTING_INFO_SHOW_COST = "cost", CRAFTING_INFO_SHOW_PROFIT = "profit" },
    Get = function(k) return AUCTIONATOR_CONFIG[k] end, Set = function(k, v) AUCTIONATOR_CONFIG[k] = v end } }

-- Ventana de profesiones: una piedra de afilar pesada de mentira (1 x 90001 → 1 x 90002)
local STONE, OUT = 90001, 90002
local made = 1
_G.Enum.CraftingReagentType = { Basic = 1 }
_G.C_TradeSkillUI = {
    GetRecipeSchematic = function()
        return { quantityMin = made, reagentSlotSchematics = {
            { reagentType = 1, quantityRequired = 1, reagents = { { itemID = STONE } } },
            { reagentType = 0, quantityRequired = 1, reagents = { { itemID = 90009 } } } } }
    end,
    GetRecipeOutputItemData = function() return { itemID = OUT } end,
}
local form = CreateFrame("Frame")
form.Init = function() end
form.GetRecipeInfo = function() return { recipeID = 999999 } end
local page = CreateFrame("Frame")
page.SchematicForm = form
_G.ProfessionsFrame = CreateFrame("Frame")
ProfessionsFrame.CraftingPage = page

W.Load(ROOT, "Kaballaddon")
local ns = W.Load(ROOT, "Kaballaddon_Oficios")
-- quien viene de la 4.14: la línea del ratón ya está apagada, pero no lo de las recetas
AUCTIONATOR_CONFIG.tip = false
W.Fire("PLAYER_LOGIN")
W.Advance(5)
ok(AUCTIONATOR_CONFIG.cost == false and AUCTIONATOR_CONFIG.profit == false, "con su precio del ratón ya apagado, se apaga también el coste y beneficio de Auctionator")
-- quien lo encendió a propósito en la 4.14: se respeta
ns.db.auctionatorCraftOff = nil
AUCTIONATOR_CONFIG.tip, AUCTIONATOR_CONFIG.cost, AUCTIONATOR_CONFIG.profit = true, true, true
W.Fire("PLAYER_LOGIN"); W.Advance(5)
ok(AUCTIONATOR_CONFIG.tip and AUCTIONATOR_CONFIG.profit, "si lo encendiste en la 4.14, se respeta")
ns.SetAuctionatorTip(false)

local m = ns.Market()
m.cur[STONE] = { p = 334, t = time() - 48 * 60, s = "yo" }
m.cur[OUT] = { p = 999, t = time() - 600, s = "yo" }
W.Fire("TRADE_SKILL_SHOW"); W.Advance(1)
local f = _G.KbOficiosBeneficio
local function Text() return f.text:GetText() end
ok(f and f:IsShown(), "sale debajo de la receta")
local s = f.result.sales[1]
ok(f.result.cost == 334 and s.profit == math.floor(999 * 0.95) - 334, "beneficio = precio - 5% - materiales: " .. tostring(s.profit))
ok(Text():find("Materiales") and Text():find("Beneficio %(S%. facción%)") and not Text():find("neutral"), "materiales y beneficio de tu bando")
local _, n = Text():gsub("hace 48 min", "")
ok(n == 2, "la fecha es la del precio más viejo de la cuenta")
f:GetScript("OnEnter")(f)

made = 2; ns.RefreshProfit()
ok(f.result.sales[1].profit == math.floor(999 * 2 * 0.95) - 334, "si salen dos, cuenta las dos")
made = 1

-- un vendedor más barato gana a la subasta
ns.db.vendor = ns.db.vendor or {}; ns.db.vendor[STONE] = 100; ns.RefreshProfit()
ok(f.result.cost == 100 and f.result.t == nil, "el vendedor más barato manda")
ns.db.vendor[STONE] = nil
-- pérdidas
m.cur[OUT].p = 100; ns.RefreshProfit()
ok(f.result.sales[1].profit == 95 - 334 and Text():find("ff5050%-"), "si pierdes dinero, en rojo")
m.cur[OUT] = nil; ns.RefreshProfit()
ok(Text():find("sin precio de venta"), "sin precio del objeto, lo dice")
m.cur[OUT] = { p = 999, t = time(), s = "yo" }
m.cur[STONE] = nil; ns.RefreshProfit()
ok(Text():find("falta algún precio") and not Text():find("Beneficio"), "si falta un material, no se inventa el beneficio")
m.cur[STONE] = { p = 334, t = time(), s = "yo" }

-- las casillas de «¿Vendo o espero?»
ns.ToggleVentas()
local v = _G.KbOficiosVentas
local function Click(cb, on) cb:SetChecked(on); cb:GetScript("OnClick")(cb) end
ns.NeutralMarket().cur[OUT] = { p = 2000, t = time(), s = "yo" }
Click(v.tipNeutral, true)
ok(Text():find("S%. facción") and Text():find("S%. neutral") and f.result.sales[2].profit == 1900 - 334, "al marcar la neutral, salen las dos")
Click(v.tipFaction, false)
ok(not Text():find("S%. facción") and Text():find("S%. neutral"), "al quitar la de tu bando, solo la neutral")
Click(v.tipNeutral, false)
ok(not f:IsShown(), "sin ninguna marcada, no sale nada")
Click(v.tipFaction, true)
ok(f:IsShown(), "y al marcarla vuelve")
Click(v.tipAuctionator, true)
ok(AUCTIONATOR_CONFIG.tip and AUCTIONATOR_CONFIG.cost and AUCTIONATOR_CONFIG.profit, "la casilla de Auctionator enciende lo suyo")
W.Fire("PLAYER_LOGIN"); W.Advance(5)
ok(AUCTIONATOR_CONFIG.cost, "y se respeta al volver a entrar")
Click(v.tipAuctionator, false)
ok(not AUCTIONATOR_CONFIG.tip and not AUCTIONATOR_CONFIG.cost and not AUCTIONATOR_CONFIG.profit, "y lo apaga")

Kaballaddon.SetLanguage("en"); ns.RefreshProfit()
ok(Text():find("Materials") and Text():find("Profit %(F%. Auction%)"), "en inglés: " .. Text())
ok(#W.errors == 0, "sin errores" .. (W.errors[1] and (": " .. tostring(W.errors[1])) or ""))
print(("%d comprobaciones, %d fallos"):format(checks, fails))
os.exit(fails == 0 and 0 or 1)
