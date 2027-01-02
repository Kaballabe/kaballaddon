local ADDON = ...
-- Plan de Equipo shares Plan de Misiones' namespace (items, stats, class weights, quest search, waypoints).
local ns = PlanDeMisiones
local D = ns.Data

ns.EQUIPO_VERSION = "1.9.0"
ns.EQUIPO_ICON = "Interface\\Icons\\INV_Chest_Plate06"

local E = {}
ns.Equipo = E

-- Comparar con lo que llevas puesto (UPGRADE en Plan de Misiones y Plan de Mazmorra, "solo mejoras",
-- consejo de tiradas y el +X% al pasar el ratón): los puntos más bajos entre los huecos que la pieza
-- reemplazaría. Sin Plan de Equipo no existe y esos módulos no comparan.
local equippedScoreCache
function ns.ResetEquippedCache() equippedScoreCache = nil end

function ns.EquippedScore(equipLoc, classFile, selected, role)
    local slots = D.INV_SLOTS[equipLoc]
    if not slots then return nil end
    equippedScoreCache = equippedScoreCache or {}
    local best
    for _, slot in ipairs(slots) do
        local s = equippedScoreCache[slot]
        if s == nil then
            local link = GetInventoryItemLink("player", slot)
            s = link and ns.Score(ns.ReadStats(link), classFile, selected, role) or 0
            equippedScoreCache[slot] = s
        end
        if best == nil or s < best then best = s end
    end
    return best
end

function E.Es() return ns.GetLang() == "esES" end
function E.T(es, en) return E.Es() and es or en end
local T = E.T

---------------------------------------------------------------------------
-- Settings (per character, inside Plan de Misiones' character data)
---------------------------------------------------------------------------
local DEFAULTS = { mode = "WORST", dots = true, weapon = "ALL", tooltip = true } -- tooltip: % de mejora al pasar el ratón por una pieza -- weapon: ALL | 1H | 2H (mano derecha)
-- tablas: collapsed = apartados plegados { QUEST = true, ... }; tracked = mejoras que sigues { [objeto] = {...} }
-- bells = campanas encendidas { [bicho] = { sec = 10|5, name } } (ver Campana.lua)
local TABLES = { "collapsed", "tracked", "bells" }

function E.Settings()
    local c = ns.char
    if not c then
        local d = {}
        for k, v in pairs(DEFAULTS) do d[k] = v end
        for _, k in ipairs(TABLES) do d[k] = {} end
        return d
    end
    c.equipo = c.equipo or {}
    for k, v in pairs(DEFAULTS) do
        if c.equipo[k] == nil then c.equipo[k] = v end
    end
    for _, k in ipairs(TABLES) do
        if type(c.equipo[k]) ~= "table" then c.equipo[k] = {} end
    end
    return c.equipo
end

---------------------------------------------------------------------------
-- Funciones de objetos del juego: en clientes nuevos algunas solo existen dentro de C_Item
---------------------------------------------------------------------------
local function ItemFn(name)
    local ci = rawget(_G, "C_Item")
    if type(ci) == "table" and type(ci[name]) == "function" then return ci[name] end
    local g = rawget(_G, name)
    if type(g) == "function" then return g end
end
E.ItemFn = ItemFn

---------------------------------------------------------------------------
-- Slots: inventory slot, the search filter that finds items for it, the paper doll button
---------------------------------------------------------------------------
E.SLOTS = {
    { inv = 1,  key = "HEAD",     button = "CharacterHeadSlot",          g = "HEADSLOT",          es = "Cabeza",         en = "Head" },
    { inv = 2,  key = "NECK",     button = "CharacterNeckSlot",          g = "NECKSLOT",          es = "Cuello",         en = "Neck" },
    { inv = 3,  key = "SHOULDER", button = "CharacterShoulderSlot",      g = "SHOULDERSLOT",      es = "Hombros",        en = "Shoulder" },
    { inv = 15, key = "BACK",     button = "CharacterBackSlot",          g = "BACKSLOT",          es = "Espalda",        en = "Back" },
    { inv = 5,  key = "CHEST",    button = "CharacterChestSlot",         g = "CHESTSLOT",         es = "Pecho",          en = "Chest" },
    { inv = 9,  key = "WRIST",    button = "CharacterWristSlot",         g = "WRISTSLOT",         es = "Muñeca",         en = "Wrist" },
    { inv = 10, key = "HANDS",    button = "CharacterHandsSlot",         g = "HANDSSLOT",         es = "Manos",          en = "Hands" },
    { inv = 6,  key = "WAIST",    button = "CharacterWaistSlot",         g = "WAISTSLOT",         es = "Cintura",        en = "Waist" },
    { inv = 7,  key = "LEGS",     button = "CharacterLegsSlot",          g = "LEGSSLOT",          es = "Piernas",        en = "Legs" },
    { inv = 8,  key = "FEET",     button = "CharacterFeetSlot",          g = "FEETSLOT",          es = "Pies",           en = "Feet" },
    { inv = 11, key = "FINGER",   button = "CharacterFinger0Slot",       g = "FINGER0SLOT",       es = "Dedo 1",         en = "Finger 1" },
    { inv = 12, key = "FINGER",   button = "CharacterFinger1Slot",       g = "FINGER1SLOT",       es = "Dedo 2",         en = "Finger 2" },
    { inv = 16, key = "MAINHAND", button = "CharacterMainHandSlot",      g = "MAINHANDSLOT",      es = "Mano derecha",   en = "Main hand" },
    { inv = 17, key = "OFFHAND",  button = "CharacterSecondaryHandSlot", g = "SECONDARYHANDSLOT", es = "Mano izquierda", en = "Off hand" },
    { inv = 18, key = "RANGED",   button = "CharacterRangedSlot",        g = "RANGEDSLOT",        es = "A distancia",    en = "Ranged" },
}
-- Abalorios: lo que valen está en su efecto de «Uso:» o «Equipar:», no en las stats. Se listan los que puedes
-- conseguir, pero sin % (noScore). Van aparte de E.SLOTS para que ni se marquen ni cuenten en la barra.
E.TRINKETS = {
    { inv = 13, key = "TRINKET", noScore = true, button = "CharacterTrinket0Slot", g = "TRINKET0SLOT", es = "Abalorio 1", en = "Trinket 1" },
    { inv = 14, key = "TRINKET", noScore = true, button = "CharacterTrinket1Slot", g = "TRINKET1SLOT", es = "Abalorio 2", en = "Trinket 2" },
}
E.BY_INV = {}
for _, s in ipairs(E.SLOTS) do E.BY_INV[s.inv] = s end
for _, s in ipairs(E.TRINKETS) do E.BY_INV[s.inv] = s end

local function ClientIsSpanish()
    local loc = GetLocale and GetLocale() or "enUS"
    return loc == "esES" or loc == "esMX"
end

function E.SlotName(s)
    -- the game's own name (in the game's language: only if it is the one chosen in Kaballaddon),
    -- unless it is the generic one shared by both rings / trinkets
    if E.Es() == ClientIsSpanish() then
        local g = rawget(_G, s.g)
        if type(g) == "string" and g ~= "" and s.inv ~= 11 and s.inv ~= 12 and s.inv ~= 13 and s.inv ~= 14 then return g end
    end
    return T(s.es, s.en)
