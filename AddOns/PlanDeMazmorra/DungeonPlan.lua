local ADDON = ...
-- Plan de Mazmorra shares Plan de Misiones' namespace (its Questie access, items, scoring, filters, waypoints).
local ns = PlanDeMisiones
local L, D = ns.L, ns.Data

-- Dungeon Plan: dungeons by level on a chart, party check, and per dungeon its quests and loot.

local W, H = 1010, 690
local W_COLLAPSED = 480   -- width with the chart hidden
ns.DUNGEON_ICON = "Interface\\Icons\\INV_Misc_Bone_HumanSkull_01"   -- if the client lacks the map icon
-- The game's dungeon icon (the dungeon entrance mark of the world map)
ns.DUNGEON_ATLAS = (C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo("Dungeon")) and "Dungeon" or nil

function ns.SetDungeonTexture(tex)
    if ns.DUNGEON_ATLAS and tex.SetAtlas then
        tex:SetAtlas(ns.DUNGEON_ATLAS)
    else
        tex:SetTexture(ns.DUNGEON_ICON)
        tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    end
end

function ns.DungeonIconText(size)
    size = size or 14
    if ns.DUNGEON_ATLAS then return ("|A:%s:%d:%d|a"):format(ns.DUNGEON_ATLAS, size, size) end
    return ("|T%s:%d|t"):format(ns.DUNGEON_ICON, size)
end
local CHART_W = 590
local NAME_W = 178
local ROW_H = 14
local AXIS_L = NAME_W + 10          -- x of the lowest level inside the chart
local AXIS_R = CHART_W - 16         -- x of the highest level
local CHART_TOP = 96                -- y offset of the first chart row
local DETAIL_X = CHART_W + 20
local DROW_H = 20
local LMIN, LMAX = ns.DUNGEON_MIN_LEVEL, ns.DUNGEON_MAX_LEVEL

