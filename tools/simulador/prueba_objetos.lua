-- Misiones que empiezan con un objeto: de dónde sale (Plan de Misiones, Waypoints.lua).
-- Uso: lua5.1 tools/simulador/prueba_objetos.lua [AddOns] [datos.lua]
-- datos.lua (opcional): devuelve { quests, npcs, objects, items } sacados de un Questie de verdad; enseña un resumen.
local HERE = (arg[0]:match("(.*[/\\])") or "./")
package.path = HERE .. "?.lua;" .. package.path
local W = require("wow")
local ROOT = arg[1] or (HERE .. "../../AddOns")
local fails, checks = 0, 0
local function ok(cond, msg)
    checks = checks + 1
    if not cond then fails = fails + 1; print("FALLO: " .. msg) else print("ok   " .. msg) end
end

W.class, W.race, W.level = "PRIEST", "Human", 20
local at = function(zone, x, y) return { [zone] = { { x, y } } } end
local byItem = function(name, item) return { name = name, questLevel = 20, requiredLevel = 10, zoneOrSort = 40, startedBy = { nil, nil, { item } }, finishedBy = { { 1 } } } end
local DB = {
    quests = {
        [1] = byItem("De bicho", 101), [2] = byItem("De vendedor", 102), [3] = byItem("De cofre", 103), [4] = byItem("De otra misión", 104),
        [5] = byItem("Dentro de una caja", 105), [6] = byItem("Suelto por el mundo", 106), [7] = byItem("Nadie lo sabe", 107),
        [8] = byItem("En círculo", 108), [9] = { name = "Normal", questLevel = 20, requiredLevel = 10, startedBy = { { 1 } }, finishedBy = { { 1 } } },
    },
    npcs = {
        [1] = { name = "Fulano", spawns = at(40, 10, 20) },
        [2] = { name = "Lobo", minLevel = 18, maxLevel = 19, spawns = at(40, 30, 40) },
        [3] = { name = "Lobo viejo", minLevel = 40, maxLevel = 40, spawns = at(41, 1, 2) },
        [4] = { name = "Guardia amigo", minLevel = 18, maxLevel = 18, friendlyToFaction = "A", spawns = at(40, 5, 5) },
        [5] = { name = "Tendera", friendlyToFaction = "A", spawns = at(42, 50, 60) },
        [6] = { name = "Tendera orca", friendlyToFaction = "H", spawns = at(40, 70, 70) },
        [7] = { name = "En mazmorra", minLevel = 20, maxLevel = 20, spawns = at(40, -1, -1) },
    },
    objects = { [1] = { name = "Cofre", spawns = at(40, 15, 25) } },
    items = {
        [101] = { npcDrops = { 4, 3, 2, 7 } }, [102] = { vendors = { 6, 5 } }, [103] = { objectDrops = { 1 } }, [104] = { questRewards = { 9 } },
        [105] = { itemDrops = { 201 } }, [201] = { name = "Caja", npcDrops = { 2 } }, [106] = { npcDrops = {} }, [107] = {},
        [108] = { itemDrops = { 108 }, questRewards = { 8 } },
    },
}
for i = 100, 139 do
    DB.npcs[i] = { name = "Bicho " .. i, minLevel = i - 95, maxLevel = i - 95, spawns = at(41, 20, 20) }
    table.insert(DB.items[106].npcDrops, i)