end

---------------------------------------------------------------------------
-- How good each equipped piece is: item level (and quality) corrected by how well its stats suit your class
---------------------------------------------------------------------------
local QUALITY_ADJ = { [0] = -8, [1] = -4, [2] = 0, [3] = 4, [4] = 8, [5] = 12 }
local PRIMARY = { "STR", "AGI", "STA", "INT", "SPI" }
local RELIC_CLASSES = { PALADIN = true, SHAMAN = true, DRUID = true }

local function PlayerClass() return select(2, UnitClass("player")) end

-- Stats used for your class: the ones ticked in Plan de Misiones, or those of your role (Tank, Healer, DPS).
function E.Stats(classFile)
    classFile = classFile or PlayerClass()
    local sel = ns.char and ns.char.statsByClass and ns.char.statsByClass[classFile]
    if sel and next(sel) then return sel end
    local out = {}
    for k in pairs((ns.RoleWeights and ns.RoleWeights(classFile)) or D.WEIGHTS[classFile] or {}) do out[k] = true end
    return out
end

-- Share of the item's main stats (STR / AGI / STA / INT / SPI) that your class uses (0-1), nil if it has none.
function E.ClassFit(stats, classFile)
    if not stats then return nil end
    local total, useful = 0, 0
    for _, k in ipairs(PRIMARY) do
        local v = stats[k]
        if v and v > 0 then
            total = total + v
            if k == "STA" or ns.Weight(classFile, k) >= 1 then useful = useful + v end
        end
    end
    if total == 0 then return nil end
    return useful / total
end

local function ItemLevel(link)
    local detailed = ItemFn("GetDetailedItemLevelInfo")
    if detailed then
        local ok, l = pcall(detailed, link)
        if ok and type(l) == "number" and l > 0 then return l end
    end
    local get = ItemFn("GetItemInfo")
    if not get then return nil end
    local ok, name, _, quality, ilvl = pcall(get, link)
    if ok and name then return ilvl end
end

local function ItemInfo(link)
    local get = ItemFn("GetItemInfo")
    if not get then return nil end
    local ok, name, _, quality, ilvl, _, _, _, _, equipLoc, icon = pcall(get, link)
    if ok and name then return name, quality, ilvl, equipLoc, icon end
end

-- Where an item goes ("INVTYPE_2HWEAPON"...): GetItemInfoInstant works even before the item is cached
local function EquipLoc(link)
    local instant = ItemFn("GetItemInfoInstant")
    if instant then
        local ok, _, _, _, loc = pcall(instant, link)
        if ok and loc and loc ~= "" then return loc end
    end
    local _, _, _, loc = ItemInfo(link)
    return loc
end
E.EquipLoc = EquipLoc

-- A two-handed weapon in the main hand: the off hand stays empty on purpose
function E.TwoHanded()
    local main = GetInventoryItemLink("player", 16)
    return main ~= nil and EquipLoc(main) == "INVTYPE_2HWEAPON"
end

-- Empty slots that don't count as "to improve" (nothing usual goes there yet)
local function SkipEmpty(s, classFile, level)
    if s.inv == 17 and E.TwoHanded() then return true, "TWOHAND" end
    if s.inv == 18 and RELIC_CLASSES[classFile] then return true end
    if (s.inv == 13 or s.inv == 14) and level < 30 then return true end
    if (s.inv == 2 or s.inv == 11 or s.inv == 12) and level < 12 then return true end
    return false
end

---------------------------------------------------------------------------
-- Lo normal a tu nivel para cada hueco, en los mismos puntos que el tooltip (ns.Score: stats por lo que
-- vale cada una para tu clase y rol): una pieza verde de nivel de objeto = tu nivel + 2, con sus stats
-- en las dos que más te valen, más la armadura y el DPS de arma que suele traer. Así el % de cada hueco
-- es (puntos de lo que llevas) / (puntos de lo normal) y cambiar una pieza mueve el hueco exactamente
-- lo mismo que dice el «Plan de Equipo: +X%» del tooltip.
---------------------------------------------------------------------------
-- Puntos de stats de una verde por nivel de objeto (≈ 0,5) por lo que pesa el hueco
local STAT_SLOT = { [1] = 1, [2] = 0.56, [3] = 0.75, [5] = 1, [6] = 0.75, [7] = 1, [8] = 0.75, [9] = 0.56,
    [10] = 0.75, [11] = 0.56, [12] = 0.56, [15] = 0.56, [16] = 0.42, [17] = 0.56, [18] = 0.32 }
-- Armadura de una verde por nivel de objeto en el pecho (tela, cuero, malla, placas) y cuánto lleva cada hueco
local ARMOR_PER_ILVL = { 1.4, 2.75, 5.75, 10 }
local ARMOR_SLOT = { [1] = 0.81, [3] = 0.75, [5] = 1, [6] = 0.56, [7] = 0.88, [8] = 0.69, [9] = 0.44, [10] = 0.63 }
local STAT_KEYS = { "STR", "AGI", "STA", "INT", "SPI", "SP", "HEAL" }

