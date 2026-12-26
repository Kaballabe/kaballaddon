-- Libranzas del artesano (Plan de Misiones, Writs.lua). Uso: lua5.1 tools/simulador/prueba_libranzas.lua [AddOns] [datos.lua]
-- datos.lua (opcional): devuelve { quests, npcs, objects, items } sacados de un Questie de verdad.
local HERE = (arg[0]:match("(.*[/\\])") or "./")
package.path = HERE .. "?.lua;" .. package.path
local W = require("wow")
local ROOT = arg[1] or (HERE .. "../../AddOns")
local fails, checks = 0, 0
local function ok(cond, msg)
    checks = checks + 1
    if not cond then fails = fails + 1; print("FALLO: " .. msg) else print("ok   " .. msg) end
end

W.class, W.race, W.level = "PRIEST", "Human", 25
local DB
if arg[2] then DB = dofile(arg[2]) else
    DB = { quests = {}, npcs = { [1] = { name = "Kixxle", spawns = { [11] = { { 50.2, 37.7 } } } } }, objects = {}, items = {} }
    local ids = { 94004 }
    for id = 94212, 94360 do ids[#ids + 1] = id end
    for i, id in ipairs(ids) do
        local paper, item = 264010 + i, 1000 + i
        DB.quests[id] = { name = "Craftsman's Writ: Cosa " .. i, startedBy = { nil, nil, { paper } }, finishedBy = { { 1 } }, questLevel = 60,
            requiredLevel = i <= 45 and 10 or (i <= 105 and 20 or 35), objectives = { nil, nil, { { paper }, { item } } } }
        DB.items[paper] = { name = "Craftsman's Writ: Cosa " .. i, startQuest = id }
        DB.items[item] = { name = "Cosa " .. i }
    end
end
local function Entity(t) return {
    Get = function(id, k) return t[id] and t[id][k] end,
    GetAll = function(id, keys) if not t[id] then return nil end local o = {}; for i, k in ipairs(keys) do o[i] = t[id][k] end return o end,
    GetAllIds = function() local o = {}; for id in pairs(t) do o[#o + 1] = id end table.sort(o) return o end } end
_G.LibQuestieDB = { Quest = Entity(DB.quests), Npc = Entity(DB.npcs), Item = Entity(DB.items), Object = Entity(DB.objects) }
_G.QuestieLoader = { _modules = { ZoneDB = { GetUiMapIdByAreaId = function(_, a) return 1400 + a % 60 end } } }

local done, onQuest, ready, bags = { [94004] = true }, { [94214] = true, [94215] = true }, { [94215] = true }, { [264013] = 1 }
C_QuestLog.IsQuestFlaggedCompleted = function(q) return done[q] or false end
C_QuestLog.IsOnQuest = function(q) return onQuest[q] or false end
C_QuestLog.IsComplete = function(q) return ready[q] or false end
C_Item.GetItemCount = function(id) return bags[id] or 0 end

W.Load(ROOT, "Kaballaddon")
W.Load(ROOT, "PlanDeMisiones")
W.Fire("ADDON_LOADED", "PlanDeMisiones")
W.Fire("PLAYER_LOGIN")
W.Fire("PLAYER_ENTERING_WORLD", true, false)
W.Advance(30)
local ns = PlanDeMisiones
for _ = 1, 5000 do   -- la base de datos se lee a trozos, uno por fotograma
    if ns.index.ready then break end
    ns.jobRunner._scripts.OnUpdate(ns.jobRunner)
end
ok(#W.errors == 0 and ns.index.ready, "carga sin errores")

local list, n, bad = ns.Writs(), {}, 0
for _, w in ipairs(list) do
    n[w.tier .. w.prof] = (n[w.tier .. w.prof] or 0) + 1
    if not (w.item and w.writItem and ns.WritPlace(w)) then bad = bad + 1 end
end
ok(#list == 150, "150 libranzas (" .. #list .. ")")
ok(bad == 0, "todas con objeto, papel y sitio de entrega (faltan " .. bad .. ")")
local good = true
for _, p in ipairs(ns.WRIT_PROFS) do good = good and n["JOURNEYMAN" .. p] == 9 and n["EXPERT" .. p] == 12 and n["ARTISAN" .. p] == 9 end
ok(good, "9, 12 y 9 por profesión")

local function State(qid) for _, w in ipairs(list) do if w.qid == qid then return ns.WritState(w), w end end end
ok(State(94004) == "DONE", "hecha según el juego")
ok(State(94214) == "ACTIVE" and State(94215) == "TURNIN", "en el registro y lista para entregar")
ok(State(94213) == "HAVE", "papel en las bolsas")
ok(State(94216) == "OPEN" and State(94316) == "LEVEL", "sin hacer, y sin nivel (artesano al 25)")

ns.char.tab = "WRITS"
local ui = ns.CreateUI()
ui:Show()
W.Advance(2)
ok(ui.panels.WRITS:IsShown() and not ui.panels.MINE:IsShown() and not ui.filters:IsShown(), "pestaña Libranzas: su panel, sin los filtros de búsqueda")
local res, sum = ns.WritResults()
ok(#res == 150 and sum.done == 1 and sum.total == 150, "cuentas: 1 de 150")
ok(sum.repLeft == 44 * 175 + 60 * 225 + 45 * 300, "reputación que queda")
ok(res[1].qid == 94215 and res[150].qid == 94004, "orden: primero entregar, al final las hechas")
ok(#ns.WritEntries(res) == 156, "seis grupos con cabecera")
ok(ui.status:GetText():find("1 de 150", 1, true), "resumen abajo: " .. tostring(ui.status:GetText()))

local f = ns.char.writs
f.prof, f.tier, f.showDone = "ALCHEMY", "JOURNEYMAN", false
ok(#ns.WritResults() == 8, "filtro: alquimia, oficial, sin las hechas")
f.prof, f.tier = "TAILORING", "ARTISAN"
ok(#ns.WritResults() == 10, "la de dos profesiones sale en las dos")
f.prof, f.tier, f.showDone = "ANY", "ANY", true

local text = {}
GameTooltip.AddLine = function(_, t) text[#text + 1] = t end
GameTooltip.AddDoubleLine = function(_, a, b) text[#text + 1] = a .. "=" .. b end
for _, r in ipairs(res) do ns.ShowWritTooltip({ result = r }) end
ok(table.concat(text, "\n"):find("+225 de reputación", 1, true), "ficha de las 150 sin errores")
ok(select(1, ns.WritItemLines(264011))[1][1] == ns.L.WR_TT_DONE, "papel ya hecho: avisa")
ok(#ns.WritItemLines(264016) == 3 and ns.WritItemLines(1001) == nil, "papel sin hacer: lo que da; otro objeto: nada")

local went
local old = ns.SetWaypoint
ns.SetWaypoint = function(map, x, y, title) went = title; return true end
for _, row in ipairs(ui.rows) do if row.result then row._scripts.OnClick(row, "LeftButton") break end end
ns.SetWaypoint = old
ok(went ~= nil, "clic: flecha a la entrega (" .. tostring(went) .. ")")

W.Fire("QUEST_TURNED_IN", 94215)
onQuest[94215] = nil
ok(State(94215) == "DONE", "recién entregada: hecha al momento")
Kaballaddon.SetLanguage("en")
W.Advance(2)
ok(ui.status:GetText():find("2 of 150 done", 1, true), "en inglés")
for k in pairs(ns.Strings.enUS) do if k:find("^WR_") and not ns.Strings.esES[k] then ok(false, "falta en español " .. k) end end
SlashCmdList.PLANDEMISIONES("libranzas")
ui.kbTabs.buttons.SEARCH._scripts.OnClick(ui.kbTabs.buttons.SEARCH)
W.Advance(2)
ok(ns.char.tab == "GEAR" and ui.filters:IsShown() and not ui.panels.WRITS:IsShown(), "volver a Buscar misiones")
ok(#W.errors == 0, "sin errores al final (" .. #W.errors .. ")")
print(("%d comprobaciones, %d fallos"):format(checks, fails))
os.exit(fails == 0 and 0 or 1)