local F
local texts = {}
local function T(fn)
    texts[#texts + 1] = fn
    fn()
end

local function Kit() return ns.UIKit or {} end
-- Shared look of the plans (Kaballaddon's K.Kit): nil without Kaballaddon
local function Look()
    local K = rawget(_G, "Kaballaddon")
    return type(K) == "table" and K.Kit or nil
end

---------------------------------------------------------------------------
-- Data: NPCs, quests and drops of every dungeon (read once from Questie)
---------------------------------------------------------------------------
local DI = { ready = false, building = false, waiting = {} }
ns.dungeonIndex = DI

local function DungeonEntries()
    local zoneDB = ns.Module("ZoneDB")
    return zoneDB and zoneDB.private and zoneDB.private.dungeons
end

-- area id (main or alternative) -> main area id of a dungeon
local function AreaOwners()
    local owners = {}
    local entries = DungeonEntries()
    for _, d in ipairs(ns.Dungeons) do
        owners[d.area] = d.area
        local e = entries and entries[d.area]
        if e and type(e[2]) == "table" then
            for _, alt in ipairs(e[2]) do owners[alt] = d.area end
        end
    end
    return owners
end

-- Dungeon a quest belongs to (by its zoneOrSort), or nil. Wings pick the one whose levels fit the quest.
local questDungeon, ownersCache = {}, nil
function ns.QuestDungeon(qid, rec)
    local cached = questDungeon[qid]
    if cached ~= nil then return cached or nil end
    ownersCache = ownersCache or AreaOwners()
    local area = ownersCache[ns.QGet(qid, "zoneOrSort") or 0]
    local found = false
    if area then
        rec = rec or ns.Quest(qid)
        local ql = rec and ((rec.questLevel and rec.questLevel > 0 and rec.questLevel) or rec.requiredLevel) or 0
        local best, bestDist
        for _, d in ipairs(ns.Dungeons) do
            if d.area == area then
                local dist = 0
                if ql < d.min then dist = d.min - ql elseif ql > d.max then dist = ql - d.max end
                if not best or dist < bestDist then best, bestDist = d, dist end
            end
        end
        found = best or false
    end
    questDungeon[qid] = found
    return found or nil
end

function ns.BuildDungeonIndex(onReady)
    if DI.ready then
        if onReady then onReady() end
        return
    end
    if onReady then DI.waiting[#DI.waiting + 1] = onReady end
    if DI.building or not ns.HasQuestie() then return end
    DI.building = true
    local owners = AreaOwners()
    local npcs, quests, drops, npcArea, dropCount = {}, {}, {}, {}, {}

    ns.RunJob("dungeons", function()
        local db = rawget(_G, "LibQuestieDB")
        local npcIds = db.Npc.GetAllIds()
        for i = 1, #npcIds do
            local id = npcIds[i]
            local area = owners[ns.NGet(id, "zoneID") or 0]
            if not area then
                local spawns = ns.NGet(id, "spawns")
                if type(spawns) == "table" then
                    for a in pairs(spawns) do
                        if owners[a] then area = owners[a] break end
                    end
                end
            end
            if area then
                npcArea[id] = area
                local list = npcs[area] or {}
                npcs[area] = list
                list[#list + 1] = {
                    id = id, name = ns.NGet(id, "name"),
                    min = ns.NGet(id, "minLevel") or 0, max = ns.NGet(id, "maxLevel") or 0,
                    rank = ns.NGet(id, "rank") or 0,
                }
            end
            if i % 250 == 0 then coroutine.yield() end
        end

        local questIds = db.Quest.GetAllIds()
        for i = 1, #questIds do
            local qid = questIds[i]
            local area = owners[ns.QGet(qid, "zoneOrSort") or 0]
            if area then
                local list = quests[area] or {}
                quests[area] = list
                list[#list + 1] = qid
            end
            if i % 400 == 0 then coroutine.yield() end
        end

        local itemIds = db.Item.GetAllIds()
        for i = 1, #itemIds do
            local id = itemIds[i]
            local by = ns.IGet(id, "npcDrops")
            if type(by) == "table" then
                for _, npcId in ipairs(by) do
                    if npcArea[npcId] then
                        dropCount[id] = #by
                        local list = drops[npcId] or {}
                        drops[npcId] = list
                        list[#list + 1] = id
                    end
                end
            end
            if i % 300 == 0 then coroutine.yield() end
        end
    end, function()
        DI.npcs, DI.quests, DI.drops, DI.dropCount = npcs, quests, drops, dropCount
        DI.ready, DI.building = true, false
        local waiting = DI.waiting
        DI.waiting = {}
        for _, fn in ipairs(waiting) do pcall(fn) end
    end)
end

-- Bosses whose wing is known: Questie puts every Scarlet Monastery wing in the same zone, and by level
-- alone a boss like Houndmaster Loksey (34) fits all four wings.
local BOSS_WING = {
    [3983] = "SMGY", [4543] = "SMGY", [6488] = "SMGY", [6489] = "SMGY", [6490] = "SMGY",   -- Vishas, Thalnos, Ironspine, Fallen Champion, Azshir
    [3974] = "SMLIB", [6487] = "SMLIB",                                                    -- Houndmaster Loksey, Arcanist Doan
    [3975] = "SMARM",                                                                      -- Herod
    [3976] = "SMCAT", [3977] = "SMCAT", [4542] = "SMCAT",                                  -- Mograine, Whitemane, Fairbanks
}
ns.BOSS_WING = BOSS_WING

-- NPCs of a dungeon; wings that share an instance keep the mobs whose level fits the wing
-- (and the known bosses only in their own wing).
local function DungeonNpcs(d)
    local all = DI.npcs and DI.npcs[d.area] or {}
    if not d.wing then return all end
    local out = {}
    for _, n in ipairs(all) do
        local wing = BOSS_WING[n.id]
        if wing then
            if wing == d.key then out[#out + 1] = n end
        elseif n.max >= d.min - 4 and n.min <= d.max + 2 then
            out[#out + 1] = n
        end
    end
    return out
end

-- Level range of the hostile elites (falls back to every NPC, then to the recommended range).
function ns.DungeonMobLevels(d)
    local lo, hi
    local list = DungeonNpcs(d)
    for pass = 1, 2 do
        for _, n in ipairs(list) do
            -- (9999 and the like are special creatures of the game data, not real levels)
            if n.max > 0 and n.max <= 70 and (pass == 2 or n.rank >= 1) then
                lo = math.min(lo or n.min, n.min > 0 and n.min or n.max)
                hi = math.max(hi or n.max, n.max)
            end
        end
        if hi then break end
    end
    return lo or d.min, hi or d.max, hi ~= nil
end

local nameCache = {}
-- The game gives the name in its own language: if you chose the other one (/kb idioma), the
-- dungeon's own es/en name is used instead.
local function ClientIsSpanish()
    local loc = GetLocale and GetLocale() or "enUS"
    return loc == "esES" or loc == "esMX"
end
function ns.DungeonName(d)
    local base = nameCache[d.area]
    if not base then
        local wantEs = ns.GetLang() == "esES"
        if wantEs == ClientIsSpanish() and C_Map and C_Map.GetAreaInfo then
            local ok, n = pcall(C_Map.GetAreaInfo, d.area)
            if ok and type(n) == "string" and n ~= "" then base = n end
        end
        if not base then base = (wantEs and d.es) or d.en end
        nameCache[d.area] = base
    end
    if d.wing then return base .. ": " .. (L[d.wing] or d.wing) end
    return base
end

-- Entrance: zone area id, x, y (0-100)
function ns.DungeonEntrance(d)
    local entries = DungeonEntries()
    local e = entries and (entries[d.ent or d.area] or entries[d.area])
    local loc = e and e[4] and e[4][1]
    if type(loc) == "table" and loc[1] then return loc[1], loc[2], loc[3] end
    return nil
end

function ns.GoToDungeon(d, openMap)
    local zone, x, y = ns.DungeonEntrance(d)
    local map, mx, my
    if zone then map, mx, my = ns.AreaToMap(zone, x, y) end
    if not map then map, mx, my = ns.AreaToMap(d.area) end
    if not map then
        ns.Print(L.WAYPOINT_FAIL:format(ns.DungeonName(d)))
        return
    end
    ns.SetWaypoint(map, mx, my, ns.DungeonName(d))
    -- from the name (pin icon): the map opens on the entrance too (without TomTom it already does)
    if openMap and ns.ShowMap then ns.ShowMap(map) end
end

---------------------------------------------------------------------------
-- Party check
---------------------------------------------------------------------------
local function GroupMembers()
    local list = { { name = L.DP_ME, level = UnitLevel("player"), unit = "player" } }
    local n = (GetNumSubgroupMembers and GetNumSubgroupMembers()) or 0
    for i = 1, math.min(n, 4) do
        local unit = "party" .. i
        if UnitExists(unit) then
            local lvl = UnitLevel(unit)
            list[#list + 1] = { name = UnitName(unit) or unit, level = (lvl and lvl > 0) and lvl or nil, unit = unit }
        end
    end
    return list
end

-- Returns problems (list of strings), worst ("LOW"/"GRAY"/"PART"/nil)
function ns.PartyStatus(d, members)
    local mobLo, mobHi = ns.DungeonMobLevels(d)
    local problems, worst = {}, nil
    for _, m in ipairs(members) do
        if m.level then
            local gray = ns.GrayLevel(m.level)
            if m.level < d.min then
                problems[#problems + 1] = "|cffff4040" .. L.DP_LOW:format(m.name, m.level) .. "|r"
                worst = "LOW"
            elseif gray >= mobHi then
                problems[#problems + 1] = "|cff9d9d9d" .. L.DP_GRAY:format(m.name, m.level) .. "|r"
                if worst ~= "LOW" then worst = "GRAY" end
            elseif gray >= mobLo then
                problems[#problems + 1] = "|cffffa040" .. L.DP_PART_GRAY:format(m.name, m.level) .. "|r"
                worst = worst or "PART"
            end
        end
    end
    return problems, worst
end

---------------------------------------------------------------------------
-- Quests and loot of the selected dungeon
---------------------------------------------------------------------------
local npcFaction = {}
local function GiverFriendly(rec, factionLetter)
    local npcs = rec.startedBy and rec.startedBy[1]
    local id = type(npcs) == "table" and npcs[1]
    if not id then return true end
    local f = npcFaction[id]
    if f == nil then
        f = ns.NGet(id, "friendlyToFaction") or false
        npcFaction[id] = f
    end
    return not (type(f) == "string" and f ~= "" and not f:find(factionLetter, 1, true))
end

local function DungeonQuests(d)
    local out = {}
    local ids = DI.quests and DI.quests[d.area]
    if not ids then return out end
    local corrections = ns.Module("QuestieCorrections")
    local hidden = corrections and corrections.hiddenQuests
    local raceFlag, letter = ns.PlayerRaceFlag(), ns.FactionLetter()
    local classId = ns.ClassId(select(2, UnitClass("player")))
    local classFlag = classId and 2 ^ (classId - 1) or nil
    for _, qid in ipairs(ids) do
        local rec = ns.Quest(qid)
        if rec and rec.name and not (hidden and hidden[qid])
            and ns.HasFlag(rec.requiredRaces, raceFlag) and ns.HasFlag(rec.requiredClasses, classFlag)
            and GiverFriendly(rec, letter) then
            local req = (rec.requiredLevel and rec.requiredLevel > 0) and rec.requiredLevel or 1
            local ql = (rec.questLevel and rec.questLevel > 0) and rec.questLevel or req
            -- Wings share their instance's quests: keep the ones near the wing's levels.
            if not d.wing or (ql >= d.min - 6 and ql <= d.max + 2) then
                local ready = true
                if type(rec.preQuestSingle) == "table" and #rec.preQuestSingle > 0 then
                    ready = false
                    for _, pre in ipairs(rec.preQuestSingle) do
                        if ns.IsCompleted(pre) then ready = true break end
                    end
                end
                if ready and type(rec.preQuestGroup) == "table" then
                    for _, pre in ipairs(rec.preQuestGroup) do
                        if not ns.IsCompleted(pre) then ready = false break end
                    end
                end
                local onQuest = ns.IsOnQuest(qid)
                out[#out + 1] = {
                    qid = qid, rec = rec, reqLevel = req, questLevel = ql,
                    done = ns.IsCompleted(qid), onQuest = onQuest, ready = ready or onQuest,
                    classQuest = rec.requiredClasses and rec.requiredClasses > 0,
                }
            end
        end
    end
    table.sort(out, function(a, b)
        if a.done ~= b.done then return not a.done end
        if a.questLevel ~= b.questLevel then return a.questLevel < b.questLevel end
        return a.rec.name < b.rec.name
    end)
    return out
end

-- The dungeon's quests with their chains together: the steps of a chain one under the other (indented),
-- including the earlier steps outside the dungeon that are still to do. Single quests stay as they are.
-- { { quest = q, depth = n } } (the indent alone shows the chain)
local function QuestRows(quests)
    local rows = {}
    if not ns.QuestChain then
        for _, q in ipairs(quests) do rows[#rows + 1] = { quest = q, depth = 0 } end
        return rows
    end
    local inList, groups, order = {}, {}, {}
    for _, q in ipairs(quests) do inList[q.qid] = q end
    for _, q in ipairs(quests) do
        local steps = ns.QuestChain(q.qid)
        local root = steps[1] and steps[1].qid or q.qid
        local g = groups[root]
        if not g then
            g = { steps = {}, pos = {}, members = 0 }
            groups[root] = g
            order[#order + 1] = g
        end
        g.members = g.members + 1
        for i, st in ipairs(steps) do
            if not g.pos[st.qid] then
                g.pos[st.qid] = i
                g.steps[#g.steps + 1] = st
            elseif i > g.pos[st.qid] then
                g.pos[st.qid] = i
            end
        end
    end
    for _, g in ipairs(order) do
        table.sort(g.steps, function(a, b)
            if g.pos[a.qid] ~= g.pos[b.qid] then return g.pos[a.qid] < g.pos[b.qid] end
            return (a.rec.name or "") < (b.rec.name or "")
        end)
        if #g.steps <= 1 then
            local st = g.steps[1]
            rows[#rows + 1] = { quest = inList[st.qid] or st, depth = 0 }
        else
            local depth = 0
            for _, st in ipairs(g.steps) do
                local q = inList[st.qid]
                if not q then
                    -- an earlier step outside the dungeon: only if it's still to do
                    if not st.done then
                        local rec = st.rec
                        local req = (rec.requiredLevel and rec.requiredLevel > 0) and rec.requiredLevel or 1
                        q = { qid = st.qid, rec = rec, reqLevel = req,
                            questLevel = (rec.questLevel and rec.questLevel > 0) and rec.questLevel or req,
                            done = false, onQuest = st.onQuest, ready = true, outside = true, optional = st.optional }
                    end
                end
                if q then
                    rows[#rows + 1] = { quest = q, depth = depth }
                    depth = math.min(depth + 1, 4)
                end
            end
        end
    end
    return rows
end
ns.DungeonQuestRows = QuestRows

-- Boss: flagged as one, or an elite with at least two drops of its own (few NPCs drop them).
local function IsBoss(npc)
    if npc.rank == 3 then return true end
    if npc.boss == nil then
        local own = 0
        for _, itemId in ipairs(DI.drops and DI.drops[npc.id] or {}) do
            if (DI.dropCount and DI.dropCount[itemId] or 99) <= 3 then own = own + 1 end
        end
        npc.boss = (npc.rank or 0) >= 1 and own >= 2
    end
    return npc.boss
end

local SOURCE_ORDER = { BOSS = 1, QUEST = 2, MOB = 3 }

-- Equippable items that pass the main window's filters (class, armor, slot, stats), best first.
-- Each keeps where it comes from: a boss or a mob of the dungeon (with drop chance if known) or a quest reward.
local function DungeonLoot(d, level, quests, over)
    local ctx = ns.BuildContext(over)
    local out, seen = {}, {}

    local function consider(itemId, source)
        local entry = seen[itemId]
        if entry == nil then
            entry = false
            local info = ns.GetItem(itemId)
            local ok = info.equipLoc ~= ""
            if ok then
                if ns.SlotMatches then ok = ns.SlotMatches(info, ctx.slot) and true or false
                else ok = D.INV_SLOTS[info.equipLoc] ~= nil end
            end
            if ok and ctx.slot ~= "BAG" then ok = ns.CanUse(ctx.class, info, math.max(level, d.min), ctx.armorMode) end
            if ok and info.quality and info.quality < 2 then ok = false end
            if ok then
                local score = ns.Score(info.stats, ctx.class, ctx.stats, ctx.role)
                if not (ctx.hasStats and score == 0) then
                    local equipped, upgrade
                    if score and ctx.isPlayerClass and ns.EquippedScore and D.INV_SLOTS[info.equipLoc] then
                        equipped = ns.EquippedScore(info.equipLoc, ctx.class, ctx.stats, ctx.role)
                        upgrade = score > (equipped or 0)
                    end
                    if not (ctx.onlyUpgrades and ns.EquippedScore and score and not upgrade) then
                        entry = { info = info, score = score, equipped = equipped, upgrade = upgrade, sources = {} }
                        out[#out + 1] = entry
                    end
                end
            end
            seen[itemId] = entry
        end
        if entry then entry.sources[#entry.sources + 1] = source end
    end

    for _, npc in ipairs(DungeonNpcs(d)) do
        for _, itemId in ipairs(DI.drops and DI.drops[npc.id] or {}) do
            consider(itemId, { kind = IsBoss(npc) and "BOSS" or "MOB", npc = npc, chance = ns.DropChance(itemId, npc.id) })
        end
    end
    local rewards = ns.index and ns.index.rewardsByQuest
    if rewards then
        for _, q in ipairs(quests or {}) do
            for _, itemId in ipairs(rewards[q.qid] or {}) do
                consider(itemId, { kind = "QUEST", quest = q })
            end
        end
    end

    for _, e in ipairs(out) do
        table.sort(e.sources, function(a, b)
            if a.kind ~= b.kind then return SOURCE_ORDER[a.kind] < SOURCE_ORDER[b.kind] end
            return (a.chance or 0) > (b.chance or 0)
        end)
    end
    table.sort(out, function(a, b)
        if (a.score or -1) ~= (b.score or -1) then return (a.score or -1) > (b.score or -1) end
        return (a.info.quality or 0) > (b.info.quality or 0)
    end)
    return out
end

-- For Plan de Equipo: a dungeon's quests and loot (over = context overrides such as slot / onlyUpgrades).
-- Needs the dungeon index: ns.BuildDungeonIndex(onReady) first.
function ns.DungeonQuests(d) return DungeonQuests(d) end
function ns.DungeonLootFor(d, level, over)
    if not DI.ready then return {} end
    return DungeonLoot(d, level, DungeonQuests(d), over)
end

local function ChanceText(chance)
    if not chance then return "" end
    if chance == math.floor(chance) then return ("%d%%"):format(chance) end
    return ("%.1f%%"):format(chance)
end

-- "Boss: Name 12%", "Mob: Name", "Quest: Name"
function ns.LootSourceText(src, withUnknown)
    if src.kind == "QUEST" then
        return "|cffffd100" .. L.SRC_QUEST .. ":|r " .. (src.quest.rec.name or "?")
    end
    local kind = (src.kind == "BOSS") and ("|cffff8000" .. L.SRC_BOSS .. ":|r ") or ("|cffb0b0b0" .. L.SRC_MOB .. ":|r ")
    local chance = ""
    if src.chance then
        chance = " |cffffffff" .. ChanceText(src.chance) .. "|r"
    elseif withUnknown then
        chance = " |cff808080(" .. L.SRC_CHANCE_UNKNOWN .. ")|r"
    end
    return kind .. (src.npc.name or ("#" .. src.npc.id)) .. chance
end

---------------------------------------------------------------------------
-- Window
---------------------------------------------------------------------------
local function LevelToX(level)
    return AXIS_L + (level - LMIN) / (LMAX - LMIN) * (AXIS_R - AXIS_L)
end

local function XToLevel(x)
    local lvl = LMIN + (x - AXIS_L) / (AXIS_R - AXIS_L) * (LMAX - LMIN)
    return math.max(1, math.min(LMAX, math.floor(lvl + 0.5)))
end

local function SetLevel(level)
    level = math.max(1, math.min(LMAX, math.floor(level + 0.5)))
    if F.level == level then return end
    F.level = level
    if F.slider:GetValue() ~= level then F.slider:SetValue(level) end
    F:RenderChart()
    F:RenderDetail()
end

local function CreateChartRow(parent, index)
    local row = CreateFrame("Button", nil, parent)
    row:SetHeight(ROW_H)
    row:SetPoint("TOPLEFT", 0, -(index - 1) * ROW_H)
    row:SetPoint("RIGHT", parent, "RIGHT")
    row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    row.sel = row:CreateTexture(nil, "BACKGROUND")
    row.sel:SetAllPoints()
    row.sel:SetColorTexture(1, 0.82, 0, 0.14)
    local hl = row:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(1, 1, 1, 0.07)
    row.name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.name:SetPoint("LEFT", 4, 0)
    row.name:SetWidth(NAME_W - 4)
    row.name:SetJustifyH("LEFT")
    row.name:SetWordWrap(false)
    row.header = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    row.header:SetPoint("LEFT", 2, 0)
    row.bar = row:CreateTexture(nil, "ARTWORK")
    row.bar:SetHeight(ROW_H - 4)
    row.barText = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.barText:SetPoint("CENTER", row.bar, "CENTER")
    row.flag = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    row.flag:SetPoint("RIGHT", -2, 0)
    row:SetScript("OnClick", function(self, button)
        if not self.dungeon then return end
        if button == "RightButton" then ns.GoToDungeon(self.dungeon) return end
        ns.char.dpSelected = self.dungeon.key
        F:RenderChart()
        F:RenderDetail()
    end)
    row:SetScript("OnEnter", function(self)
        local d = self.dungeon
        if not d then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine(ns.DungeonName(d), 1, 0.82, 0)
        GameTooltip:AddLine(L.DP_RANGE:format(d.min, d.max), 1, 1, 1)
        local lo, hi, known = ns.DungeonMobLevels(d)
        if known then GameTooltip:AddLine(L.DP_MOBS:format(lo, hi), 0.8, 0.8, 0.8) end
        local zone = ns.DungeonEntrance(d)
        if zone then GameTooltip:AddLine(L.DP_ENTRANCE:format(ns.ZoneName(zone) or "?"), 0.8, 0.8, 0.8) end
        if d.soon then GameTooltip:AddLine(L.DP_ANNOUNCED, 1, 0.5, 0.2) end
        if ns.LoreOn() and ns.DungeonLore(d) == 2 then GameTooltip:AddLine(L.LORE_DUNGEON, 0.9, 0.8, 0.5) end
        if ns.char.dpParty then
            local problems = ns.PartyStatus(d, GroupMembers())
            GameTooltip:AddLine(" ")
            if #problems == 0 then
                GameTooltip:AddLine(L.DP_OK, 0.3, 1, 0.3)
            else
                for _, p in ipairs(problems) do GameTooltip:AddLine(p) end
            end
        end
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine(L.DP_HINT_ROW, 0.7, 0.7, 0.7, true)
        GameTooltip:Show()
    end)
    row:SetScript("OnLeave", GameTooltip_Hide)
    return row
end

local function CreateDetailRow(parent, index)
    local row = CreateFrame("Button", nil, parent)
    row:SetHeight(DROW_H)
    row:SetPoint("TOPLEFT", 0, -(index - 1) * DROW_H)
    row:SetPoint("RIGHT", parent, "RIGHT")
    row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    row.bg = row:CreateTexture(nil, "BACKGROUND")
    row.bg:SetAllPoints()
    local hl = row:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(1, 1, 1, 0.08)

    local ib = CreateFrame("Button", nil, row)
    ib:SetSize(18, 18)
    ib:SetPoint("LEFT", 3, 0)
    ib.border = ib:CreateTexture(nil, "BACKGROUND")
    ib.border:SetPoint("TOPLEFT", -1, 1)
    ib.border:SetPoint("BOTTOMRIGHT", 1, -1)
    ib.tex = ib:CreateTexture(nil, "ARTWORK")
    ib.tex:SetAllPoints()
    ib.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    ib:SetScript("OnEnter", function(self)
        if not self.data then return end
        if Kit().ShowItemTooltip then Kit().ShowItemTooltip(self) end
        if ns.LootAdvice and self.data.info then
            local advice, reason = ns.LootAdvice(self.data.info.id, self.data.info.link)
            if advice then
                GameTooltip:AddLine(" ")
                GameTooltip:AddLine("|cff33ccff" .. L.HELPER_TITLE .. ":|r " .. ns.AdviceText(advice) .. "  |cffffffff" .. (reason or "") .. "|r", 1, 1, 1, true)
                GameTooltip:Show()
            end
        end
        local sources = self.data.sources or {}
        if #sources > 0 then
            GameTooltip:AddLine(" ")
            for i, src in ipairs(sources) do
                if i > 8 then
                    GameTooltip:AddLine("... +" .. (#sources - 8), 0.6, 0.6, 0.6)
                    break
                end
                GameTooltip:AddLine(ns.LootSourceText(src, true), 1, 1, 1, true)
            end
            GameTooltip:Show()
        end
    end)
    ib:SetScript("OnLeave", GameTooltip_Hide)
    ib:SetScript("OnClick", function(self)
        local info = self.data and self.data.info
        if info and IsModifiedClick("CHATLINK") then
            local link = info.link or select(2, (C_Item and C_Item.GetItemInfo or GetItemInfo)(info.id))
            if link then ChatEdit_InsertLink(link) end
        elseif info and IsModifiedClick("DRESSUP") and DressUpItemLink and info.link then
            DressUpItemLink(info.link)
        end
    end)
    row.icon = ib

    row.text = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.text:SetPoint("LEFT", 26, 0)
    row.text:SetWidth(250)
    row.text:SetJustifyH("LEFT")
    row.text:SetWordWrap(false)
    row.right = row:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    row.right:SetPoint("RIGHT", -4, 0)
    row.right:SetWidth(120)
    row.right:SetJustifyH("RIGHT")
    row.right:SetWordWrap(false)
    row.header = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    row.header:SetPoint("LEFT", 4, 0)
    row.header:SetWidth(W - DETAIL_X - 50)
    row.header:SetJustifyH("LEFT")
    row.header:SetWordWrap(false)

    local hb = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
    hb:SetSize(110, 18)
    hb:SetPoint("RIGHT", -4, 0)
    hb:SetScript("OnClick", function() ns.ToggleHelperPanel(F) end)
    hb:Hide()
    row.helperButton = hb

    row:SetScript("OnClick", function(self, button)
        if self.result then
            ns.GoTo(self.result.qid, button == "RightButton" and "end" or "start")
        elseif self.helper then
            ns.ToggleHelperPanel(F)
        elseif self.loot and F.selected then
            ns.GoToDungeon(F.selected)
        end
    end)
    row:SetScript("OnEnter", function(self)
        if self.result and Kit().ShowQuestTooltip then
            Kit().ShowQuestTooltip(self)
        elseif self.loot then
            self.icon:GetScript("OnEnter")(self.icon)
        elseif self.helper then
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:AddLine(L.HELPER_TITLE, 1, 0.82, 0)
            GameTooltip:AddLine(L.HELPER_NOTE, 1, 1, 1, true)
            GameTooltip:Show()
        end
    end)
    row:SetScript("OnLeave", GameTooltip_Hide)
    return row
end

local function SavePosition(frame)
    local point, _, relPoint, x, y = frame:GetPoint()
    PlanDeMisionesDB.dungeonPos = { point, relPoint, x, y }
end

local function CreateWindow()
    F = CreateFrame("Frame", "PlanDeMisionesDungeonFrame", UIParent, "BasicFrameTemplateWithInset")
    ns.DungeonUI = F
    F:SetSize(W, H)
    ns.Skin(F)
    F:SetFrameStrata("HIGH")
    F:SetToplevel(true)
    F:SetClampedToScreen(true)
    F:SetMovable(true)
    F:EnableMouse(true)
    F:RegisterForDrag("LeftButton")
    F:SetScript("OnDragStart", F.StartMoving)
    F:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        SavePosition(self)
    end)
    local pos = PlanDeMisionesDB.dungeonPos
    if pos then F:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4]) else F:SetPoint("CENTER", 40, -20) end
    tinsert(UISpecialFrames, "PlanDeMisionesDungeonFrame")
    F:Hide()
    F.level = UnitLevel("player")

    local look = Look()
    local help, head
    if look then
        -- same look as the other plans: icon + gold title on the left, gold line below
        -- the dungeon circle of the world map (the skull if the client lacks it)
        head = look.Header(F, L.DUNGEON_PLAN, { setIcon = ns.SetDungeonTexture, size = 22, rule = -27, iconY = -3 })
        T(function() head.title:SetText(L.DUNGEON_PLAN) end)
        help = look.HelpButton(F, function() return L.TUTORIAL end, function() return L.TUTORIAL_TT end,
            function() if ns.ShowDungeonTutorial then ns.ShowDungeonTutorial() end end)
        help:SetPoint("TOPRIGHT", -32, -6)
        F.helpButton = help
    else
        local title = (type(F.TitleText) == "table") and F.TitleText
        if not title then
            title = F:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
            title:SetPoint("TOP", 0, -5)
        end
        T(function() title:SetText(ns.DungeonIconText(14) .. " |cffffd100" .. L.DUNGEON_PLAN .. "|r") end)

        help = CreateFrame("Button", nil, F, "UIPanelButtonTemplate")
        help:SetSize(70, 18)
        help:SetPoint("TOPRIGHT", -30, -3)
        F.helpButton, F.titleText = help, title
        F.titlePoint = { title:GetPoint(1) }
        T(function() help:SetText("? " .. L.TUTORIAL) end)
        help:SetScript("OnClick", function() if ns.ShowDungeonTutorial then ns.ShowDungeonTutorial() end end)
    end

    -- Lore Accurate (shared with Plan de Misiones): in the title bar, top left (with the shared look: after the title)
    local lore = CreateFrame("CheckButton", nil, F, "UICheckButtonTemplate")
    F.lore = lore
    lore:SetSize(20, 20)
    if head then lore:SetPoint("LEFT", head.title, "RIGHT", 10, 0) else lore:SetPoint("TOPLEFT", 8, -2) end
    if type(lore.Text) == "table" then lore.Text:SetText("") end
    if type(lore.text) == "table" then lore.text:SetText("") end
    local loreText = lore:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    if look then look.Font(loreText, 11) end
    loreText:SetPoint("LEFT", lore, "RIGHT", 1, 1)
    F.loreText = loreText
    T(function() loreText:SetText("|cffe6cc80" .. L.LORE .. "|r") end)
    lore:SetChecked(ns.LoreOn())
    lore:SetScript("OnClick", function(self) ns.SetLore(self:GetChecked() and true or false) end)
    lore:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:AddLine(L.LORE, 1, 0.82, 0)
        GameTooltip:AddLine(L.LORE_TT, 1, 1, 1, true)
        GameTooltip:Show()
    end)
    lore:SetScript("OnLeave", GameTooltip_Hide)

    -- Level slider
    F.levelText = F:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    F.levelText:SetPoint("TOPLEFT", 16, -34)
    local slider = CreateFrame("Slider", nil, F)
    F.slider = slider
    slider:SetOrientation("HORIZONTAL")
    slider:SetSize(AXIS_R - AXIS_L + 16, 16)
    slider:SetPoint("TOPLEFT", 12 + AXIS_L - 8, -36)
    slider:SetMinMaxValues(1, LMAX)
    slider:SetValueStep(1)
    if slider.SetObeyStepOnDrag then slider:SetObeyStepOnDrag(true) end
    local track = slider:CreateTexture(nil, "BACKGROUND")
    track:SetPoint("LEFT", 8, 0)
    track:SetPoint("RIGHT", -8, 0)
    track:SetHeight(6)
    track:SetColorTexture(0.25, 0.25, 0.25, 0.9)
    slider:SetThumbTexture("Interface\\Buttons\\UI-SliderBar-Button-Horizontal")
    slider:SetValue(F.level)
    slider:SetScript("OnValueChanged", function(_, value) SetLevel(value) end)

    local toggle = CreateFrame("Button", nil, F, "UIPanelButtonTemplate")
    F.toggle = toggle
    toggle:SetSize(120, 20)
    toggle:SetPoint("TOPLEFT", 16, -58)
    toggle:Hide() -- (the chart is always shown now: no «Hide chart»)
    toggle:SetScript("OnClick", function()
        ns.char.dpChart = not F:ChartShown()
        F:ApplyLayout()
    end)

    local mine = CreateFrame("Button", nil, F, "UIPanelButtonTemplate")
    F.mine = mine
    mine:SetSize(90, 20)
    mine:SetPoint("TOPLEFT", 16, -58)
    T(function() mine:SetText(L.DP_MY_LEVEL) end)
    mine:SetScript("OnClick", function() SetLevel(UnitLevel("player")) end)

    local party = CreateFrame("CheckButton", nil, F, "UICheckButtonTemplate")
    party:SetSize(22, 22)
    F.party = party
    party:SetPoint("LEFT", mine, "RIGHT", 12, 0)
    if type(party.Text) == "table" then party.Text:SetText("") end
    if type(party.text) == "table" then party.text:SetText("") end
    local partyText = party:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    if look then look.Font(partyText, 11) end
    partyText:SetPoint("LEFT", party, "RIGHT", 2, 1)
    T(function() partyText:SetText(L.DP_CHECK_PARTY) end)
    party:SetChecked(ns.char.dpParty and true or false)
    party:SetScript("OnClick", function(self)
        ns.char.dpParty = self:GetChecked() and true or false
        F:RenderChart()
    end)
    F.partyNote = F:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    F.partyNote:SetPoint("LEFT", partyText, "RIGHT", 8, 0)

    -- With the chart hidden, dungeons are picked from a menu.
    local pick = CreateFrame("Button", nil, F, "UIPanelButtonTemplate")
    F.pick = pick
    pick:SetSize(W_COLLAPSED - 32, 22)
    pick:SetPoint("TOPLEFT", 16, -30)
    pick:SetScript("OnClick", function(self)
        local items = {}
        local loreOn = ns.LoreOn()
        for _, d in ipairs(ns.Dungeons) do
            if not (loreOn and ns.DungeonLore(d) == 0) then items[#items + 1] = {
                text = ("%s  |cff9d9d9d%d-%d|r"):format(ns.DungeonName(d), d.min, d.max),
                value = d.key, selected = (ns.char.dpSelected == d.key),
            } end
        end
        if Kit().OpenMenu then
            Kit().OpenMenu(self, items, function(key)
                ns.char.dpSelected = key
                F:RenderChart()
                F:RenderDetail()
            end)
        end
    end)

    -- Chart
    local chart = CreateFrame("Frame", nil, F)
    F.chart = chart
    chart:SetPoint("TOPLEFT", 12, -CHART_TOP)
    chart:SetSize(CHART_W, H - CHART_TOP - 40)
    if look then
        look.InsetOn(chart)
    else
        local cbg = chart:CreateTexture(nil, "BACKGROUND")
        cbg:SetAllPoints()
        cbg:SetColorTexture(0, 0, 0, 0.3)
    end

    -- Level grid and axis labels
    for lvl = LMIN, LMAX, 5 do
        local line = chart:CreateTexture(nil, "BORDER")
        line:SetColorTexture(1, 1, 1, 0.06)
        line:SetWidth(1)
        line:SetPoint("TOPLEFT", LevelToX(lvl), 0)
        line:SetPoint("BOTTOMLEFT", LevelToX(lvl), 16)
        local lab = chart:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        lab:SetPoint("BOTTOM", chart, "BOTTOMLEFT", LevelToX(lvl), 3)
        lab:SetText(lvl)
    end
    F.marker = chart:CreateTexture(nil, "OVERLAY")
    F.marker:SetColorTexture(1, 0.82, 0, 0.85)
    F.marker:SetWidth(2)
    F.marker:SetPoint("BOTTOM", chart, "BOTTOMLEFT", 0, 16)
    F.marker:SetPoint("TOP", chart, "TOPLEFT", 0, 0)
    F.partyMarks = {}


    local rowsHolder = CreateFrame("Frame", nil, chart)
    rowsHolder:SetPoint("TOPLEFT", 0, -4)
    rowsHolder:SetPoint("BOTTOMRIGHT", 0, 18)
    F.chartRows = {}
    F.rowsHolder = rowsHolder

    F.source = F:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    F.source:SetPoint("BOTTOMLEFT", 14, 12)
    F.source:SetWidth(CHART_W)
    F.source:SetJustifyH("LEFT")
    T(function() F.source:SetText(L.DP_WHEEL .. "  " .. L.DP_SOURCE) end)

    -- Detail
    local detail = CreateFrame("Frame", nil, F)
    F.detail = detail
    detail:SetPoint("TOPLEFT", DETAIL_X, -34)
    detail:SetPoint("BOTTOMRIGHT", -12, 34)
    if look then
        look.InsetOn(detail)
    else
        local dbg = detail:CreateTexture(nil, "BACKGROUND")
        dbg:SetAllPoints()
        dbg:SetColorTexture(0, 0, 0, 0.3)
    end

    -- name with a map pin: click (icon or name) = the entrance on the map
    local titleBtn = CreateFrame("Button", nil, detail)
    F.dTitleBtn = titleBtn
    titleBtn:SetPoint("TOPLEFT", 6, -7)
    titleBtn:SetHeight(20)
    local pin = titleBtn:CreateTexture(nil, "ARTWORK")
    pin:SetSize(18, 18)
    pin:SetPoint("LEFT", 0, 0)
    if C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo("Waypoint-MapPin-ChatIcon") and pin.SetAtlas then
        pin:SetAtlas("Waypoint-MapPin-ChatIcon")
    else
        pin:SetTexture("Interface\\Icons\\INV_Misc_Map_01")
        pin:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    end
    F.dTitle = titleBtn:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    F.dTitle:SetPoint("LEFT", pin, "RIGHT", 4, 0)
    F.dTitle:SetJustifyH("LEFT")
    F.dTitle:SetWordWrap(false)
    -- the recommended levels, smaller, right after the name
    F.dRange = titleBtn:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    F.dRange:SetPoint("LEFT", F.dTitle, "RIGHT", 6, -1)
    titleBtn:SetScript("OnClick", function() if F.selected then ns.GoToDungeon(F.selected, true) end end)
    titleBtn:SetScript("OnEnter", function(self)
        F.dTitle:SetTextColor(1, 1, 1)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:AddLine(L.DP_MAP_TT, 1, 1, 1, true)
        GameTooltip:Show()
    end)
    titleBtn:SetScript("OnLeave", function()
        F.dTitle:SetTextColor(1, 0.82, 0)
        GameTooltip_Hide()
    end)
    -- where it is, just under the name
    F.dWhere = detail:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    F.dWhere:SetPoint("TOPLEFT", titleBtn, "BOTTOMLEFT", 2, -2)
    F.dWhere:SetPoint("RIGHT", -8, 0)
    F.dWhere:SetJustifyH("LEFT")
    F.dInfo = detail:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    F.dInfo:SetPoint("TOPLEFT", F.dWhere, "BOTTOMLEFT", 0, -5)
    F.dInfo:SetPoint("RIGHT", -8, 0)
    F.dInfo:SetJustifyH("LEFT")
    F.dInfo:SetSpacing(3)

    local go = CreateFrame("Button", nil, detail, "UIPanelButtonTemplate")
    F.goButton = go
    go:SetSize(150, 20)
    go:SetPoint("TOPRIGHT", -8, -6)
    T(function() go:SetText(L.DP_GO_ENTRANCE) end)
    go:SetScript("OnClick", function() if F.selected then ns.GoToDungeon(F.selected) end end)

    -- Ask the guild for a group: a group request in Plan de Encargos, filled in.
    -- Small, in the title bar next to the tutorial (the full name is in the tooltip).
    local ask
    if look then
        ask = look.TabButton(F, 20)
        ask:SetPoint("RIGHT", F.helpButton, "LEFT", -4, 0)
        T(function() ask:SetLabel(ns.GetLang() == "esES" and "Pedir grupo" or "Ask group") end)
    else
        ask = CreateFrame("Button", nil, F, "UIPanelButtonTemplate")
        ask:SetSize(84, 18)
        ask:SetPoint("RIGHT", F.helpButton, "LEFT", -3, 0)
        T(function() ask:SetText(ns.GetLang() == "esES" and "Pedir grupo" or "Ask group") end)
    end
    F.askButton = ask

    -- «Consejero de botín» (Interesting Drop Helper): a button next to «Pedir grupo» with its state; click = its settings
    local hb
    if look then
        hb = look.TabButton(F, 20)
        hb:SetIcon("Interface\\Icons\\INV_Misc_Bag_10")
    else
        hb = CreateFrame("Button", nil, F, "UIPanelButtonTemplate")
        hb:SetSize(150, 18)
    end
    hb:SetPoint("RIGHT", ask, "LEFT", -4, 0)
    hb:SetScript("OnClick", function() ns.ToggleHelperPanel(F) end)
    hb:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:AddLine(L.HELPER_TITLE, 1, 0.82, 0)
        GameTooltip:AddLine(L.HELPER_NOTE, 1, 1, 1, true)
        GameTooltip:AddLine(L.HELPER_CONFIG, 0.6, 0.8, 1)
        GameTooltip:Show()
    end)
    hb:SetScript("OnLeave", GameTooltip_Hide)
    F.helperBtn = hb
    function ns.UpdateHelperButton()
        local hs = ns.HelperSettings and ns.HelperSettings() or {}
        local state = (hs.enabled == false) and ("|cff9d9d9d" .. L.HELPER_OFF .. "|r") or ("|cff40ff40" .. L.HELPER_ON .. "|r")
        -- narrow window (chart hidden): only the icon and the state, so it fits next to «Pedir grupo»
        local text = F:ChartShown() and (L.HELPER_TITLE .. ": " .. state) or state
        if hb.SetLabel then hb:SetLabel(text) else hb:SetText(text) end
    end
    ask:SetScript("OnClick", function() if F.selected then ns.AskDungeonGroup(F.selected) end end)
    ask:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:AddLine(L.DP_ASK_GROUP, 1, 0.82, 0)
        GameTooltip:AddLine(L.DP_ASK_GROUP_TT, 1, 1, 1, true)
        GameTooltip:Show()
    end)
    ask:SetScript("OnLeave", GameTooltip_Hide)


    local scroll = CreateFrame("ScrollFrame", "PlanDeMisionesDungeonScroll", detail, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 4, -96)
    scroll:SetPoint("BOTTOMRIGHT", -26, 4)
    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(W - DETAIL_X - 12 - 34, 1)
    scroll:SetScrollChild(content)
    F.scroll, F.content, F.detailRows = scroll, content, {}

    F.empty = detail:CreateFontString(nil, "OVERLAY", "GameFontDisable")
    F.empty:SetPoint("CENTER")
    F.empty:SetWidth(W - DETAIL_X - 60)

    F.status = F:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    F.status:SetPoint("BOTTOMLEFT", DETAIL_X + 2, 14)
    F.status:SetWidth(W - DETAIL_X - 20)
    F.status:SetJustifyH("LEFT")

    -- The chart is always shown («Hide chart» was removed; an old saved dpChart = false is ignored).
    function F:ChartShown() return true end

    -- Chart and slider shown (full width) or hidden (detail only, narrow window).
    function F:ApplyLayout()
        local shown = self:ChartShown()
        self.chart:SetShown(shown)
        self.slider:SetShown(shown)
        self.levelText:SetShown(shown)
        self.mine:SetShown(shown)
        self.source:SetShown(shown)
        self.pick:SetShown(not shown)
        self.toggle:Hide()
        self.party:ClearAllPoints()
        if shown then
            self.party:SetPoint("LEFT", self.mine, "RIGHT", 12, 0)
        else
            self.party:SetPoint("LEFT", self.toggle, "RIGHT", 8, 0)
        end
        self.detail:ClearAllPoints()
        self.status:ClearAllPoints()
        if shown then
            self:SetWidth(W)
            self.detail:SetPoint("TOPLEFT", DETAIL_X, -34)
            self.status:SetPoint("BOTTOMLEFT", DETAIL_X + 2, 14)
        else
            self:SetWidth(W_COLLAPSED)
            self.detail:SetPoint("TOPLEFT", 12, -86)
            self.status:SetPoint("BOTTOMLEFT", 14, 14)
        end
        self.detail:SetPoint("BOTTOMRIGHT", -12, 34)
        -- Narrow window: the title moves next to «Lore Accurate» so it does not touch «Pedir grupo»
        if self.titleText and self.loreText then
            self.titleText:ClearAllPoints()
            if shown and self.titlePoint[1] then
                self.titleText:SetPoint(unpack(self.titlePoint))
            elseif shown then
                self.titleText:SetPoint("TOP", 0, -5)
            else
                self.titleText:SetPoint("LEFT", self.loreText, "RIGHT", 12, 0)
            end
        end
        self.status:SetWidth((shown and (W - DETAIL_X) or W_COLLAPSED) - 24)
        if ns.UpdateHelperButton then ns.UpdateHelperButton() end
        self:RenderChart()
        self:RenderDetail()
    end

    function F:Selected()
        local key = ns.char.dpSelected
        for _, d in ipairs(ns.Dungeons) do
            if d.key == key then return d end
        end
        return nil
    end

    function F:RenderChart()
        self.levelText:SetText(L.DP_LEVEL:format(self.level))
        self.marker:ClearAllPoints()
        self.marker:SetPoint("TOP", self.chart, "TOPLEFT", LevelToX(self.level), 0)
        self.marker:SetPoint("BOTTOM", self.chart, "BOTTOMLEFT", LevelToX(self.level), 16)

        local members = ns.char.dpParty and GroupMembers() or nil
        if members then
            self.partyNote:SetText(#members == 1 and L.DP_NO_PARTY or "")
        else
            self.partyNote:SetText("")
        end
        -- party member levels as thin marks on the axis
        for i, mark in ipairs(self.partyMarks) do mark:Hide() end
        if members then
            for i, m in ipairs(members) do
                if m.level and m.level >= LMIN then
                    local mark = self.partyMarks[i]
                    if not mark then
                        mark = self.chart:CreateTexture(nil, "OVERLAY")
                        mark:SetColorTexture(0.3, 0.8, 1, 0.55)
                        mark:SetWidth(1)
                        self.partyMarks[i] = mark
                    end
                    mark:ClearAllPoints()
                    mark:SetPoint("TOP", self.chart, "TOPLEFT", LevelToX(m.level), 0)
                    mark:SetPoint("BOTTOM", self.chart, "BOTTOMLEFT", LevelToX(m.level), 16)
                    mark:Show()
                end
            end
        end

        local selected = self:Selected()
        local loreOn = ns.LoreOn()
        local index = 0
        for _, group in ipairs(ns.DUNGEON_GROUPS) do
            index = index + 1
            local row = self.chartRows[index] or CreateChartRow(self.rowsHolder, index)
            self.chartRows[index] = row
            row.dungeon = nil
            row.header:SetText(group == "NEW" and L.DP_NEW or L.DP_CLASSIC)
            row.header:Show()
            row.name:SetText("")
            row.bar:Hide()
            row.barText:SetText("")
            row.flag:SetText("")
            row.sel:Hide()
            row:Show()
            for _, d in ipairs(ns.Dungeons) do
                -- Lore Accurate: the other faction's dungeons (Ragefire, the Stockade) are not shown
                if d.group == group and not (loreOn and ns.DungeonLore(d) == 0) then
                    index = index + 1
                    row = self.chartRows[index] or CreateChartRow(self.rowsHolder, index)
                    self.chartRows[index] = row
                    row.dungeon = d
                    row.header:Hide()
                    local inRange = self.level >= d.min and self.level <= d.max
                    local nameColor = inRange and "|cffffffff" or "|cff808080"
                    local star = (loreOn and ns.DungeonLore(d) == 2) and "|cffe6cc80*|r " or ""
                    row.name:SetText(star .. nameColor .. ns.DungeonName(d) .. "|r")
                    local x1, x2 = LevelToX(d.min), LevelToX(d.max)
                    row.bar:ClearAllPoints()
                    row.bar:SetPoint("LEFT", row, "LEFT", x1, 0)
                    row.bar:SetWidth(math.max(4, x2 - x1))
                    local r, g, b = 0.2, 0.55, 1
                    if d.group == "NEW" then r, g, b = 0.95, 0.65, 0.1 end
                    if d.soon then r, g, b = 0.55, 0.55, 0.55 end
                    row.bar:SetColorTexture(r, g, b, inRange and 0.9 or 0.25)
                    row.bar:Show()
                    row.barText:SetText((inRange and "|cffffffff" or "|cff9d9d9d") .. d.min .. "-" .. d.max .. "|r")
                    row.sel:SetShown(selected == d)
                    local flag = ""
                    if members then
                        local problems, worst = ns.PartyStatus(d, members)
                        if worst == "LOW" then flag = "|cffff4040!|r"
                        elseif worst == "GRAY" then flag = "|cff9d9d9dx|r"
                        elseif worst == "PART" then flag = "|cffffa040~|r"
                        else flag = "|cff40ff40+|r" end
                    end
                    row.flag:SetText(flag)
                    row:Show()
                end
            end
        end
        for i = index + 1, #self.chartRows do self.chartRows[i]:Hide() end
    end

    function F:RenderDetail()
        if ns.UpdateHelperButton then ns.UpdateHelperButton() end
        local d = self:Selected()
        self.selected = d
        self.pick:SetText(d and (ns.DungeonName(d) .. "  |cff9d9d9d" .. d.min .. "-" .. d.max .. "|r") or L.DP_CHOOSE)
        local entries = {}
        if not d then
            self.dTitle:SetText("")
            self.dRange:SetText("")
            self.dTitleBtn:Hide()
            self.dWhere:SetText("")
            self.dInfo:SetText("")
            self.goButton:Hide()
            self.askButton:Hide()
            self.empty:SetText(L.DP_PICK)
        else
            self.goButton:Hide() -- (the pin before the name does it now)
            self.askButton:SetShown(not d.soon)
            self.empty:SetText("")
            -- name and its recommended levels [29-38], coloured for your level (the slider's):
            -- red too low, orange a bit low, green just right, grey you outlevel it
            local lv = self.level or UnitLevel("player") or 1
            local hex = (lv < d.min - 3) and "ff4040" or (lv < d.min) and "ff9933" or (lv <= d.max) and "40ff40" or "9d9d9d"
            self.dTitle:SetText(ns.DungeonName(d))
            self.dRange:SetText(("|cff%s[%d-%d]|r"):format(hex, d.min, d.max))
            self.dTitleBtn:SetWidth(22 + math.min(math.ceil(self.dTitle:GetStringWidth() or 100), 360)
                + 6 + math.ceil(self.dRange:GetStringWidth() or 40))
            self.dTitleBtn:Show()
            -- under the name: where the entrance is
            local zone = ns.DungeonEntrance(d)
            self.dWhere:SetText(zone and ("|cff9d9d9d" .. L.DP_L_ENTRANCE .. ":|r " .. (ns.ZoneName(zone) or "?")) or "")
            -- then the levels, label in gold and value in white, on one line
            local parts = {}
            if DI.ready then
                local lo, hi, known = ns.DungeonMobLevels(d)
                if known then parts[#parts + 1] = ("|cffffd100%s|r %d-%d"):format(L.DP_L_MOBS, lo, hi) end
            end
            local lines = {}
            if #parts > 0 then lines[1] = table.concat(parts, "   |cff606060·|r   ") end
            if ns.char.dpParty then
                local problems = ns.PartyStatus(d, GroupMembers())
                lines[#lines + 1] = (#problems == 0) and ("|cff40ff40" .. L.DP_OK .. "|r") or table.concat(problems, "  |cff606060·|r  ")
            end
            if d.soon then lines[#lines + 1] = "|cffff8040" .. L.DP_ANNOUNCED .. "|r" end
            self.dInfo:SetText(table.concat(lines, "\n"))

            if not DI.ready then
                self.empty:SetText(L.DP_LOADING)
                ns.BuildDungeonIndex(function()
                    if F:IsShown() then F:RenderChart(); F:RenderDetail() end
                end)
            else
                local quests = DungeonQuests(d)
                entries[#entries + 1] = { header = L.DP_QUESTS:format(#quests) }
                if d.wing then entries[#entries + 1] = { note = L.DP_SHARED } end
                if #quests == 0 then entries[#entries + 1] = { note = L.DP_NO_QUESTS } end
                for _, r in ipairs(QuestRows(quests)) do entries[#entries + 1] = r end

                local loot = DungeonLoot(d, self.level, quests)
                entries[#entries + 1] = { header = L.DP_LOOT:format(#loot) }
                entries[#entries + 1] = { note = L.DP_LOOT_FILTERS }
                if #loot == 0 then entries[#entries + 1] = { note = L.DP_NO_LOOT } end
                for i, it in ipairs(loot) do
                    if i > 60 then break end
                    entries[#entries + 1] = { loot = it }
                end
            end
        end

        local kit = Kit()
        for i, e in ipairs(entries) do
            local row = self.detailRows[i] or CreateDetailRow(self.content, i)
            self.detailRows[i] = row
            row.result, row.loot, row.helper = nil, nil, nil
            row.helperButton:Hide()
            row.icon:Hide()
            row.icon.data = nil
            row.bg:SetColorTexture(1, 1, 1, (i % 2 == 0) and 0.03 or 0)
            row.header:SetText("")
            row.header:SetWidth(W - DETAIL_X - 50)
            row.text:SetText("")
            row.right:SetText("")
            row.text:ClearAllPoints()
            row.text:SetPoint("LEFT", 26, 0)
            if e.header then
                row.header:SetText(e.header)
                row.bg:SetColorTexture(0.2, 0.6, 1, 0.12)
            elseif e.helper then
                row.helper = true
                local hs = ns.HelperSettings and ns.HelperSettings() or {}
                local state = (hs.enabled == false) and ("|cff9d9d9d" .. L.HELPER_OFF .. "|r") or ("|cff40ff40" .. L.HELPER_ON .. "|r")
                row.header:SetWidth(W - DETAIL_X - 50 - 125)
                row.header:SetText("|cff33ccff" .. L.HELPER_TITLE .. "|r   " .. state)
                row.bg:SetColorTexture(0.2, 0.8, 1, 0.08)
                row.helperButton:SetText(L.HELPER_CONFIG)
                row.helperButton:Show()
            elseif e.note then
                row.header:SetText("|cff9d9d9d" .. e.note .. "|r")
            elseif e.chain then
                local c = e.chain
                row.header:SetText("|cffffb040" .. (c.left > 0 and (L.DP_CHAIN_HEAD or "Chain of %d quests · %d left"):format(c.n, c.left) or (L.DP_CHAIN_DONE or "Chain of %d quests · all done"):format(c.n)) .. "|r")
                row.bg:SetColorTexture(1, 0.6, 0.1, 0.07)
            elseif e.quest then
                local q = e.quest
                row.result = q
                local hex = kit.DifficultyHex and kit.DifficultyHex(q.questLevel) or "ffd100"
                local tags = ""
                if q.done then tags = " |cff40ff40(" .. L.DP_DONE .. ")|r"
                elseif q.onQuest then tags = " |cff33ff33(" .. L.TAG_LOG .. ")|r"
                elseif not q.ready then tags = " |cffff8800(" .. L.TAG_CHAIN .. ")|r" end
                if q.outside then tags = tags .. " |cff808080(" .. (L.TAG_OUTSIDE or "before the dungeon") .. ")|r" end
                if q.optional and not q.done then tags = tags .. " |cff808080(" .. (L.TAG_OPTIONAL or "optional") .. ")|r" end
                if q.classQuest then tags = tags .. " |cffa335ee(" .. L.TAG_CLASS .. ")|r" end
                local indent = (e.depth or 0) * 12
                row.text:ClearAllPoints()
                row.text:SetPoint("LEFT", 26 + indent, 0)
                row.text:SetWidth(250 - indent)
                row.right:SetWidth(110)
                local name = q.done and ("|cff808080" .. q.rec.name .. "|r") or q.rec.name
                local branch = (e.depth or 0) > 0 and "|cff808080- |r" or ""
                row.text:SetText(("%s|cff%s[%d]|r %s%s"):format(branch, hex, q.questLevel, name, tags))
                local pt = ns.QuestPoint(q.qid, "start")
                local where = pt and (ns.ZoneName(pt.areaId) or "") or ""
                local reqColor = (q.reqLevel > self.level) and "|cffff4040" or "|cffb0b0b0"
                row.right:SetText(reqColor .. L.DP_REQ:format(q.reqLevel) .. "|r " .. where)
            elseif e.loot then
                local it = e.loot
                row.loot = it
                row.icon.data = it
                row.icon.tex:SetTexture(it.info.icon)
                if kit.QualityColor then row.icon.border:SetColorTexture(kit.QualityColor(it.info.quality)) end
                row.icon:Show()
                local name = ns.ItemLinkOrName(it.info)
                if it.upgrade then name = name .. " |cff00ff00" .. L.UPGRADE .. "|r" end
                row.text:SetText(name)
                row.text:SetWidth(150)
                row.right:SetWidth(200)
                local by = it.sources[1] and ns.LootSourceText(it.sources[1]) or ""
                if #it.sources > 1 then by = by .. " |cff808080+" .. (#it.sources - 1) .. "|r" end
                row.right:SetText(by)
            end
            row:Show()
        end
        for i = #entries + 1, #self.detailRows do self.detailRows[i]:Hide() end
        self.content:SetHeight(math.max(1, #entries * DROW_H))
        self.status:SetText(d and L.DP_HINT_QUEST or "")
    end

    function F:ApplyLanguage()
        for _, fn in ipairs(texts) do fn() end
        wipe(nameCache)
        if self:IsShown() then self:ApplyLayout() end
    end

    F:SetScript("OnShow", function(self)
        self:ApplyLayout()
        if not DI.ready then
            ns.BuildDungeonIndex(function()
                if F:IsShown() then F:RenderChart(); F:RenderDetail() end
            end)
        end
    end)

    -- Keep it current while open.
    local ev = CreateFrame("Frame", nil, F)
    local pending
    local function later()
        if pending then return end
        pending = true
        C_Timer.After(0.4, function()
            pending = false
            if F:IsShown() then F:RenderChart(); F:RenderDetail() end
        end)
    end
    for _, e in ipairs({ "GROUP_ROSTER_UPDATE", "UNIT_LEVEL", "PLAYER_LEVEL_UP", "GET_ITEM_INFO_RECEIVED",
                         "QUEST_ACCEPTED", "QUEST_TURNED_IN", "PLAYER_EQUIPMENT_CHANGED" }) do
        pcall(ev.RegisterEvent, ev, e)
    end
    ev:SetScript("OnEvent", function(_, event, arg1)
        if event == "PLAYER_LEVEL_UP" and type(arg1) == "number" and F.level == arg1 - 1 then
            F.level = arg1
            F.slider:SetValue(arg1)
        end
        if F:IsShown() then later() end
    end)
    return F
end

-- Open the Dungeon Plan with a dungeon selected (used by the Quest Plan list).
function ns.OpenDungeonPlan(d)
    if not F then CreateWindow() end
    if d then ns.char.dpSelected = d.key end
    if F:IsShown() then
        F:RenderChart()
        F:RenderDetail()
    else
        F:Show()
    end
    F:Raise()
end

function ns.ToggleDungeonPlan()
    if not F then CreateWindow() end
    F:SetShown(not F:IsShown())
end

-- Ask the guild for a group for a dungeon (Plan de Encargos): type dungeon, its name, the minimum level
-- and the usual 1 tank, 1 healer, 3 damage minus your own role.
function ns.AskDungeonGroup(d)
    local K = rawget(_G, "Kaballaddon")
    local enc = K and K.Module and K.Module("encargos")
    if not (enc and enc.request) then
        ns.Print(L.DP_ASK_GROUP_NEED)
        return
    end
    local slots = { t = 1, s = 1, d = 3 }
    local mine = ns.PlayerGroupRole and ns.PlayerGroupRole()
    if mine and slots[mine] and slots[mine] > 0 then slots[mine] = slots[mine] - 1 end
    if F and F:IsShown() then F:Hide() end
    enc.request({ type = "maz", label = ns.DungeonName(d), lv = d.min, slots = slots })
end

-- Role or Lore Accurate changed: redraw if open (loot scores and which dungeons show)
local function Changed()
    if not F then return end
    if F.lore then F.lore:SetChecked(ns.LoreOn()) end
    if F:IsShown() then F:RenderChart(); F:RenderDetail() end
end
if ns.Listen then
    ns.Listen("role", Changed)
    ns.Listen("lore", Changed)
end