-- Los puntos de lo normal para un hueco (inv) a tu nivel. nil si no hay forma de medirlo (abalorios).
function E.ExpectedScore(inv, classFile, selected, level)
    local ilvl = math.max(1, (level or 1) + 2)
    local function W(k) return selected[k] and ns.Weight(classFile, k) or 0 end
    -- las dos stats que más te valen (una verde «del Oso» lleva dos)
    local a, b = 0, 0
    for _, k in ipairs(STAT_KEYS) do
        local w = W(k)
        if w > a then a, b = w, a elseif w > b then b = w end
    end
    local statW = b > 0 and (a + b) / 2 or a
    local score = 0
    local two = inv == 16 and E.TwoHanded()
    local slotMod = two and 1 or STAT_SLOT[inv]
    if not slotMod then return nil end
    score = score + ilvl * 0.5 * slotMod * statW
    local armor = 0
    if ARMOR_SLOT[inv] then
        local t = D.ARMOR[classFile]
        local kind = t and ((level or 1) >= 40 and t[2] or t[1]) or 1
        armor = ilvl * (ARMOR_PER_ILVL[kind] or 1.4) * ARMOR_SLOT[inv]
    elseif inv == 15 then
        armor = ilvl * 0.75
    elseif inv == 17 and D.SHIELD[classFile] and ns.RoleFor and (ns.RoleFor(classFile) == "TANK" or ns.RoleFor(classFile) == "GENERAL") then
        armor = ilvl * 25 -- escudo
    end
    score = score + armor * W("ARMOR")
    if inv == 16 or inv == 18 then
        local dps = ilvl * ((two and 0.8) or (inv == 18 and 0.55) or 0.6)
        score = score + dps * W("DPS")
    end
    return score > 0 and score or nil
end

