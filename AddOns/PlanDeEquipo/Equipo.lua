local ADDON = ...
-- Plan de Equipo shares Plan de Misiones' namespace (items, stats, class weights, quest search, waypoints).
local ns = PlanDeMisiones
local D = ns.Data

ns.EQUIPO_VERSION = "1.2.0"
ns.EQUIPO_ICON = "Interface\\Icons\\INV_Chest_Plate06"

local E = {}
ns.Equipo = E

function E.Es() return ns.GetLang() == "esES" end
function E.T(es, en) return E.Es() and es or en end
local T = E.T

---------------------------------------------------------------------------
-- Settings (per character, inside Plan de Misiones' character data)
---------------------------------------------------------------------------
local DEFAULTS = { mode = "WORST", dots = true, weapon = "ALL" } -- weapon: ALL | 1H | 2H (mano derecha)

function E.Settings()
    local c = ns.char
    if not c then return DEFAULTS end
    c.equipo = c.equipo or {}
    for k, v in pairs(DEFAULTS) do
        if c.equipo[k] == nil then c.equipo[k] = v end
    end
    return c.equipo
end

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
    { inv = 13, key = "TRINKET",  button = "CharacterTrinket0Slot",      g = "TRINKET0SLOT",      es = "Abalorio 1",     en = "Trinket 1" },
    { inv = 14, key = "TRINKET",  button = "CharacterTrinket1Slot",      g = "TRINKET1SLOT",      es = "Abalorio 2",     en = "Trinket 2" },
    { inv = 16, key = "MAINHAND", button = "CharacterMainHandSlot",      g = "MAINHANDSLOT",      es = "Mano derecha",   en = "Main hand" },
    { inv = 17, key = "OFFHAND",  button = "CharacterSecondaryHandSlot", g = "SECONDARYHANDSLOT", es = "Mano izquierda", en = "Off hand" },
    { inv = 18, key = "RANGED",   button = "CharacterRangedSlot",        g = "RANGEDSLOT",        es = "A distancia",    en = "Ranged" },
}
E.BY_INV = {}
for _, s in ipairs(E.SLOTS) do E.BY_INV[s.inv] = s end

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
    if GetDetailedItemLevelInfo then
        local ok, l = pcall(GetDetailedItemLevelInfo, link)
        if ok and type(l) == "number" and l > 0 then return l end
    end
    local get = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    local ok, name, _, quality, ilvl = pcall(get, link)
    if ok and name then return ilvl end
end

local function ItemInfo(link)
    local get = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    local ok, name, _, quality, ilvl, _, _, _, _, equipLoc, icon = pcall(get, link)
    if ok and name then return name, quality, ilvl, equipLoc, icon end
end

-- Where an item goes ("INVTYPE_2HWEAPON"...): GetItemInfoInstant works even before the item is cached
local function EquipLoc(link)
    if GetItemInfoInstant then
        local ok, _, _, _, loc = pcall(GetItemInfoInstant, link)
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

