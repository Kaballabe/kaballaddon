-- Abalorios en Plan de Equipo. Uso: lua5.1 tools/simulador/prueba_abalorios.lua [AddOns]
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
local function Trinket(name, q, req, stats) return { name = name, q = q, req = req, loc = "INVTYPE_TRINKET", class = 4, subClass = 0, stats = stats or {} } end
W.items = {
    [101] = Trinket("Mision A", 2, 40), [102] = Trinket("Mision B", 3, 40),
    [103] = Trinket("Drop sin nivel", 2, 0), [104] = Trinket("Drop de nivel 60", 3, 60),
    [105] = Trinket("Drop gris", 0, 40), [106] = Trinket("Puesto", 3, 40),
    [107] = Trinket("De mazmorra", 3, 42), [108] = Trinket("Fabricado", 2, 40),
    [109] = Trinket("Con stats", 2, 41, { ITEM_MOD_STAMINA_SHORT = 5 }),
    [201] = { name = "Casco", q = 2, req = 40, loc = "INVTYPE_HEAD", class = 4, subClass = 4, stats = { ITEM_MOD_STRENGTH_SHORT = 20 } },
    [202] = { name = "Casco peor", q = 2, req = 40, loc = "INVTYPE_HEAD", class = 4, subClass = 4, stats = { ITEM_MOD_STRENGTH_SHORT = 10 } },
}
W.equipped = { [13] = "|Hitem:106|h", [1] = "|Hitem:202|h" }
local quest = function(name, rewards) return { name = name, questLevel = 45, requiredLevel = 40, startedBy = { { 1 } }, finishedBy = { { 1 } }, rewards = rewards } end
local DB = {
    quests = { [1] = quest("Dos abalorios"), [2] = quest("Un casco"), [3] = quest("El que llevo") },
    npcs = { [1] = { name = "Bicho", zoneID = 440, minLevel = 44, maxLevel = 45, spawns = { [440] = { { 50, 50 } } } } },
    items = {}, objects = {},
}
for id, it in pairs(W.items) do DB.items[id] = { name = it.name, requiredLevel = it.req, class = it.class, subClass = it.subClass } end
for _, id in ipairs({ 103, 104, 105, 106, 109 }) do DB.items[id].npcDrops = { 1 } end
local function Entity(t) return {
    Get = function(id, k) return t[id] and t[id][k] end,
    GetAll = function(id, keys) if not t[id] then return nil end local o = {}; for i, k in ipairs(keys) do o[i] = t[id][k] end return o end,
    GetAllIds = function() local o = {}; for id in pairs(t) do o[#o + 1] = id end table.sort(o) return o end } end
_G.LibQuestieDB = { Quest = Entity(DB.quests), Npc = Entity(DB.npcs), Item = Entity(DB.items), Object = Entity(DB.objects) }
_G.QuestieLoader = { _modules = { ZoneDB = { GetUiMapIdByAreaId = function(_, a) return 1400 + a % 60 end } } }
_G.GetInventoryItemTexture = function() return "icono" end
_G.IsModifiedClick = _G.IsModifiedClick or function() return false end
_G.CharacterTrinket0Slot = CreateFrame("Button", "CharacterTrinket0Slot")
_G.CharacterHeadSlot = CreateFrame("Button", "CharacterHeadSlot")

W.Load(ROOT, "Kaballaddon")
for _, f in ipairs({ "PlanDeMisiones", "PlanDeMazmorra", "PlanDeEquipo" }) do W.Load(ROOT, f) end
W.Fire("PLAYER_LOGIN")
W.Fire("PLAYER_ENTERING_WORLD", true, false)
W.Advance(30)
local ns = PlanDeMisiones
local E = ns.Equipo
local function Run(stop) for _ = 1, 5000 do if stop() then return true end; ns.jobRunner._scripts.OnUpdate(ns.jobRunner); W.Advance(0.05) end end
Run(function() return ns.index.ready end)
ns.index.rewardsByQuest = { [1] = { 101, 102 }, [2] = { 201 }, [3] = { 106 } }
-- mazmorra y Plan de Oficios de mentira: solo interesa lo que Plan de Equipo hace con lo que devuelven
local asked
ns.BuildDungeonIndex = function(fn) fn() end
ns.DungeonLootFor = function(d, _, over)
    asked = over
    if d ~= E.DungeonsNear(45)[1] then return {} end
    return over.slot == "TRINKET" and { { info = ns.GetItem(107), upgrade = false, sources = {} }, { info = ns.GetItem(106), upgrade = false, sources = {} } } or {}
end
local realModule = Kaballaddon.Module
Kaballaddon.Module = function(k)
    if k == "oficios" then return { gear = function(accept) return accept(108, "INVTYPE_TRINKET") and { { item = 108, known = true, prof = "Ingeniería", name = "Fabricado" } } or {} end } end
    return realModule(k)
end

local function Find(inv)
    local res
    E.FindUpgrades(E.BY_INV[inv], function(r) res = r end)
    Run(function() return res end)
    return res
end
local function Ids(list, get) local o = {}; for _, x in ipairs(list or {}) do o[#o + 1] = get(x).info.id end return table.concat(o, ",") end
local self = function(x) return x end

for _, inv in ipairs({ 13, 14 }) do
    local r = Find(inv)
    ok(r and #r.quests == 1 and Ids(r.quests[1].items, self) == "102,101", inv .. ": los dos de la misión, el raro primero, y no el puesto")
    ok(r and Ids(r.drops, self) == "109,103", inv .. ": drops de tu nivel y sin nivel; ni gris, ni de 60, ni el puesto: " .. Ids(r and r.drops, self))
    ok(r and #r.dungeons == 1 and Ids(r.dungeons[1].items, self) == "107", inv .. ": el de mazmorra aunque no sea «mejora»")
    ok(r and Ids(r.crafts, self) == "108", inv .. ": el fabricado")
end
ok(asked.onlyUpgrades == false and next(asked.stats) == nil, "se busca sin stats ni «solo mejoras»")

local h = Find(1)
ok(#h.quests == 1 and Ids(h.quests[1].items, self) == "201" and #h.drops == 0, "la cabeza sigue igual: solo lo que mejora")
ok(asked.onlyUpgrades == true and next(asked.stats) ~= nil, "y se busca con stats")

E.Evaluate()
ok(#E.lastList == 15 and not E.byInv[13] and not E.byInv[14], "los abalorios no cuentan en la barra ni se marcan")
ok(E.CompareLink("|Hitem:109|h") == nil, "ni salen con % al pasar el ratón")

-- La ventana
E.Open(1)
Run(function() return not PlanDeEquipoFrame.loading end)
local F = PlanDeEquipoFrame
F.slotButtons[14]._scripts.OnClick(F.slotButtons[14])
ok(F.selected == 14, "el clic en el hueco lo elige")
Run(function() return not F.loading end)
ok(F.dTitle:GetText() == "Abalorios que puedes conseguir", "título: " .. tostring(F.dTitle:GetText()))
local shown, pct = {}, false
for _, row in ipairs(F.listRows) do
    if row:IsShown() and row.entry.item then
        shown[#shown + 1] = row.entry.id
        if row.line1:GetText():find("%%") then pct = true end
        row._scripts.OnEnter(row)
    end
end
table.sort(shown)
ok(table.concat(shown, ",") == "101,102,103,107,108,109", "salen los seis: " .. table.concat(shown, ","))
ok(not pct, "ninguno lleva %")
F.slotButtons[13]._scripts.OnEnter(F.slotButtons[13])
for _, row in ipairs(F.listRows) do if row.entry.id == 102 then row.star._scripts.OnClick(row.star) break end end
ok(E.IsTracked(102) and E.Settings().tracked[102].inv == 14, "la estrella lo sigue")
F.slotButtons[1]._scripts.OnClick(F.slotButtons[1])
Run(function() return not F.loading end)
local top = F.listRows[2].entry
ok(top.id == 102 and F.listRows[2].line1:GetText():find("%%") == nil, "sale en «Siguiendo» mirando otra pieza, sin %")
IsControlKeyDown = function() return true end
IsAltKeyDown = IsAltKeyDown or function() return false end
CharacterTrinket0Slot._scripts.OnClick(CharacterTrinket0Slot)
ok(F.selected == 13, "Ctrl+clic en la ficha de personaje")
ok(#W.errors == 0, "sin errores" .. (W.errors[1] and (": " .. W.errors[1]) or ""))
print(("%d comprobaciones, %d fallos"):format(checks, fails))
os.exit(fails == 0 and 0 or 1)