end
for id, it in pairs(DB.items) do it.name = it.name or ("Objeto " .. id) end
if arg[2] then DB = dofile(arg[2]) end
local function Entity(t) return {
    Get = function(id, k) return t[id] and t[id][k] end,
    GetAll = function(id, keys) if not t[id] then return nil end local o = {}; for i, k in ipairs(keys) do o[i] = t[id][k] end return o end,
    GetAllIds = function() local o = {}; for id in pairs(t) do o[#o + 1] = id end table.sort(o) return o end } end
_G.LibQuestieDB = { Quest = Entity(DB.quests), Npc = Entity(DB.npcs), Item = Entity(DB.items), Object = Entity(DB.objects) }
_G.QuestieLoader = { _modules = {
    ZoneDB = { GetUiMapIdByAreaId = function(_, a) return 1400 + a % 60 end },
    DropDB = { tableWowhead = { [101] = { [2] = 5.4 } } } } }
local bags = {}
C_QuestLog.IsQuestFlaggedCompleted = function() return false end
C_QuestLog.IsOnQuest = function() return false end
C_Item.GetItemCount = function(id) return bags[id] or 0 end

W.Load(ROOT, "Kaballaddon")
W.Load(ROOT, "PlanDeMisiones")
W.Fire("ADDON_LOADED", "PlanDeMisiones")
W.Fire("PLAYER_LOGIN")
W.Fire("PLAYER_ENTERING_WORLD", true, false)
W.Advance(30)
local ns = PlanDeMisiones
ok(#W.errors == 0, "carga sin errores")

local arrow, chat = nil, {}
ns.SetWaypoint = function(_, x, y, title) arrow = { x = x, y = y, title = title } return true end
ns.Print = function(s) chat[#chat + 1] = s end
local function Go(qid) arrow, chat = nil, {}; ns.GoTo(qid, "start"); return table.concat(chat, "\n") end
local tip = {}
GameTooltip.AddLine = function(_, t) tip[#tip + 1] = tostring(t) end
GameTooltip.AddDoubleLine = function(_, a, b) tip[#tip + 1] = tostring(a) .. "=" .. tostring(b) end
local function Tip(qid)
    tip = {}
    ns.UIKit.ShowQuestTooltip({ result = { qid = qid, rec = ns.Quest(qid), questLevel = 20, reqLevel = 10, ready = true } })
    return table.concat(tip, "\n")
end
local has = function(s, t) return s:find(t, 1, true) ~= nil end

if arg[2] then
    local n, known, placed = 0, 0, 0
    local ids = LibQuestieDB.Quest.GetAllIds()
    for _, qid in ipairs(ids) do
        local rec = ns.Quest(qid)
        local item = type(rec.startedBy) == "table" and type(rec.startedBy[3]) == "table" and rec.startedBy[3][1]
        if item then
            n = n + 1
            local list, many = ns.ItemSources(item, rec.zoneOrSort)
            if #list > 0 then known = known + 1 end
            if list[1] and list[1].point then placed = placed + 1 end
            Tip(qid); Go(qid)
            if #list > 0 and (n % 6 == 0 or many) then print(qid, rec.name); for _, l in ipairs(ns.ItemSourceLines(item, rec.zoneOrSort)) do print("      " .. l) end end
        end
    end
    print(("%d misiones con objeto, %d con origen conocido, %d con flecha"):format(n, known, placed))
else
    local t = Tip(1)
    ok(has(t, "Lo suelta: Lobo (18-19)") and has(t, "(30, 40) - 5%"), "ficha: bicho, nivel, sitio y probabilidad")
    local c = Go(1)
    ok(arrow and arrow.x == 30 and has(c, "Lo suelta: Lobo"), "clic: flecha al bicho de tu nivel")
    ok(not has(ns.ItemSourceText(ns.ItemSources(101)[1]), "Guardia"), "no manda a matar a los de tu facción")
    ok(not has(t, "(-1"), "en mazmorra no enseña coordenadas falsas")
    ok(has(Go(2), "Lo vende: Tendera") and arrow.x == 50, "vendedor de tu facción primero")
    ok(has(Go(3), "Está en: Cofre") and arrow.x == 15, "cofre")
    ok(has(Go(4), "Lo da la misión: Normal") and arrow.x == 10, "recompensa de otra misión: a quien la da")
    ok(has(Go(5), "dentro de Caja") and arrow.x == 30, "dentro de otro objeto: a quien suelta la caja")
    ok(has(Go(6), "40 bichos distintos") and arrow, "botín suelto: lo dice y lleva al mejor")
    ok(ns.QuestPoint(6, "start") == nil, "botín suelto: no se pinta en un sitio del mapa")
    ok(has(Go(7), "Questie no sabe") and not arrow, "sin datos: lo dice")
    Go(8)
    ok(#W.errors == 0, "objetos en círculo: no se cuelga")
    ok(not has(Go(9), "objeto") and arrow.x == 10, "misión normal: como siempre")
    bags[101] = 1
    ok(has(Go(1), "Ya lo llevas") and not arrow, "si ya lo llevas, avisa")
    Kaballaddon.SetLanguage("en")
    ok(has(Tip(2), "Sold by: Tendera"), "en inglés")
    for k in pairs(ns.Strings.enUS) do if k:find("^SRC_") and not ns.Strings.esES[k] then ok(false, "falta en español " .. k) end end
end
ok(#W.errors == 0, "sin errores al final (" .. #W.errors .. ")")
for i = 1, math.min(3, #W.errors) do print(W.errors[i]) end
print(("%d comprobaciones, %d fallos"):format(checks, fails))
os.exit(fails == 0 and 0 or 1)