-- Evaluate every slot: { slot, link, name, quality, ilvl, value, fit, empty, pending, marked, reason }
function E.Evaluate()
    local classFile = PlayerClass()
    local level = UnitLevel("player") or 1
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
                local base = e.ilvl + (QUALITY_ADJ[quality or 1] or 0)
                local factor = e.fit and (0.7 + 0.3 * e.fit) or 0.85
                e.value = math.max(1, base) * factor
            end
        end
        out[#out + 1] = e
    end
    E.Mark(out)
    return out
end

-- Una pieza candidata medida igual que el % de la izquierda (nivel de objeto, calidad y si sus stats
-- son de tu clase), comparada con lo que llevas en ese hueco:
-- "up" (mejora más de un 3%), "same" (más o menos igual), "down" (empeora). También los dos %.
function E.Trend(info, e)
    if not (info and e) then return nil end
    local get = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    local ok, name, _, quality, ilvl = pcall(get, info.link or info.id)
    if not (ok and name and ilvl) then return nil end
    local fit = E.ClassFit(info.stats, PlayerClass())
    local value = math.max(1, ilvl + (QUALITY_ADJ[quality or info.quality or 1] or 0)) * (fit and (0.7 + 0.3 * fit) or 0.85)
    local avg = (E.average and E.average > 0) and E.average or nil
    local newPct = avg and math.floor(value / avg * 100 + 0.5) or nil
    if e.empty or not e.value or e.value <= 0 then return "up", newPct, nil end
    local nowPct = E.Percent(e)
    local r = value / e.value
    if r > 1.03 then return "up", newPct, nowPct end
    if r >= 0.97 then return "same", newPct, nowPct end
    return "down", newPct, nowPct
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

-- % of your own average (100 = average), for the window
function E.Percent(e)
    if not (e and e.value and E.average and E.average > 0) or e.empty then return nil end
    return math.floor(e.value / E.average * 100 + 0.5)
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
        armorMode = "AUTO", slot = SlotKey(s), onlyUpgrades = true, stats = E.Stats(classFile),
        maxLevel = level + 3, onlyReady = false,
    }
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
    local gi = rawget(_G, "GetItemInfo")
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
        elseif (info.reqLevel or 1) <= level + 3 and ns.CanUse(ctx.class, info, level, ctx.armorMode) then
            local score = ns.Score(info.stats, ctx.class, ctx.stats)
            if score and not (ctx.hasStats and score == 0) then
                local equipped = D.INV_SLOTS[info.equipLoc] and ns.EquippedScore(info.equipLoc, ctx.class, ctx.stats) or nil
                if score > (equipped or 0) then
                    out[#out + 1] = { info = info, score = score, equipped = equipped, craft = c }
                end
            end
        end
    end
    table.sort(out, function(a, b)
        local ga = a.craft.known and 0 or (a.craft.nobody and 2 or 1)
        local gb = b.craft.known and 0 or (b.craft.nobody and 2 or 1)
        if ga ~= gb then return ga < gb end
        return a.score > b.score
    end)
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

-- Pedírselo: abre «Nuevo encargo» de Plan de Encargos ya rellenado (a esa persona si solo lo sabe
-- hacer una). Sin Plan de Encargos, o con Mayús, se abre un susurro a quien lo hace.
function E.AskGuildCraft(c, whisper)
    local g = c.guild and c.guild[1]
    if not g then return end
    local K = rawget(_G, "Kaballaddon")
    local enc = K and K.Module and K.Module("encargos")
    if not whisper and enc and enc.request then
        enc.request({ type = "fab", item = c.item, prof = c.line, target = #c.guild == 1 and g.name or nil })
        return
    end
    local tell = rawget(_G, "ChatFrame_SendTell")
    if tell then tell(g.name) end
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

-- done({ quests = {...}, dungeons = { {d=, items={...}}, ... }, noDungeons = bool, crafts = {...} })
function E.FindUpgrades(s, done)
    local over = Over(s)
    local level = UnitLevel("player") or 1
    local result = { quests = {}, dungeons = {} }
    local okc, crafts, craftPending, noOficios = pcall(E.CraftedUpgrades, s)
    if okc then
        result.crafts, result.craftPending, result.noOficios = crafts, craftPending, noOficios
    else
        result.crafts = {}
    end
    local pendingParts = 2
    local function finish()
        pendingParts = pendingParts - 1
        if pendingParts == 0 then done(result) end
    end
    if ns.FindQuestRewards then
        ns.FindQuestRewards(over, function(list)
            for i, r in ipairs(list) do
                if i > 25 then break end
                result.quests[#result.quests + 1] = r
            end
            finish()
        end)
    else
        finish()
    end
    if ns.DungeonLootFor and ns.BuildDungeonIndex and ns.HasQuestie() then
        ns.BuildDungeonIndex(function()
            for _, d in ipairs(E.DungeonsNear(level)) do
                local ok, loot = pcall(ns.DungeonLootFor, d, math.max(level, d.min), over)
                if ok and type(loot) == "table" then
                    local items = {}
                    for _, it in ipairs(loot) do
                        -- como en misiones: nada que pida más de tu nivel +3 para equiparlo
                        if it.upgrade and (it.info.reqLevel or 1) <= level + 3 then items[#items + 1] = it end
                        if #items >= 4 then break end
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
