-- Cadenas con un primer paso opcional. Uso: lua5.1 tools/simulador/prueba_cadenas.lua [AddOns]
local HERE = (arg[0]:match("(.*[/\\])") or "./")
package.path = HERE .. "?.lua;" .. package.path
local W = require("wow")
local ROOT = arg[1] or (HERE .. "../../AddOns")
local fails, checks = 0, 0
local function ok(cond, msg)
    checks = checks + 1
    if not cond then fails = fails + 1; print("FALLO: " .. msg) else print("ok   " .. msg) end
end

W.class, W.race, W.level = "PALADIN", "Human", 45
local function Q(name, npc, extra)
    local q = { name = name, questLevel = 46, requiredLevel = 40, startedBy = { { npc } }, finishedBy = { { 3 } } }
    for k, v in pairs(extra or {}) do q[k] = v end
    return q
end
local DB = {
    quests = {
        [2861] = Q("Tabetha's Task", 2, { nextQuestInChain = 2846, breadcrumbForQuestId = 2846 }),
        [2846] = Q("Tiara of the Deep", 3, { breadcrumbs = { 2861 } }),
        [10] = Q("De la Horda", 1), [11] = Q("De la Alianza", 2), [12] = Q("Con dos previas", 3, { breadcrumbs = { 10, 11 } }),
        [20] = Q("Primera", 3), [21] = Q("Opcional", 3, { preQuestSingle = { 20 } }),
        [22] = Q("Final", 3, { preQuestGroup = { 23, 21 } }), [23] = Q("Media", 3, { breadcrumbs = { 21 } }),
        [30] = Q("Bucle A", 3, { breadcrumbs = { 31 } }), [31] = Q("Bucle B", 3, { breadcrumbs = { 30 } }),
    },
    npcs = { [1] = { name = "H", friendlyToFaction = "H" }, [2] = { name = "A", friendlyToFaction = "A" }, [3] = { name = "Tabetha", friendlyToFaction = "AH" } },
}
local function Entity(t) return {
    Get = function(id, k) return t[id] and t[id][k] end,
    GetAll = function(id, keys) if not t[id] then return nil end local o = {}; for i, k in ipairs(keys) do o[i] = t[id][k] end return o end,
    GetAllIds = function() local o = {}; for id in pairs(t) do o[#o + 1] = id end table.sort(o) return o end } end
_G.LibQuestieDB = { Quest = Entity(DB.quests), Npc = Entity(DB.npcs), Item = Entity({}), Object = Entity({}) }
_G.QuestieLoader = { _modules = {} }
W.Load(ROOT, "Kaballaddon")
for _, f in ipairs({ "PlanDeMisiones", "PlanDeMazmorra" }) do W.Load(ROOT, f) end
local ns = PlanDeMisiones
local done, log = {}, {}
ns.IsCompleted = function(id) return done[id] or false end
ns.IsOnQuest = function(id) return log[id] or false end
ns.QuestReadyToTurnIn = function() return false end
local function Ids(qid)
    local o = {}
    for _, s in ipairs(ns.QuestChain(qid)) do o[#o + 1] = s.qid .. (s.optional and "?" or "") end
    return table.concat(o, " ")
end

ok(Ids(2846) == "2861? 2846", "Tabetha's Task sale antes de Tiara, opcional: " .. Ids(2846))
ok(ns.NextStep(2846).qid == 2846, "la flecha no obliga a hacer la opcional")
local rows = ns.DungeonQuestRows({ { qid = 2846, rec = ns.Quest(2846), questLevel = 46, reqLevel = 40, ready = true } })
ok(#rows == 2 and rows[1].quest.qid == 2861 and rows[1].quest.optional and rows[2].depth == 1, "Plan de Mazmorra las pinta juntas")
log[2861] = true
ok(ns.NextStep(2846).qid == 2861, "con la opcional en el registro, la flecha va a ella")
log[2861], done[2861] = nil, true
ok(Ids(2846) == "2861? 2846" and ns.NextStep(2846).qid == 2846, "hecha la opcional, toca Tiara")
done[2861], log[2846] = nil, true
ok(Ids(2846) == "2846", "con Tiara ya cogida, la opcional no sale")
ok(Ids(12) == "11? 12", "de varias previas, la de tu faccion: " .. Ids(12))
ok(Ids(22) == "20 21 23 22", "si otra mision la exige, deja de ser opcional: " .. Ids(22))
ok(Ids(30) == "31? 30", "un bucle no se cuelga: " .. Ids(30))

print(("%d comprobaciones, %d fallos"):format(checks, fails))
os.exit(fails == 0 and 0 or 1)