-- Evaluate every slot: { slot, link, name, quality, ilvl, score, value, fit, empty, pending, marked, reason }
-- value: % de lo normal a tu nivel (100 = lo normal), con los puntos de stats del tooltip.
function E.Evaluate()
    local classFile = PlayerClass()
    local level = UnitLevel("player") or 1
    local selected = E.Stats(classFile)
    local out = {}
    for _, s in ipairs(E.SLOTS) do
        local link = GetInventoryItemLink("player", s.inv)
        local e = { slot = s, link = link }
        if not link then
            e.empty = true
            e.skip, e.skipWhy = SkipEmpty(s, classFile, level)
            e.value = 0
        else
            local name, quality, ilvl, equipLoc, icon = ItemInfo(link)
            if not name then
                e.pending = true
                local id = tonumber(link:match("item:(%d+)"))
                if id and ns.RequestItem then ns.RequestItem(id) end
            else
                e.name, e.quality, e.icon = name, quality, icon
                e.ilvl = ItemLevel(link) or ilvl or 1
                e.stats = ns.ReadStats(link)
                e.fit = E.ClassFit(e.stats, classFile)
                local expected = E.ExpectedScore(s.inv, classFile, selected, level)
                local score = ns.Score(e.stats, classFile, selected)
                if expected and score and next(e.stats or {}) then
                    e.score, e.expected = score, expected
                    e.value = score / expected * 100
                else
                    -- sin stats que contar (abalorios con efecto, piezas raras): por nivel de objeto, como antes
                    local base = e.ilvl + (QUALITY_ADJ[quality or 1] or 0)
                    local factor = e.fit and (0.7 + 0.3 * e.fit) or 0.85
                    e.value = math.max(1, base) * factor / E.Expected(level) * 100
                end
            end
        end
        out[#out + 1] = e
    end
    E.Mark(out)
    E.lastList = out
    return out
end

-- Piezas "de mano izquierda" que no son escudo ni arma (orbes, libros): para paladines y chamanes solo
-- si van de sanador o lanzador. Con hacha y escudo (o subiendo nivel) no tiene sentido ofrecer un orbe.
local HOLDABLE_ONLY_CASTER = { PALADIN = true, SHAMAN = true }
function E.RoleAllows(info)
    if not (info and info.equipLoc == "INVTYPE_HOLDABLE") then return true end
    local classFile = PlayerClass()
    if not HOLDABLE_ONLY_CASTER[classFile] then return true end
    local role = ns.RoleFor and ns.RoleFor(classFile)
    return role == "HEAL" or role == "CASTER"
end

-- Lo que llevas en el hueco con el que se compara: el peor de los dos anillos; con un arma a dos manos
-- solo la mano derecha. nil si ese hueco no cuenta (abalorios bajos, mano izquierda con arma a dos manos).
function E.SlotEntryFor(equipLoc)
    local slots = D.INV_SLOTS and D.INV_SLOTS[equipLoc]
    if not (slots and E.byInv) then return nil end
    local pick
    for _, inv in ipairs(slots) do
        local e = E.byInv[inv]
        if e and not e.pending and not (e.empty and e.skip) then
            local v = e.empty and 0 or (e.value or 0)
            if not pick or v < (pick.empty and 0 or (pick.value or 0)) then pick = e end
        end
    end
    return pick
end

-- Una pieza comparada con lo que llevas, con los puntos de Plan de Misiones (stats por lo que vale cada
-- una para tu clase y rol). inv: compara con ese hueco; sin él, con el peor de los que reemplazaría.
-- Devuelve "up" | "same" | "down" y la diferencia en puntos de % de lo normal a tu nivel: lo mismo que se
-- mueve el % de ese hueco en la ventana (de 52% a 83% = +31%). Antes era relativo a lo que llevas, y con
-- una pieza floja cualquier cosa salía +400%. nil si no se puede comparar.
function E.CompareInfo(info, inv)
    if not (info and ns.Score) then return nil end
    local classFile = PlayerClass()
    local selected = E.Stats(classFile)
    local stats = (info.link and ns.ReadStats(info.link)) or info.stats
    local score = ns.Score(stats, classFile, selected)
    if not score then return nil end
    local equipped
    if inv then
        local link = GetInventoryItemLink("player", inv)
        equipped = link and ns.Score(ns.ReadStats(link), classFile, selected) or 0
    else
        equipped = ns.EquippedScore(info.equipLoc, classFile, selected) or 0
    end
    local kind = (score > equipped and "up") or (score < equipped and "down") or "same"
    local slots = D.INV_SLOTS[info.equipLoc]
    local expected = E.ExpectedScore(inv or (slots and slots[1]), classFile, selected, UnitLevel("player") or 1)
    local diff
    if expected then
        diff = math.floor((score - equipped) / expected * 100 + 0.5)
    elseif equipped > 0 then
        diff = math.floor((score / equipped - 1) * 100 + 0.5) -- sin «lo normal» (abalorios): relativo
    elseif score > 0 then diff = 100
    else diff = 0 end
    return kind, diff
end

-- Marks the pieces to improve: the worst one, or every one clearly below your own average (15 % under it).
function E.Mark(list)
    local mode = E.Settings().mode
    local sum, n = 0, 0
    for _, e in ipairs(list) do
        if not e.empty and not e.pending and e.value then sum, n = sum + e.value, n + 1 end
    end
    local avg = n > 0 and sum / n or 0
    E.average = avg
    if mode == "BELOW" then
        for _, e in ipairs(list) do
            if e.empty and not e.skip then
                e.marked, e.reason = true, "EMPTY"
            elseif e.value and not e.empty and not e.pending and e.value < avg * 0.85 then
                e.marked, e.reason = true, "BELOW"
            end
        end
    else
        local worst
        for _, e in ipairs(list) do
            if not e.pending and not (e.empty and e.skip) and e.value then
                if not worst or e.value < worst.value then worst = e end
            end
        end
        if worst then worst.marked, worst.reason = true, worst.empty and "EMPTY" or "WORST" end
    end
    -- order for the window: worst first
    local order = {}
    for _, e in ipairs(list) do order[#order + 1] = e end
    table.sort(order, function(a, b)
        local av = (a.empty and a.skip) and 1e6 or (a.pending and 1e5) or a.value or 0
        local bv = (b.empty and b.skip) and 1e6 or (b.pending and 1e5) or b.value or 0
        if av ~= bv then return av < bv end
        return a.slot.inv < b.slot.inv
    end)
    E.ordered = order
    E.byInv = {}
    for _, e in ipairs(list) do E.byInv[e.slot.inv] = e end
end

-- % of each piece on the same scale as the bar (100 = normal for your level), so its colour means the same
function E.Percent(e)
    if not (e and e.value) or e.empty then return nil end
    return math.floor(e.value + 0.5)
end

-- Cómo va tu equipo comparado con lo normal a tu nivel (la barra de 4 tramos).
-- Lo normal: una pieza verde de nivel de objeto = tu nivel + 2 con stats de tu clase. Las casillas vacías
-- (las que cuentan) valen 0. Devuelve el % (100 = lo normal) y el tramo: UNDER, OK, SUPER o GOD.
E.TIERS = {
    { key = "UNDER", max = 70,  r = 0.62, g = 0.62, b = 0.62, es = "Flojo",    en = "Under" },
    { key = "OK",    max = 90,  r = 0.12, g = 1,    b = 0,    es = "Bien",     en = "OK" },
    { key = "SUPER", max = 105, r = 0,    g = 0.44, b = 0.87, es = "Muy bien", en = "Great" },
    { key = "GOD",   max = 130, r = 1,    g = 0.5,  b = 0,    es = "Dios",     en = "Godlike" },
}
function E.Tier(pct)
    for _, t in ipairs(E.TIERS) do
        if (pct or 0) < t.max then return t end
    end
    return E.TIERS[#E.TIERS]
end
function E.Expected(level)
    return math.max(1, (level or 1) + 2)
end
function E.Rating(list)
    list = list or E.lastList
    if not list then return nil end
    local sum, n = 0, 0
    for _, e in ipairs(list) do
        if e.empty then
            if not e.skip then n = n + 1 end
        elseif not e.pending and e.value then
            sum, n = sum + e.value, n + 1
        end
    end
    if n == 0 then return nil end
    local pct = math.floor(sum / n + 0.5)
    return pct, E.Tier(pct)
end

---------------------------------------------------------------------------
-- Where to find upgrades for one slot: quest rewards (Plan de Misiones) and dungeon loot (Plan de Mazmorra)
---------------------------------------------------------------------------
-- Mano derecha: solo armas de una mano (sin las de mano izquierda) o solo de dos manos
if D.SLOT_LOCS and not D.SLOT_LOCS.MAINHAND1H then
    D.SLOT_LOCS.MAINHAND1H = { INVTYPE_WEAPON = true, INVTYPE_WEAPONMAINHAND = true }
end
local function SlotKey(s)
    if s.key == "MAINHAND" then
        local w = E.Settings().weapon
        if w == "1H" then return "MAINHAND1H" elseif w == "2H" then return "WEAPON2H" end
    end
    return s.key
end
E.SlotKey = SlotKey

local function Over(s)
    local classFile = PlayerClass()
    local level = UnitLevel("player") or 1
    return {
        class = classFile, isPlayerClass = true, classFlag = ns.ClassId(classFile) and 2 ^ (ns.ClassId(classFile) - 1) or nil,
        armorMode = "AUTO", slot = SlotKey(s), maxLevel = level + 3, onlyReady = false,
        -- abalorios: sin puntos no hay «mejor» ni «peor», así que no se descarta ninguno por sus stats
        onlyUpgrades = not s.noScore, stats = s.noScore and {} or E.Stats(classFile),
    }
end

-- Si ya llevas puesto ese abalorio (en cualquiera de los dos huecos)
local function WearingTrinket(id)
    for _, s in ipairs(E.TRINKETS) do
        local link = GetInventoryItemLink("player", s.inv)
        if link and tonumber(link:match("item:(%d+)")) == id then return true end
    end
    return false
end

-- Sin puntos: primero los de mejor calidad y, a igual calidad, los de más nivel
local function TrinketSort(a, b)
    local x, y = a.info, b.info
    if (x.quality or 0) ~= (y.quality or 0) then return (x.quality or 0) > (y.quality or 0) end
    if (x.reqLevel or 0) ~= (y.reqLevel or 0) then return (x.reqLevel or 0) > (y.reqLevel or 0) end
    return (x.id or 0) < (y.id or 0)
end

-- Dungeons worth doing for gear around your level (not announced ones)
function E.DungeonsNear(level)
    local out = {}
    local loreOn = ns.LoreOn and ns.LoreOn()
    for _, d in ipairs(ns.Dungeons or {}) do
        -- con Lore Accurate, no las de la otra facción
        if not d.soon and level + 3 >= d.min and level <= d.max + 2 and not (loreOn and ns.DungeonLore(d) == 0) then
            out[#out + 1] = d
        end
    end
    return out
end

-- Fabricado: lo que sabes hacer o puedes aprender (Plan de Oficios) y lo que te puede hacer alguien de la
-- hermandad, que mejora este hueco. Devuelve la lista (las que ya sabes primero, luego por lo que mejoran),
-- si faltan datos de algún objeto (el juego aún no los ha mandado) y si Plan de Oficios no está.
-- Lo que se liga al recogerlo (BoP) no te lo puede hacer otro: eso no sale como «hermandad».
local function BindOnPickup(id)
    local gi = ItemFn("GetItemInfo")
    if not gi then return false end
    local ok, name, _, _, _, _, _, _, _, _, _, _, _, _, bind = pcall(gi, id)
    if not ok or not name then return nil end -- aún no ha llegado
    return bind == 1
end
E.BindOnPickup = BindOnPickup

local CRAFT_MAX = 10
local NOBODY_MAX = 3 -- «Nadie aún»: como mucho estas
function E.CraftedUpgrades(s)
    local K = rawget(_G, "Kaballaddon")
    local o = K and K.Module and K.Module("oficios")
    if not (o and o.gear) then return {}, false, true end
    local over = Over(s)
    local ctx = ns.BuildContext(over)
    local level = UnitLevel("player") or 1
    local locs = D.SLOT_LOCS and D.SLOT_LOCS[ctx.slot]
    local function accept(id, loc)
        if loc and locs and not locs[loc] then return false end -- descarte rápido, sin pedir el objeto
        local info = ns.GetItem(id)
        if ns.SlotMatches then return ns.SlotMatches(info, ctx.slot) and true or false end
        return true
    end
    local ok, list = pcall(o.gear, accept)
    if not ok or type(list) ~= "table" then list = {} end
    local pending = false
    -- de la hermandad: se junta con lo mío (si ya sé hacerlo, no hace falta pedirlo)
    if o.guildGear then
        local okG, guild = pcall(o.guildGear, accept)
        if okG and type(guild) == "table" and #guild > 0 then
            local mine = {}
            for _, c in ipairs(list) do mine[c.item] = c end
            for _, g in ipairs(guild) do
                local c = mine[g.item]
                if not (c and c.known) then
                    local bop = BindOnPickup(g.item)
                    if bop == nil then
                        pending = true
                    elseif not bop then
                        if c then
                            c.guild = g.crafters
                        else
                            c = { item = g.item, line = g.line, prof = g.prof, guild = g.crafters, known = false,
                                name = (ns.GetItem(g.item) or {}).name }
                            list[#list + 1] = c
                            mine[g.item] = c
                        end
                    end
                end
            end
        end
    end
    -- «Nadie aún»: se fabrica, pero ni tú ni nadie de la hermandad sabe hacerlo (se puede pedir en el Tablón)
    if o.allGear then
        local mine = {}
        for _, c in ipairs(list) do mine[c.item] = true end
        local okA, all = pcall(o.allGear, accept)
        if okA and type(all) == "table" then
            for _, a in ipairs(all) do
                if not mine[a.item] then
                    local bop = BindOnPickup(a.item)
                    if bop == nil then
                        pending = true
                    elseif not bop then
                        list[#list + 1] = { item = a.item, line = a.line, prof = a.prof, nobody = true, known = false,
                            skill = a.skill, price = a.price, priceText = a.priceText, costText = a.costText,
                            name = (ns.GetItem(a.item) or {}).name }
                    end
                end
            end
        end
    end
    local out = {}
    for _, c in ipairs(list) do
        local info = ns.GetItem(c.item)
        if not info.stats and not info.link then
            pending = true
        elseif (info.reqLevel or 1) <= level + 3 and ns.CanUse(ctx.class, info, level, ctx.armorMode) and E.RoleAllows(info) then
            local score = ns.Score(info.stats, ctx.class, ctx.stats)
            if score and not (ctx.hasStats and score == 0) then
                local equipped = not s.noScore and D.INV_SLOTS[info.equipLoc] and ns.EquippedScore(info.equipLoc, ctx.class, ctx.stats) or nil
                local good = score > (equipped or 0)
                if s.noScore then good = not WearingTrinket(info.id) end
                if good then
                    out[#out + 1] = { info = info, score = score, equipped = equipped, craft = c }
                end
            end
        end
    end
    table.sort(out, function(a, b)
        local ga = a.craft.known and 0 or (a.craft.nobody and 2 or 1)
        local gb = b.craft.known and 0 or (b.craft.nobody and 2 or 1)
        if ga ~= gb then return ga < gb end
        if s.noScore then return TrinketSort(a, b) end
        return a.score > b.score
    end)
    if s.noScore then return out, pending, false end -- hay pocos y no se sabe cuáles son mejores: salen todos
    local nobody = 0
    for i = #out, 1, -1 do
        if out[i].craft.nobody then
            nobody = nobody + 1
        end
    end
    -- las de «Nadie aún» van al final: se quitan las que sobran por abajo
    for i = #out, 1, -1 do
        if nobody > NOBODY_MAX and out[i].craft.nobody then
            table.remove(out, i)
            nobody = nobody - 1
        end
    end
    for i = #out, CRAFT_MAX + 1, -1 do out[i] = nil end
    return out, pending, false
end

-- Quien de la hermandad te lo hace: «Ana · Herrería 210 · en línea» (o «hace 3 d»)
function E.CrafterText(g)
    local K = rawget(_G, "Kaballaddon")
    local when
    if g.online then
        when = "|cff40ff40" .. T("en línea", "online") .. "|r"
    elseif g.seen and K and K.Ago then
        when = "|cffb0b0b0" .. (T("visto %s", "seen %s")):format(K.Ago(g.seen)) .. "|r"
    else
        when = "|cffb0b0b0" .. T("desconectado", "offline") .. "|r"
    end
    local prof = g.prof and (" · " .. g.prof .. (g.rank and g.rank > 0 and (" " .. g.rank) or "")) or ""
    return (g.name or "?") .. "|cff808080" .. prof .. "|r · " .. when
end

-- Los que te la hacen, en una línea: «Ana, Luis, Pepe +2» (verde si está conectado, gris si no)
local NAMES_MAX = 3
function E.CrafterNames(list, max)
    max = max or NAMES_MAX
    list = list or {}
    local parts = {}
    for i, g in ipairs(list) do
        if i > max then break end
        parts[#parts + 1] = (g.online and "|cff40ff40" or "|cffb0b0b0") .. (g.name or "?") .. "|r"
    end
    local more = #list - max
    return table.concat(parts, "|cff808080, |r") .. (more > 0 and (" |cff808080+" .. more .. "|r") or "")
end

-- Si te la puede hacer alguien de la hermandad (no la sabes hacer tú y no se liga al recogerla)
function E.IsGuildCraft(c)
    return c and not c.known and not c.nobody and c.guild and c.guild[1] and true or false
end

local function Encargos()
    local K = rawget(_G, "Kaballaddon")
    local enc = K and K.Module and K.Module("encargos")
    return enc and enc.request and enc or nil
end

-- Para «Siguiendo»: quién de la hermandad te hace una pieza fabricada que sigues.
-- nil si la sabes hacer tú, si se liga al recogerla o si nadie la sabe hacer.
function E.GuildCraftFor(id, rec)
    if not id or (rec and rec.known) then return nil end
    local K = rawget(_G, "Kaballaddon")
    local o = K and K.Module and K.Module("oficios")
    if not (o and o.guildCrafters) then return nil end
    local ok, list = pcall(o.guildCrafters, id)
    if not ok or type(list) ~= "table" or not list[1] then return nil end
    if BindOnPickup(id) == true then return nil end
    return { item = id, line = list[1].line, prof = list[1].prof, guild = list, known = false,
        name = (ns.GetItem(id) or {}).name }
end

-- Susurro: deja escrito en el chat «¿Me puedes fabricar [objeto]?» para esa persona; lo mandas tú con Intro
function E.WhisperCrafter(c, g)
    if not (c and g and g.name) then return false end
    local info = ns.GetItem(c.item) or {}
    local what = info.link or info.name or c.name or "?"
    local text = (T("¿Me puedes fabricar %s?", "Could you craft %s for me?")):format(what)
    local tell, insert = rawget(_G, "ChatFrame_SendTell"), rawget(_G, "ChatEdit_InsertLink")
    if tell and insert then
        tell(g.name)
        insert(text)
        return true
    end
    local open = rawget(_G, "ChatFrame_OpenChat")
    if open then
        open("/w " .. g.name .. " " .. text)
        return true
    end
    if tell then tell(g.name) return true end
    return false
end

-- Encargo: abre «Nuevo encargo» de Plan de Encargos ya rellenado, para esa persona (g) o para toda la
-- hermandad (g = nil). Se publica con el botón del formulario (un clic tuyo). Sin Plan de Encargos, susurro.
function E.AskGuildCraft(c, g)
    if not c then return false end
    local enc = Encargos()
    if enc then
        enc.request({ type = "fab", item = c.item, prof = (g and g.line) or c.line, target = g and g.name or nil })
        return true
    end
    if g then return E.WhisperCrafter(c, g) end
    local K = rawget(_G, "Kaballaddon")
    if K and K.Print then
        K.Print(T("Para pedirlo en el Tablón hace falta Plan de Encargos.", "Asking on the board needs Request Plan."), "Plan de Equipo")
    end
    return false
end

-- Lo que sale al hacer clic en una pieza que te hace alguien de la hermandad: a quién y cómo pedírsela
local MENU_MAX = 5
function E.GuildCraftMenu(c)
    local items = {}
    if not E.IsGuildCraft(c) then return items end
    local enc = Encargos()
    items[#items + 1] = { title = true, text = c.name or (ns.GetItem(c.item) or {}).name or T("Pedir que te la hagan", "Ask for it") }
    for i, g in ipairs(c.guild) do
        if i > MENU_MAX then
            items[#items + 1] = { title = true, text = (T("y %d más", "and %d more")):format(#c.guild - MENU_MAX) }
            break
        end
        if enc then
            items[#items + 1] = { text = T("Encargo a ", "Request to ") .. E.CrafterText(g), func = function() E.AskGuildCraft(c, g) end }
            items[#items + 1] = { text = "    " .. (T("Susurrar a %s", "Whisper %s")):format(g.name or "?"), func = function() E.WhisperCrafter(c, g) end }
        else
            items[#items + 1] = { text = T("Susurrar a ", "Whisper ") .. E.CrafterText(g), func = function() E.WhisperCrafter(c, g) end }
        end
    end
    items[#items + 1] = { divider = true }
    if enc then
        items[#items + 1] = { text = T("Encargo a toda la hermandad", "Request to the whole guild"), func = function() E.AskGuildCraft(c, nil) end }
    else
        items[#items + 1] = { title = true, text = T("Con Plan de Encargos podrías dejarlo en el Tablón.", "With Request Plan you could post it on the board.") }
    end
    if c.go then
        items[#items + 1] = { text = T("Flecha a donde se aprende la receta", "Waypoint to where the recipe is learnt"), func = c.go }
    end
    return items
end

-- «Nadie aún»: un encargo para toda la hermandad en el Tablón (Plan de Encargos), por si alguien la aprende
function E.AskBoard(c)
    local K = rawget(_G, "Kaballaddon")
    local enc = K and K.Module and K.Module("encargos")
    if enc and enc.request then
        enc.request({ type = "fab", item = c.item, prof = c.line })
    elseif K and K.Print then
        K.Print(T("Para pedirlo en el Tablón hace falta Plan de Encargos.", "Asking on the board needs Request Plan."), "Plan de Equipo")
    end
end

---------------------------------------------------------------------------
-- Drops: lo que sueltan los bichos fuera de las mazmorras (datos de Questie)
---------------------------------------------------------------------------
-- Índice: hueco del objeto -> objetos que suelta algún bicho. Se hace una vez, poco a poco.
local DROP = { ready = false, building = false, waiting = {}, byLoc = {}, count = 0 }
E.DROP = DROP

function E.BuildDropIndex(onReady)
    if DROP.ready then
        if onReady then onReady() end
        return
    end
    if onReady then DROP.waiting[#DROP.waiting + 1] = onReady end
    local db = rawget(_G, "LibQuestieDB")
    local instant = ItemFn("GetItemInfoInstant")
    if DROP.building then return end
    if not (ns.HasQuestie and ns.HasQuestie() and db.Item.GetAllIds and instant and ns.RunJob) then
        DROP.ready, DROP.failed = true, true
        local waiting = DROP.waiting
        DROP.waiting = {}
        for _, fn in ipairs(waiting) do pcall(fn) end
        return
    end
    DROP.building = true
    local byLoc, count = {}, 0
    ns.RunJob("equipoDrops", function()
        local ids = db.Item.GetAllIds()
        for i = 1, #ids do
            local id = ids[i]
            local by = ns.IGet(id, "npcDrops")
            if type(by) == "table" and by[1] then
                local ok, _, _, _, loc = pcall(instant, id)
                if ok and loc and loc ~= "" and D.INV_SLOTS[loc] then
                    local list = byLoc[loc] or {}
                    byLoc[loc] = list
                    list[#list + 1] = id
                    count = count + 1
                end
            end
            if i % 300 == 0 then coroutine.yield() end
        end
    end, function()
        DROP.byLoc, DROP.count = byLoc, count
        DROP.ready, DROP.building = true, false
        local waiting = DROP.waiting
        DROP.waiting = {}
        for _, fn in ipairs(waiting) do pcall(fn) end
    end)
end

-- Zonas de mazmorra (sus bichos ya salen en «Mazmorras»)
local dungeonAreas
local function DungeonAreas()
    if not dungeonAreas then
        dungeonAreas = {}
        for _, d in ipairs(ns.Dungeons or {}) do
            if d.area then dungeonAreas[d.area] = true end
        end
    end
    return dungeonAreas
end

local NPC_SCAN = 60   -- de un objeto que sueltan muchos bichos, se miran como mucho estos
local DROP_MAX = 15   -- se enseñan como mucho estas (las mejores)
E.DROP_MAX = DROP_MAX

-- El mejor bicho para ir a por un objeto: con % conocido, raro o élite, y de tu nivel
local function BestDropper(id, by, level, letter)
    local areas = DungeonAreas()
    local best, bestScore, valid = nil, nil, 0
    for i, npcId in ipairs(by) do
        if i > NPC_SCAN then break end
        local zone = ns.NGet(npcId, "zoneID") or 0
        local lo = ns.NGet(npcId, "minLevel") or 0
        local hi = ns.NGet(npcId, "maxLevel") or lo
        local friendly = ns.NGet(npcId, "friendlyToFaction")
        local hostile = not (type(friendly) == "string" and friendly ~= "" and letter and friendly:find(letter, 1, true))
        if not areas[zone] and hostile and hi > 0 and lo <= level + 5 then
            valid = valid + 1
            local rank = ns.NGet(npcId, "rank") or 0
            local chance = ns.DropChance and ns.DropChance(id, npcId) or nil
            local sc = (chance or 0) * 10 - math.abs(level - hi) + ((rank == 2 or rank == 4) and 15 or 0) + (rank == 1 and 5 or 0)
            if not bestScore or sc > bestScore then
                bestScore = sc
                best = { id = npcId, name = ns.NGet(npcId, "name"), min = lo, max = hi, rank = rank, chance = chance, zone = zone }
            end
        end
    end
    return best, valid
end

-- done(lista, pendientes): las mejoras que sueltan bichos del mundo para este hueco, las mejores primero
function E.WorldDrops(s, done)
    E.BuildDropIndex(function()
        local out, pending = {}, false
        if DROP.failed then done(out, false, true) return end
        local over = Over(s)
        local ctx = ns.BuildContext(over)
        local level = UnitLevel("player") or 1
        local locs = D.SLOT_LOCS and D.SLOT_LOCS[ctx.slot]
        local letter = ns.FactionLetter and ns.FactionLetter() or nil
        local cands = {}
        for loc, list in pairs(DROP.byLoc) do
            if not locs or locs[loc] then
                for _, id in ipairs(list) do cands[#cands + 1] = id end
            end
        end
        ns.RunJob("equipoDropsSlot", function()
            for i, id in ipairs(cands) do
                local req = ns.IGet(id, "requiredLevel") or 0
                -- muchos abalorios no piden nivel (0)
                if req <= level + 3 and (req >= level - 15 or (s.noScore and req == 0)) then
                    local info = ns.GetItem(id)
                    if not info.stats and not info.link then
                        pending = true
                    elseif (info.reqLevel or 1) <= level + 3
                        and (not ns.SlotMatches or ns.SlotMatches(info, ctx.slot))
                        and ns.CanUse(ctx.class, info, level, ctx.armorMode) and E.RoleAllows(info) then
                        local score, equipped, isUp
                        score = ns.Score(info.stats, ctx.class, ctx.stats)
                        if s.noScore then
                            isUp = (info.quality or 2) >= 2 and not WearingTrinket(id)
                        elseif score and not (ctx.hasStats and score == 0) then
                            equipped = D.INV_SLOTS[info.equipLoc] and ns.EquippedScore(info.equipLoc, ctx.class, ctx.stats) or nil
                            isUp = score > (equipped or 0)
                        end
                        do
                            if isUp then
                                local by = ns.IGet(id, "npcDrops") or {}
                                local npc, valid = BestDropper(id, by, level, letter)
                                if npc then
                                    out[#out + 1] = { info = info, score = score, equipped = equipped, npc = npc,
                                        many = #by > 10, droppers = valid }
                                end
                            end
                        end
                    end
                end
                if i % 25 == 0 then coroutine.yield() end
            end
        end, function()
            table.sort(out, s.noScore and TrinketSort or function(a, b) return a.score > b.score end)
            local total = #out
            for i = #out, DROP_MAX + 1, -1 do out[i] = nil end
            done(out, pending, false, total)
        end)
    end)
end

-- Flecha al bicho (su primer sitio conocido, mejor en su propia zona)
function E.GoToNpc(npc)
    if not npc then return end
    local spawns = ns.NGet(npc.id, "spawns")
    if type(spawns) ~= "table" then return end
    local zone = (type(spawns[npc.zone]) == "table" and spawns[npc.zone][1]) and npc.zone or nil
    if not zone then
        for z, list in pairs(spawns) do
            if type(list) == "table" and list[1] then zone = z break end
        end
    end
    local pt = zone and spawns[zone][1]
    if not pt then return end
    local map, x, y = ns.AreaToMap(zone, pt[1], pt[2])
    if map then ns.SetWaypoint(map, x, y, npc.name or "?") end
end

function E.NpcZoneName(npc)
    if not npc then return "" end
    local spawns = ns.NGet(npc.id, "spawns")
    local zone = npc.zone
    if (not zone or zone == 0) and type(spawns) == "table" then
        for z in pairs(spawns) do zone = z break end
    end
    return (zone and ns.ZoneName and ns.ZoneName(zone)) or ""
end

---------------------------------------------------------------------------
-- Seguimiento: mejoras que quieres conseguir, guardadas por personaje hasta que te las pones
-- tracked[objeto] = { inv = hueco, kind = "quest"|"dungeon"|"drop"|"craft", qid, dkey, npc, prof, line, t }
---------------------------------------------------------------------------
function E.IsTracked(id) return id and E.Settings().tracked[id] ~= nil end

function E.Track(id, rec)
    if not id then return end
    rec.t = time and time() or 0
    E.Settings().tracked[id] = rec
end

function E.Untrack(id)
    if id then E.Settings().tracked[id] = nil end
end

function E.ToggleTrack(id, rec)
    if E.IsTracked(id) then E.Untrack(id) else E.Track(id, rec) end
end

-- Lista ordenada (las más recientes primero): { { id, rec } }
function E.TrackedList()
    local out = {}
    for id, rec in pairs(E.Settings().tracked) do out[#out + 1] = { id = id, rec = rec } end
    table.sort(out, function(a, b)
        if (a.rec.t or 0) ~= (b.rec.t or 0) then return (a.rec.t or 0) > (b.rec.t or 0) end
        return a.id < b.id
    end)
    return out
end

-- Las que ya llevas puestas dejan de seguirse solas. Devuelve cuántas se quitaron.
function E.PruneTracked()
    local isEquipped = ItemFn("IsEquippedItem")
    if not isEquipped then return 0 end
    local n = 0
    for id in pairs(E.Settings().tracked) do
        local ok, on = pcall(isEquipped, id)
        if ok and on then
            E.Settings().tracked[id] = nil
            n = n + 1
        end
    end
    return n
end

function E.DungeonByKey(key)
    for _, d in ipairs(ns.Dungeons or {}) do
        if d.key == key then return d end
    end
end

-- done({ quests = {...}, dungeons = { {d=, items={...}}, ... }, noDungeons = bool, drops = {...}, crafts = {...} })
function E.FindUpgrades(s, done)
    local over = Over(s)
    local level = UnitLevel("player") or 1
    local result = { quests = {}, dungeons = {}, drops = {} }
    local okc, crafts, craftPending, noOficios = pcall(E.CraftedUpgrades, s)
    if okc then
        result.crafts, result.craftPending, result.noOficios = crafts, craftPending, noOficios
    else
        result.crafts = {}
    end
    local pendingParts = 3
    local function finish()
        pendingParts = pendingParts - 1
        if pendingParts > 0 then return end
        -- los abalorios se han mirado sin stats: que esos ceros no se queden guardados
        if s.noScore then ns.ResetEquippedCache() end
        done(result)
    end
    if ns.FindQuestRewards then
        ns.FindQuestRewards(over, function(list)
            for _, r in ipairs(list) do
                if #result.quests >= 25 then break end
                -- sin orbes ni libros si tu rol no es de sanador o lanzador (E.RoleAllows)
                local items = {}
                for _, it in ipairs(r.items or {}) do
                    if E.RoleAllows(it.info) and not (s.noScore and WearingTrinket(it.info.id)) then items[#items + 1] = it end
                end
                if #items > 0 then
                    if s.noScore then table.sort(items, TrinketSort) end
                    r.items = items
                    result.quests[#result.quests + 1] = r
                end
            end
            finish()
        end)
    else
        finish()
    end
    local okd = pcall(E.WorldDrops, s, function(list, pending, noData, total)
        result.drops, result.dropPending, result.noDrops, result.dropTotal = list, pending, noData, total
        finish()
    end)
    if not okd then
        result.noDrops = true
        finish()
    end
    if ns.DungeonLootFor and ns.BuildDungeonIndex and ns.HasQuestie() then
        ns.BuildDungeonIndex(function()
            -- wings of one instance share mobs: each item only once (in the first wing that has it)
            local seen = {}
            for _, d in ipairs(E.DungeonsNear(level)) do
                local ok, loot = pcall(ns.DungeonLootFor, d, math.max(level, d.min), over)
                if ok and type(loot) == "table" then
                    if s.noScore then table.sort(loot, TrinketSort) end
                    local items = {}
                    for _, it in ipairs(loot) do
                        -- como en misiones: nada que pida más de tu nivel +3 para equiparlo
                        local id = it.info and it.info.id
                        local good = it.upgrade
                        if s.noScore then good = not WearingTrinket(id) end
                        if good and (it.info.reqLevel or 1) <= level + 3 and not (id and seen[id]) and E.RoleAllows(it.info) then
                            items[#items + 1] = it
                            if id then seen[id] = true end
                        end
                        if #items >= 4 and not s.noScore then break end
                    end
                    if #items > 0 then result.dungeons[#result.dungeons + 1] = { d = d, items = items } end
                end
            end
            finish()
        end)
    else
        result.noDungeons = true
        finish()
    end
end

---------------------------------------------------------------------------
-- /equipo diag: por qué no sale algo (sobre todo «Fabricado»)
---------------------------------------------------------------------------
function E.Diag(inv)
    local K = rawget(_G, "Kaballaddon")
    local function P(msg)
        if K and K.Print then K.Print(msg, "Plan de Equipo") else print("Plan de Equipo: " .. msg) end
    end
    local s = E.BY_INV[inv or 0]
    if not s then
        for _, e in ipairs(E.ordered or E.Evaluate()) do
            if e.marked then s = e.slot break end
        end
        s = s or E.SLOTS[1]
    end
    P(("diag %s · %s"):format(ns.EQUIPO_VERSION, E.SlotName(s)))
    P(("GetItemInfoInstant: %s · C_Item.GetItemInfoInstant: %s · GetItemInfo: %s"):format(
        tostring(rawget(_G, "GetItemInfoInstant") ~= nil), tostring(type(rawget(_G, "C_Item")) == "table" and C_Item.GetItemInfoInstant ~= nil),
        tostring(ItemFn("GetItemInfo") ~= nil)))
    local o = K and K.Module and K.Module("oficios")
    if not o then P("Plan de Oficios: no cargado") return end
    local all = function() return true end
    local function count(fn)
        if not fn then return "-" end
        local ok, list = pcall(fn, all)
        if not ok then return "error: " .. tostring(list) end
        return type(list) == "table" and #list or "?"
    end
    P(("Fabricado sin filtrar: tuyas %s · hermandad %s · nadie aún %s"):format(count(o.gear), count(o.guildGear), count(o.allGear)))
    local ok, list, pending, noOficios = pcall(E.CraftedUpgrades, s)
    P(ok and ("Fabricado que mejora %s: %d%s"):format(E.SlotName(s), #list, pending and " (faltan datos de objetos)" or "")
        or ("Fabricado: error " .. tostring(list)))
    P(("Drops: índice %s, %d objetos"):format(DROP.ready and (DROP.failed and "sin datos" or "listo") or "sin hacer", DROP.count or 0))
end
