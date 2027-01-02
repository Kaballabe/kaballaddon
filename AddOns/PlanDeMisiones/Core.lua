local ADDON, ns = ...
_G.PlanDeMisiones = ns
ns.VERSION = "1.15.0"

local L = ns.L
local D = ns.Data

local ITEM_CACHE_VERSION = 2 -- 2: stats read in their unit (crit / hit were saved as rating, AP twice...)

-- With Kaballaddon, the windows look like the rest of the hub (same stone background and gold border).
function ns.Skin(f)
    local K = rawget(_G, "Kaballaddon")
    if f and K and K.SkinFrame then K.SkinFrame(f) end
end

function ns.Print(msg)
    DEFAULT_CHAT_FRAME:AddMessage("|cff33ccff" .. ns.L.ADDON_NAME .. "|r: " .. tostring(msg))
end

---------------------------------------------------------------------------
-- Saved variables
---------------------------------------------------------------------------
local DEFAULTS = {
    lang = "auto",
    minimap = { angle = 200, hide = false },
    minimapDungeon = { angle = 225, hide = false },
    bagDots = true,
    items = {},
    itemsVersion = ITEM_CACHE_VERSION,
}
local CHAR_DEFAULTS = {
    tab = "GEAR",
    showAhead = true, ahead = 3,
    hideGray = true, onlyReady = false,
    slot = "ANY", armorType = "AUTO", onlyUpgrades = false,
    faction = 0, onlyUsable = true,
    writs = { prof = "ANY", tier = "ANY", showDone = true },
    rare = { BAG = true, TRINKET = true, PET = true, MOUNT = true, QUALITY = true, RECIPE = false },
}

local function ApplyDefaults(t, d)
    for k, v in pairs(d) do
        if t[k] == nil then
            if type(v) == "table" then
                t[k] = {}
                ApplyDefaults(t[k], v)
            else
                t[k] = v
            end
        elseif type(v) == "table" and type(t[k]) == "table" then
            ApplyDefaults(t[k], v)
        end
    end
end

function ns.ResetChar()
    PlanDeMisionesCharDB = {}
    ApplyDefaults(PlanDeMisionesCharDB, CHAR_DEFAULTS)
    ns.char = PlanDeMisionesCharDB
    ns.EnsureClassSettings()
end

-- Class shown in the filter (defaults to the player's) and the stats ticked for it.
function ns.EnsureClassSettings()
    local c = ns.char
    if not c.class then c.class = select(2, UnitClass("player")) end
    c.statsByClass = c.statsByClass or {}
    c.roleByClass = c.roleByClass or {}
    -- 1.9.0: the ticked stats follow the role (before, every priest had Spirit and Healing ticked)
    if not c.roleV then
        c.roleV = 1
        c.statsByClass = {}
    end
    -- 1.13.0: «Auto» is now «General» (the average of the class's roles): re-tick its stats once
    if c.roleV < 2 then
        c.roleV = 2
        for classFile in pairs(c.statsByClass) do
            if not c.roleByClass[classFile] then c.statsByClass[classFile] = nil end
        end
    end
    if not c.statsByClass[c.class] then ns.ApplyStatPreset(c.class) end
end

-- Plan de Misiones, Mazmorra and Equipo listen for role and Lore Accurate changes.
ns.listeners = { role = {}, lore = {} }
function ns.Listen(kind, fn) table.insert(ns.listeners[kind], fn) end
local function Notify(kind)
    for _, fn in ipairs(ns.listeners[kind]) do
        local ok, err = pcall(fn)
        if not ok then geterrorhandler()(err) end
    end
    local K = rawget(_G, "Kaballaddon")
    if K and K.RefreshMain then pcall(K.RefreshMain) end
end
function ns.OnRoleChanged() Notify("role") end
function ns.OnLoreChanged() Notify("lore") end

---------------------------------------------------------------------------
-- Role of the build: DPS (melee / ranged / spells), healer or tank
---------------------------------------------------------------------------
local function PlayerClass() return select(2, UnitClass("player")) end

-- Role from the talents (the tree with most points), nil with fewer than 5 points.
-- Cached: scoring asks for it thousands of times per search; talent events clear it.
local talentCache, talentAt = nil, 0
function ns.ResetTalentRole() talentCache = nil end
local function ReadTalentRole(classFile)
    local map = D.TALENT_ROLES[classFile]
    if not (map and GetTalentTabInfo) then return nil end
    local best, bestPts, total = nil, 0, 0
    for tab = 1, 3 do
        local r = { pcall(GetTalentTabInfo, tab) }
        local pts
        if r[1] then
            -- Classic: name, icon, pointsSpent ... · later clients: id, name, desc, icon, pointsSpent ...
            if type(r[2]) == "string" and type(r[4]) == "number" then pts = r[4]
            elseif type(r[2]) == "number" and type(r[6]) == "number" then pts = r[6] end
        end
        pts = pts or 0
        total = total + pts
        if pts > bestPts then best, bestPts = tab, pts end
    end
    if total < 5 or not best then return nil end
    return map[best]
end
function ns.TalentRole(classFile)
    classFile = classFile or PlayerClass()
    if classFile ~= PlayerClass() then return ReadTalentRole(classFile) end
    -- re-read now and then too: at login the talents may not be loaded yet
    local now = GetTime and GetTime() or 0
    if talentCache == nil or now - talentAt > 30 then
        talentCache, talentAt = ReadTalentRole(classFile) or false, now
    end
    return talentCache or nil
end

-- The role chosen for a class ("AUTO" if none).
function ns.ChosenRole(classFile)
    local c = ns.char
    local r = c and c.roleByClass and c.roleByClass[classFile or (c and c.class) or PlayerClass()]
    return r or "AUTO"
end

-- The role in use for the stats: the chosen one, or (AUTO, shown as «General») "GENERAL": the average of
-- every role the class can play. Before 1.13.0 AUTO followed the talents, which was too strict while
-- levelling (a tank paladin ignored Attack Power and Crit). The saved value is still "AUTO" (nothing to migrate).
function ns.RoleFor(classFile)
    classFile = classFile or (ns.char and ns.char.class) or PlayerClass()
    local r = ns.ChosenRole(classFile)
    if r ~= "AUTO" then return r end
    return "GENERAL"
end

-- Your own role for the group (Plan de Encargos, the guild): the chosen one or, in General, the talents'.
-- "TANK" | "HEAL" | "MELEE" | "RANGED" | "CASTER" | nil
function ns.PlayerRole()
    local me = PlayerClass()
    local r = ns.ChosenRole(me)
    if r ~= "AUTO" then return r end
    return ns.TalentRole(me)
end
-- Group role letter for Plan de Encargos: "t" | "s" | "d" | nil
function ns.PlayerGroupRole()
    local r = ns.PlayerRole()
    return r and D.ROLE_GROUP[r] or nil
end

function ns.RolesFor(classFile)
    local out = { "AUTO" }
    for _, r in ipairs(D.CLASS_ROLES[classFile] or {}) do out[#out + 1] = r end
    return out
end

function ns.SetRole(classFile, role)
    classFile = classFile or ns.char.class
    ns.char.roleByClass = ns.char.roleByClass or {}
    ns.char.roleByClass[classFile] = (role ~= "AUTO") and role or nil
    ns.ApplyStatPreset(classFile)
    ns.ResetEquippedCache()
    if ns.OnRoleChanged then ns.OnRoleChanged() end
end

-- Text for a role ("DPS (spells)", "Healer"...). AUTO is «General».
function ns.RoleName(role, classFile)
    local names = L.ROLES
    if role == "AUTO" or role == "GENERAL" then return L.ROLE_GENERAL end
    return names[role] or role
end

-- General: the average of the weights of every role of the class (a stat only one role uses counts a third)
local generalCache = {}
local function GeneralWeights(classFile)
    if generalCache[classFile] ~= nil then return generalCache[classFile] or nil end
    local byRole = D.ROLE_WEIGHTS[classFile]
    local roles = D.CLASS_ROLES[classFile]
    local out, n = {}, 0
    if byRole and roles then
        for _, r in ipairs(roles) do
            local w = byRole[r] or D.WEIGHTS[classFile]
            if w then
                n = n + 1
                for k, v in pairs(w) do out[k] = (out[k] or 0) + v end
            end
        end
    end
    if n == 0 then
        generalCache[classFile] = false
        return nil
    end
    for k, v in pairs(out) do out[k] = v / n end
    generalCache[classFile] = out
    return out
end

local function RoleWeights(classFile, role)
    if role == nil then role = ns.RoleFor(classFile) end
    if role == "GENERAL" then return GeneralWeights(classFile) or D.WEIGHTS[classFile] end
    local byRole = role and D.ROLE_WEIGHTS[classFile]
    return (byRole and byRole[role]) or D.WEIGHTS[classFile]
end
ns.RoleWeights = RoleWeights

-- What gets ticked for a role: what matters for it (tiny weights, like a bit of Spirit for a Shadow priest,
-- stay unticked). In General, what any of the class's roles would tick.
local function PresetFor(w, sel)
    for k, v in pairs(w) do
        if k == "ARMOR" then
            if v >= 0.01 then sel[k] = true end
        elseif v >= 0.25 then
            sel[k] = true
        end
    end
end

function ns.ApplyStatPreset(classFile)
    local sel = {}
    local w = RoleWeights(classFile)
    if ns.RoleFor(classFile) == "GENERAL" and D.ROLE_WEIGHTS[classFile] and D.CLASS_ROLES[classFile] then
        for _, r in ipairs(D.CLASS_ROLES[classFile]) do
            local rw = D.ROLE_WEIGHTS[classFile][r]
            if rw then PresetFor(rw, sel) end
        end
    elseif w then
        PresetFor(w, sel)
    else
        for _, s in ipairs(D.STATS) do sel[s.key] = true end
    end
    ns.char.statsByClass = ns.char.statsByClass or {}
    ns.char.statsByClass[classFile] = sel
end

function ns.SelectedStats()
    return ns.char.statsByClass[ns.char.class] or {}
end

function ns.ClassId(classFile)
    for _, c in ipairs(D.GetClasses()) do
        if c.file == classFile then return c.id end
    end
end

function ns.ClassName(classFile)
    local names = L.CLASSES
    if type(names) == "table" and names[classFile] then return names[classFile] end
    for _, c in ipairs(D.GetClasses()) do
        if c.file == classFile then return c.name end
    end
    return classFile
end

---------------------------------------------------------------------------
-- Background jobs: long loops run a few milliseconds per frame
---------------------------------------------------------------------------
local jobs = {}
local runner = CreateFrame("Frame")
runner:Hide()
ns.jobRunner = runner -- (para las pruebas)
runner:SetScript("OnUpdate", function(self)
    local job = jobs[1]
    if not job then self:Hide() return end
    local start = debugprofilestop()
    while debugprofilestop() - start < 12 do
        local ok, err = coroutine.resume(job.co)
        if not ok then
            table.remove(jobs, 1)
            geterrorhandler()(err)
            break
        end
        if coroutine.status(job.co) == "dead" then
            table.remove(jobs, 1)
            if job.done then job.done() end
            break
        end
    end
end)

function ns.RunJob(name, fn, done)
    for i = #jobs, 1, -1 do
        if jobs[i].name == name then table.remove(jobs, i) end
    end
    jobs[#jobs + 1] = { name = name, co = coroutine.create(fn), done = done }
    runner:Show()
end

---------------------------------------------------------------------------
-- Questie access
---------------------------------------------------------------------------
function ns.HasQuestie()
    local db = rawget(_G, "LibQuestieDB")
    return type(db) == "table" and db.Quest and db.Item and db.Npc and true or false
end

function ns.Module(name)
    local loader = rawget(_G, "QuestieLoader")
    if loader and loader._modules and loader._modules[name] then
        return loader._modules[name]
    end
    return nil
end

local function DB() return rawget(_G, "LibQuestieDB") end
function ns.QGet(id, key) return DB().Quest.Get(id, key) end
function ns.AllQuestIds()
    local ok, ids = pcall(DB().Quest.GetAllIds)
    return (ok and type(ids) == "table") and ids or {}
end
function ns.IGet(id, key) return DB().Item.Get(id, key) end
function ns.NGet(id, key) return DB().Npc.Get(id, key) end
function ns.OGet(id, key)
    local o = DB().Object
    return o and o.Get(id, key)
end

-- Static quest record, cached for the session.
local QKEYS = { "name", "requiredLevel", "questLevel", "requiredRaces", "requiredClasses", "requiredMaxLevel",
    "startedBy", "finishedBy", "zoneOrSort", "preQuestSingle", "preQuestGroup", "exclusiveTo",
    "objectivesText", "reputationReward", "nextQuestInChain", "breadcrumbs" }
local questCache = {}
function ns.Quest(qid)
    local r = questCache[qid]
    if r == nil then
        local v = DB().Quest.GetAll(qid, QKEYS)
        if not v then
            questCache[qid] = false
            return nil
        end
        r = { id = qid }
        for i, k in ipairs(QKEYS) do r[k] = v[i] end
        questCache[qid] = r
    end
    return r or nil
end

-- The optional quest that leads to this one (Questie: "breadcrumbs"), e.g. Tabetha's Task -> Tiara of the Deep.
-- The one done or in the log, else the first this character can pick up; nil once it can't be picked up any more
-- (this quest is already in the log or done).
local function LeadIn(rec)
    if type(rec.breadcrumbs) ~= "table" then return nil end
    for _, id in ipairs(rec.breadcrumbs) do
        if ns.IsCompleted(id) or ns.IsOnQuest(id) then return id end
    end
    if ns.IsCompleted(rec.id) or ns.IsOnQuest(rec.id) then return nil end
    local corrections = ns.Module("QuestieCorrections")
    local hidden = corrections and corrections.hiddenQuests
    local classId = ns.ClassId(select(2, UnitClass("player")))
    local classFlag = classId and 2 ^ (classId - 1) or nil
    for _, id in ipairs(rec.breadcrumbs) do
        local r = ns.Quest(id)
        if r and not (hidden and hidden[id]) and ns.HasFlag(r.requiredRaces, ns.PlayerRaceFlag())
            and ns.HasFlag(r.requiredClasses, classFlag) then
            local npc = type(r.startedBy) == "table" and type(r.startedBy[1]) == "table" and r.startedBy[1][1]
            local side = npc and ns.NGet(npc, "friendlyToFaction")
            if type(side) ~= "string" or side == "" or side:find(ns.FactionLetter(), 1, true) then return id end
        end
    end
    return nil
end

-- Steps of a quest chain up to this quest (prerequisites first, this quest last).
-- optional = true: a step that leads to the next one but isn't needed to pick it up.
function ns.QuestChain(qid)
    local steps, seen = {}, {}
    local function visit(id, depth, optional)
        local old = seen[id]
        -- seen before: only go again if it was optional and now turns out to be needed
        if old and (old == true or optional or not old.optional) then return end
        if depth > 40 or #steps >= 40 then return end
        seen[id] = true
        local rec = ns.Quest(id)
        if not rec then return end
        if type(rec.preQuestGroup) == "table" then
            for _, pre in ipairs(rec.preQuestGroup) do visit(pre, depth + 1, optional) end
        end
        if type(rec.preQuestSingle) == "table" and #rec.preQuestSingle > 0 then
            -- Any one of them is enough: follow the one already done, else the first.
            local pick = rec.preQuestSingle[1]
            for _, pre in ipairs(rec.preQuestSingle) do
                if ns.IsCompleted(pre) then pick = pre break end
            end
            visit(pick, depth + 1, optional)
        end
        local lead = LeadIn(rec)
        if lead then visit(lead, depth + 1, true) end
        local step = old or { qid = id, rec = rec, done = ns.IsCompleted(id), onQuest = ns.IsOnQuest(id) }
        step.optional = optional or nil
        seen[id] = step
        if not old then steps[#steps + 1] = step end
    end
    visit(qid, 0)
    return steps
end

-- Is this the step to do now? (an optional one only counts while it's in your log)
function ns.StepPending(s)
    return not s.done and (s.onQuest or not s.optional)
end

-- Drop chance (%) of an item from an NPC, when Questie knows it (mostly quest items).
function ns.DropChance(itemId, npcId)
    local drop = ns.Module("DropDB")
    if not drop then return nil end
    for _, key in ipairs({ "tableCorrections", "tableWowhead", "tablePserver" }) do
        local t = drop[key]
        local row = type(t) == "table" and t[itemId]
        local v = type(row) == "table" and row[npcId]
        if type(v) == "number" and v > 0 then return v end
    end
    return nil
end

---------------------------------------------------------------------------
-- Player state helpers
---------------------------------------------------------------------------
local function HasFlag(mask, flag)
    if not mask or mask == 0 or not flag then return true end
    -- Arithmetic test: Forever race bits go past 32 bits.
    return (mask % (2 * flag)) >= flag
end
ns.HasFlag = HasFlag

function ns.PlayerRaceFlag()
    if ns._raceFlag == nil then
        local raceId = select(3, UnitRace("player"))
        local enum = DB() and DB().Enum
        ns._raceFlag = (enum and enum.raceMaskById and enum.raceMaskById[raceId]) or false
    end
    return ns._raceFlag or nil
end

function ns.FactionLetter()
    return UnitFactionGroup("player") == "Horde" and "H" or "A"
end

function ns.IsCompleted(qid)
    if C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted then
        return C_QuestLog.IsQuestFlaggedCompleted(qid) and true or false
    end
    if IsQuestFlaggedCompleted then return IsQuestFlaggedCompleted(qid) and true or false end
    local q = rawget(_G, "Questie")
    local c = q and q.db and q.db.char and q.db.char.complete
    return c and c[qid] and true or false
end

function ns.IsOnQuest(qid)
    if C_QuestLog and C_QuestLog.IsOnQuest then
        return C_QuestLog.IsOnQuest(qid) and true or false
    end
    if GetQuestLogIndexByID then return (GetQuestLogIndexByID(qid) or 0) > 0 end
    return false
end

-- The level the quest plan searches for: yours, or the one you pick in the window (+/-)
function ns.MaxPlayerLevel()
    local m = GetMaxPlayerLevel and GetMaxPlayerLevel()
    return (type(m) == "number" and m > 0) and m or 60
end

function ns.PlanLevel()
    local o = ns.char and ns.char.planLevel
    if type(o) == "number" and o >= 1 then return math.min(o, ns.MaxPlayerLevel()) end
    return UnitLevel("player") or 1
end

function ns.SetPlanLevel(v)
    v = math.max(1, math.min(ns.MaxPlayerLevel(), math.floor(v)))
    ns.char.planLevel = (v ~= (UnitLevel("player") or 1)) and v or nil
end

function ns.GreenRange()
    local compat = ns.Module("QuestieCompat")
    if compat and compat.GetQuestGreenRange then
        local ok, r = pcall(compat.GetQuestGreenRange)
        if ok and r then return r end
    end
    if C_QuestLog and C_QuestLog.GetTrivialRange then return C_QuestLog.GetTrivialRange() end
    if GetQuestGreenRange then return GetQuestGreenRange() end
    return 8
end

---------------------------------------------------------------------------
-- Index: quest -> reward items, item -> quests that need it, reputation quests
---------------------------------------------------------------------------
ns.index = { ready = false, progress = 0 }
local indexCallbacks = {}

function ns.OnIndexReady(fn)
    if ns.index.ready then fn() else indexCallbacks[#indexCallbacks + 1] = fn end
end

function ns.BuildIndex()
    if ns.index.ready or ns.index.building or not ns.HasQuestie() then return end
    ns.index.building = true
    local idx = { rewardsByQuest = {}, questsByItem = {}, startsByItem = {}, repQuests = {} }

    local function addItemQuest(itemId, qid)
        if type(itemId) ~= "number" or itemId <= 0 then return end
        local t = idx.questsByItem[itemId]
        if not t then
            t = {}
            idx.questsByItem[itemId] = t
        end
        for _, q in ipairs(t) do if q == qid then return end end
        t[#t + 1] = qid
    end

    ns.RunJob("index", function()
        local items = DB().Item.GetAllIds()
        local quests = DB().Quest.GetAllIds()
        local total = #items + #quests
        local done = 0

        for i = 1, #items do
            local id = items[i]
            local rewards = ns.IGet(id, "questRewards")
            if rewards then
                for _, qid in ipairs(rewards) do
                    local t = idx.rewardsByQuest[qid]
                    if not t then
                        t = {}
                        idx.rewardsByQuest[qid] = t
                    end
                    t[#t + 1] = id
                end
            end
            local starts = ns.IGet(id, "startQuest")
            if starts and starts > 0 then idx.startsByItem[id] = starts end
            done = done + 1
            if done % 300 == 0 then
                ns.index.progress = done / total
                coroutine.yield()
            end
        end

        for i = 1, #quests do
            local qid = quests[i]
            local objectives = ns.QGet(qid, "objectives")
            local itemObjectives = objectives and objectives[3]
            if type(itemObjectives) == "table" then
                for _, o in ipairs(itemObjectives) do
                    if type(o) == "table" then addItemQuest(o[1], qid) end
                end
            end
            addItemQuest(ns.QGet(qid, "sourceItemId"), qid)
            local req = ns.QGet(qid, "requiredSourceItems")
            if req then for _, itemId in ipairs(req) do addItemQuest(itemId, qid) end end
            if ns.QGet(qid, "reputationReward") then idx.repQuests[#idx.repQuests + 1] = qid end
            done = done + 1
            if done % 200 == 0 then
                ns.index.progress = done / total
                coroutine.yield()
            end
        end
    end, function()
        idx.ready = true
        idx.progress = 1
        ns.index = idx
        for _, fn in ipairs(indexCallbacks) do pcall(fn) end
        indexCallbacks = {}
    end)
end

---------------------------------------------------------------------------
-- Item info (instant fields + server data cached between sessions)
---------------------------------------------------------------------------
local itemCache = {}
local pendingItems = {}
-- Items the server does not have (they are in Questie but not in this realm) or that never answered:
-- they are not asked for again this session. Without this, asking again and again kept the list
-- refreshing every half second and the status stuck on «loading 1 items from server».
local itemGone, itemTries = {}, {}
local ITEM_WAIT, ITEM_TRIES = 15, 3
ns.pendingCount = 0

local function GetItemInfoCompat(id)
    if C_Item and C_Item.GetItemInfo then return C_Item.GetItemInfo(id) end
    return GetItemInfo(id)
end

local function GetItemInfoInstantCompat(id)
    if C_Item and C_Item.GetItemInfoInstant then return C_Item.GetItemInfoInstant(id) end
    return GetItemInfoInstant(id)
end

---------------------------------------------------------------------------
-- Stats of an item, each in its own unit (D.STATS / D.MOD_UNITS): Crit and Hit in %, Defense in points...
-- The game gives «chance» stats as a rating (0.5% crit = 7). How much rating is 1% is measured on real items:
-- when an item has a single rating stat and its tooltip a single «X%», rating / X is saved (for everyone on
-- this account) and used from then on. Until then, D.MOD_UNITS's first guess.
---------------------------------------------------------------------------
local scanTip
local calibrateTries = {}
local CALIBRATE_MAX = 5

local function TooltipPercents(link)
    if not scanTip then
        scanTip = CreateFrame("GameTooltip", "PlanDeMisionesScanTip", nil, "GameTooltipTemplate")
    end
    scanTip:SetOwner(WorldFrame, "ANCHOR_NONE")
    scanTip:ClearLines()
    scanTip:SetHyperlink(link)
    local found = {}
    for i = 1, scanTip:NumLines() or 0 do
        local fs = _G["PlanDeMisionesScanTipTextLeft" .. i]
        local text = fs and fs:GetText()
        if text then
            for num in text:gmatch("(%d+[%.,]?%d*)%%") do
                found[#found + 1] = tonumber((num:gsub(",", ".")))
            end
        end
    end
    scanTip:Hide()
    return found
end

function ns.RatingPerPct(mod)
    local saved = PlanDeMisionesDB and PlanDeMisionesDB.ratingPerPct and PlanDeMisionesDB.ratingPerPct[mod]
    if saved then return saved end
    local u = D.MOD_UNITS[mod]
    return type(u) == "table" and u.rating or nil
end

local function Calibrate(link, raw)
    if not PlanDeMisionesDB then return end
    PlanDeMisionesDB.ratingPerPct = PlanDeMisionesDB.ratingPerPct or {}
    local mod, value
    for k, v in pairs(raw) do
        local u = D.MOD_UNITS[k]
        if type(u) == "table" and u.rating and type(v) == "number" and v > 0 then
            if mod then return end -- two rating stats: can't tell which % is which
            mod, value = k, v
        end
    end
    if not mod or PlanDeMisionesDB.ratingPerPct[mod] then return end
    calibrateTries[mod] = (calibrateTries[mod] or 0) + 1
    if calibrateTries[mod] > CALIBRATE_MAX then return end
    local ok, pcts = pcall(TooltipPercents, link)
    if not ok or #pcts ~= 1 or not pcts[1] or pcts[1] <= 0 then return end
    local perPct = value / pcts[1]
    local guess = D.MOD_UNITS[mod].rating
    if perPct < guess / 4 or perPct > guess * 4 then return end -- not that line: leave the guess
    PlanDeMisionesDB.ratingPerPct[mod] = perPct
    -- a clearly different measure: the stats saved with the guess are wrong, read them again
    if math.abs(perPct - guess) / guess > 0.1 then
        PlanDeMisionesDB.items = {}
        for id in pairs(itemCache) do itemCache[id] = nil end
        if ns.ResetEquippedCache then ns.ResetEquippedCache() end
    end
end

-- One game key's value in its stat's unit (nil: a key we don't know how to read is not counted)
local function ToUnit(mod, v)
    local u = D.MOD_UNITS[mod]
    if u == "same" then return v end
    if type(u) ~= "table" then return nil end
    if u.scale then return v * u.scale end
    if u.rating then return v / (ns.RatingPerPct(mod) or u.rating) * (u.toUnit or 1) end
end

function ns.ReadStats(link)
    if not link then return nil end
    local getter = (C_Item and C_Item.GetItemStats) or rawget(_G, "GetItemStats")
    if not getter then return {} end
    local ok, raw = pcall(getter, link)
    if not ok or type(raw) ~= "table" then return {} end
    Calibrate(link, raw)
    local out = {}
    for _, s in ipairs(D.STATS) do
        local total = 0
        for _, mod in ipairs(s.mods) do
            local v = raw[mod]
            v = type(v) == "number" and ToUnit(mod, v) or nil
            if v then
                if s.pick == "max" then
                    if math.abs(v) > math.abs(total) then total = v end
                else
                    total = total + v
                end
            end
        end
        if total ~= 0 then out[s.key] = total end
    end
    return out
end

function ns.RequestItem(id)
    if pendingItems[id] or itemGone[id] then return end
    itemTries[id] = (itemTries[id] or 0) + 1
    if itemTries[id] > ITEM_TRIES then itemGone[id] = true; return end
    pendingItems[id] = true
    ns.pendingCount = ns.pendingCount + 1
    if C_Item and C_Item.RequestLoadItemDataByID then
        pcall(C_Item.RequestLoadItemDataByID, id)
    end
    -- no answer in a while: stop waiting for it (and stop counting it as «loading»)
    if C_Timer and C_Timer.After then
        C_Timer.After(ITEM_WAIT, function()
            if pendingItems[id] then
                pendingItems[id] = nil
                itemGone[id] = true
                ns.pendingCount = math.max(0, ns.pendingCount - 1)
                if ns.pendingCount == 0 then ns.RequestRefresh(0.6) end
            end
        end)
    end
end

function ns.GetItem(id)
    local c = itemCache[id]
    if not c then
        local _, _, _, equipLoc, icon, classID, subClassID = GetItemInfoInstantCompat(id)
        c = {
            id = id,
            equipLoc = equipLoc or "",
            icon = icon or 134400,
            classID = classID or ns.IGet(id, "class"),
            subClassID = subClassID or ns.IGet(id, "subClass"),
            reqLevel = ns.IGet(id, "requiredLevel"),
            name = ns.IGet(id, "name"),
        }
        local saved = PlanDeMisionesDB.items[id]
        if saved then
            c.quality, c.stats = saved.q, saved.s
            if saved.l then c.reqLevel = saved.l end
        end
        itemCache[id] = c
    end
    if not c.link then
        local name, link, quality, _, reqLevel = GetItemInfoCompat(id)
        if name and link then
            c.name, c.link, c.quality = name, link, quality
            if reqLevel and reqLevel > 0 then c.reqLevel = reqLevel end
            c.stats = ns.ReadStats(link) or c.stats
            PlanDeMisionesDB.items[id] = { q = quality, l = c.reqLevel, s = c.stats }
        elseif not c.stats then
            ns.RequestItem(id)
        end
    end
    return c
end

function ns.ItemLinkOrName(info)
    if info.link then return info.link end
    return "|cffffffff[" .. tostring(info.name or ("item:" .. info.id)) .. "]|r"
end

---------------------------------------------------------------------------
-- Scoring
---------------------------------------------------------------------------
-- role: nil = the class's role now (ns.RoleFor), false = generic levelling weights, or a role key.
function ns.Weight(classFile, statKey, role)
    local w
    if role == false then w = D.WEIGHTS[classFile] else w = RoleWeights(classFile, role) end
    if w and w[statKey] then return w[statKey] end
    return D.DEFAULT_WEIGHT[statKey] or 1
end

function ns.Score(stats, classFile, selected, role)
    if not stats then return nil end
    if role == nil then role = ns.RoleFor(classFile) or false end
    local w = (role == false) and D.WEIGHTS[classFile] or RoleWeights(classFile, role)
    local def = D.DEFAULT_WEIGHT
    local score = 0
    for key, value in pairs(stats) do
        if selected[key] then score = score + value * ((w and w[key]) or def[key] or 1) end
    end
    return score
end

-- Comparar con lo que llevas puesto (UPGRADE, "solo mejoras") es cosa de Plan de Equipo: define
-- ns.EquippedScore y su ns.ResetEquippedCache. Sin Plan de Equipo, ns.EquippedScore es nil y no se compara.
function ns.ResetEquippedCache() end

-- armorMode: "AUTO" = best armor your class wears at that level, "ANY" = any armor it can wear,
-- 1-4 = only cloth / leather / mail / plate (your explicit choice, even outside class proficiency).
function ns.CanUse(classFile, info, level, armorMode)
    if info.classID == 2 then
        local t = D.WEAPONS[classFile]
        if not t then return true end
        return t[info.subClassID] and true or false
    elseif info.classID == 4 then
        local sc = info.subClassID
        if sc == 0 or info.equipLoc == "INVTYPE_CLOAK" then return true end
        if type(armorMode) == "number" and sc and sc >= 1 and sc <= 4 then return sc == armorMode end
        local armor = D.ARMOR[classFile]
        if not armor then return true end
        if sc == 6 then return D.SHIELD[classFile] and true or false end
        if sc and sc >= 7 and sc <= 11 then return D.RELIC[classFile] == sc end
        if sc and sc >= 1 and sc <= 4 then
            local maxType = (level or 1) >= 40 and armor[2] or armor[1]
            if armorMode == "AUTO" then return sc == maxType end
            return sc <= maxType
        end
    end
    return true
end

---------------------------------------------------------------------------
-- Reputation helpers
---------------------------------------------------------------------------
function ns.ReputationRewards(qid)
    local rep = ns.Module("QuestieReputation")
    if rep and rep.GetReputationReward then
        local ok, t = pcall(rep.GetReputationReward, qid)
        if ok and type(t) == "table" and #t > 0 then return t end
    end
    local rec = ns.Quest(qid)
    return rec and rec.reputationReward or {}
end

---------------------------------------------------------------------------
-- Lore Accurate (per character): quests and dungeons that make sense for your race, faction and class
---------------------------------------------------------------------------
function ns.LoreOn() return ns.char and ns.char.lore and true or false end

function ns.SetLore(on)
    if not ns.char then return end
    ns.char.lore = on and true or nil
    ns.Print(on and L.LORE_ON or L.LORE_OFF)
    if ns.OnLoreChanged then ns.OnLoreChanged() end
end

local loreCtx
function ns.LoreContext()
    if loreCtx then return loreCtx end
    local _, race = UnitRace("player")
    local class = select(2, UnitClass("player"))
    local fac = ns.FactionLetter()
    local function set(list, into)
        into = into or {}
        for _, v in ipairs(list or {}) do into[v] = true end
        return into
    end
    local lc = { race = race, class = class, faction = fac, known = D.RACE_FACTION[race] ~= nil }
    lc.raceZones = set(D.LORE_RACE_ZONES[race])
    lc.factionZones = {}
    for r, f in pairs(D.RACE_FACTION) do
        if f == fac then set(D.LORE_RACE_ZONES[r], lc.factionZones) end
    end
    lc.classZones = set(D.LORE_CLASS_ZONES[class])
    lc.raceRep = {}
    if D.LORE_RACE_REP[race] then lc.raceRep[D.LORE_RACE_REP[race]] = true end
    set(D.LORE_CLASS_REP[class], lc.raceRep)
    lc.factionRep = set(D.LORE_FACTION_REP[fac])
    loreCtx = lc
    return lc
end

-- How well a quest fits your character: 3 your story (class quest, your race's zones or capital,
-- your class's places), 2 your faction, 1 neutral, 0 out of place (another race's starting zone).
function ns.LoreTier(rec, lc)
    lc = lc or ns.LoreContext()
    if rec.requiredClasses and rec.requiredClasses > 0 then return 3, "CLASS" end
    local z = rec.zoneOrSort
    if z and z > 0 then
        local start = D.LORE_START[z]
        if start and lc.known and not start[lc.race] then return 0, "OTHER_START" end
        if lc.raceZones[z] then return 3, "RACE" end
        if lc.classZones[z] then return 3, "CLASS_ZONE" end
    end
    local best = 1
    for _, pair in ipairs(ns.ReputationRewards(rec.id) or {}) do
        local fid, value = pair[1], pair[2]
        if fid and value and value > 0 then
            if lc.raceRep[fid] then return 3, "REP" end
            if lc.factionRep[fid] then best = 2 end
        end
    end
    if best == 2 then return 2, "FACTION_REP" end
    if z and z > 0 and lc.factionZones[z] then return 2, "FACTION" end
    return 1, "NEUTRAL"
end

-- Dungeons: 0 = the other faction's (hidden with Lore Accurate), 2 = tied to your race or class, 1 = the rest.
function ns.DungeonLore(d)
    local info = D.DUNGEON_LORE[d.key]
    if not info then return 1 end
    local lc = ns.LoreContext()
    if info.faction and info.faction ~= lc.faction then return 0 end
    if (info.races and info.races[lc.race]) or (info.classes and info.classes[lc.class]) then return 2 end
    return 1
end

function ns.FactionName(factionId)
    if C_Reputation and C_Reputation.GetFactionDataByID then
        local ok, d = pcall(C_Reputation.GetFactionDataByID, factionId)
        if ok and d and d.name and d.name ~= "" then return d.name end
    end
    if GetFactionInfoByID then
        local name = GetFactionInfoByID(factionId)
        if name and name ~= "" then return name end
    end
    local rep = ns.Module("QuestieReputation")
    if rep and rep.GetFactionName then
        local ok, name = pcall(rep.GetFactionName, factionId)
        if ok and name then return name end
    end
    return L.FACTION_N:format(factionId)
end

-- standingId (1-8), value inside the current level, size of the level; nil if unknown.
function ns.FactionStanding(factionId)
    if C_Reputation and C_Reputation.GetFactionDataByID then
        local ok, d = pcall(C_Reputation.GetFactionDataByID, factionId)
        if ok and d and d.reaction and d.reaction > 0 then
            local low, high = d.currentReactionThreshold or 0, d.nextReactionThreshold or 0
            return d.reaction, (d.currentStanding or 0) - low, high - low
        end
    end
    if GetFactionInfoByID then
        local name, _, standing, low, high, value = GetFactionInfoByID(factionId)
        if name and standing then return standing, (value or 0) - (low or 0), (high or 0) - (low or 0) end
    end
    return nil
end

---------------------------------------------------------------------------
-- Quiet Questie: keep it only as a database (no map icons, tracker or minimap button)
---------------------------------------------------------------------------
local function QuestieProfile()
    local q = rawget(_G, "Questie")
    return q and q.db and q.db.profile
end

function ns.IsQuestieQuiet()
    return PlanDeMisionesDB and PlanDeMisionesDB.quietQuestie and true or false
end

-- Returns false when Questie's settings are not available.
local function GetCVarCompat(name)
    if C_CVar and C_CVar.GetCVar then return C_CVar.GetCVar(name) end
    return GetCVar and GetCVar(name)
end

local function SetCVarCompat(name, value)
    if C_CVar and C_CVar.SetCVar then return pcall(C_CVar.SetCVar, name, value) end
    if SetCVar then return pcall(SetCVar, name, value) end
end

-- Blizzard's own quest markers (objective areas on the map and minimap).
-- Questie turns them off (questPOI = 0) when its objective icons are chosen; with Questie quiet,
-- that would leave no quest markers at all, so quiet mode keeps Blizzard's markers on.
function ns.EnsureBlizzardQuestMarkers()
    if GetCVarCompat("questPOI") == "0" then SetCVarCompat("questPOI", "1") end
end

function ns.SetQuietQuestie(on)
    local p = QuestieProfile()
    if not p then return false end
    PlanDeMisionesDB.quietBackup = PlanDeMisionesDB.quietBackup or {}
    local b = PlanDeMisionesDB.quietBackup
    local q = rawget(_G, "Questie")
    local g = q and q.db and q.db.global
    if on then
        if b.enabled == nil then
            b.enabled = p.enabled and true or false
            b.trackerEnabled = p.trackerEnabled and true or false
            b.minimapHide = (type(p.minimap) == "table" and p.minimap.hide) and true or false
            b.questPOI = GetCVarCompat("questPOI")
        end
        p.enabled = false
        p.trackerEnabled = false
        if type(p.minimap) == "table" then p.minimap.hide = true end
        -- Skip Questie's first-run "choose objective icons" window: choosing Questie there turns Blizzard's markers off.
        if type(g) == "table" and not g.tutorialObjectiveTypeChosen then
            g.tutorialObjectiveTypeChosen = true
            b.tutorialSkipped = true
        end
        ns.EnsureBlizzardQuestMarkers()
    else
        p.enabled = (b.enabled ~= false)
        p.trackerEnabled = (b.trackerEnabled ~= false)
        if type(p.minimap) == "table" then p.minimap.hide = b.minimapHide and true or false end
        if b.questPOI ~= nil then SetCVarCompat("questPOI", b.questPOI) end
        if b.tutorialSkipped and type(g) == "table" then g.tutorialObjectiveTypeChosen = nil end
        PlanDeMisionesDB.quietBackup = {}
    end
    PlanDeMisionesDB.quietQuestie = on and true or false
    return true
end

-- Ask before reloading the interface so the change takes effect.
-- Only add a key: reassigning the StaticPopupDialogs global would taint every Blizzard popup.
if type(StaticPopupDialogs) == "table" then
    StaticPopupDialogs["PLANDEMISIONES_RELOAD"] = {
        text = "%s",
        button1 = OKAY or "OK",
        button2 = CANCEL or "Cancel",
        OnAccept = function() ReloadUI() end,
        timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
    }
end

function ns.ToggleQuietQuestie(on)
    if on == nil then on = not ns.IsQuestieQuiet() end
    if not ns.SetQuietQuestie(on) then
        ns.Print(L.NO_QUESTIE)
        return
    end
    ns.Print(on and L.QUIET_ON or L.QUIET_OFF)
    if StaticPopup_Show then StaticPopup_Show("PLANDEMISIONES_RELOAD", L.RELOAD_ASK) end
end

-- In-game uninstaller: restore Questie, forget our settings, disable the addon and reload.
-- The addon's files stay on disk (the game cannot delete them): Desinstalar.bat removes them.
local function DisableSelf()
    local disable = (C_AddOns and C_AddOns.DisableAddOn) or rawget(_G, "DisableAddOn")
    if not disable then return end
    local me = UnitName and UnitName("player")
    -- Plan de Mazmorra (its own addon since 1.7.0) depends on this one: it goes too.
    for _, name in ipairs({ ADDON, "PlanDeMazmorra", "PlanDeEquipo" }) do
        pcall(disable, name)
        if me then pcall(disable, name, me) end
    end
end

-- Before the addon is switched off: Questie gets its icons back (and Blizzard's markers if ours added Questie)
function ns.PrepareRemoval()
    if ns.IsQuestieQuiet() then ns.SetQuietQuestie(false) end
    local install = rawget(_G, "PlanDeMisiones_Install")
    if type(install) == "table" and (install.questie or install.questieOurs) then ns.EnsureBlizzardQuestMarkers() end
end

function ns.Uninstall()
    ns.PrepareRemoval()
    ns.uninstalling = true
    if ns.UI then ns.UI:Hide() end
    if ns.minimapButton then ns.minimapButton:Hide() end
    if ns.dungeonMinimapButton then ns.dungeonMinimapButton:Hide() end
    if ns.DungeonUI then ns.DungeonUI:Hide() end
    DisableSelf()
    ReloadUI()
end

if type(StaticPopupDialogs) == "table" then
    StaticPopupDialogs["PLANDEMISIONES_UNINSTALL"] = {
        text = "%s",
        button1 = YES or "Yes",
        button2 = NO or "No",
        OnAccept = function() ns.Uninstall() end,
        timeout = 0, whileDead = true, hideOnEscape = true, showAlert = true, preferredIndex = 3,
    }
end

function ns.AskUninstall()
    if StaticPopup_Show then StaticPopup_Show("PLANDEMISIONES_UNINSTALL", L.UNINSTALL_ASK) end
end

-- First run after the installer added Questie: make it quiet before Questie draws anything.
local function InitQuiet()
    local install = rawget(_G, "PlanDeMisiones_Install")
    if type(install) ~= "table" or PlanDeMisionesDB.quietInit then return end
    -- Updated from QuestRadar (the old name): its quiet mode lives on in Questie, adopt it so it can be undone.
    if install.fromQuestRadar and not install.questie then
        local p = QuestieProfile()
        if not p then return end
        if p.enabled == false and p.trackerEnabled == false then
            PlanDeMisionesDB.quietQuestie = true
            PlanDeMisionesDB.quietBackup = { enabled = true, trackerEnabled = true, minimapHide = false }
            ns.EnsureBlizzardQuestMarkers()
        end
        PlanDeMisionesDB.quietInit = true
        return
    end
    if not install.questie then return end
    if ns.SetQuietQuestie(true) then
        PlanDeMisionesDB.quietInit = true
    else
        ns.quietPending = true
    end
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------
local events = CreateFrame("Frame")
ns.events = events
local refreshTimer

function ns.RequestRefresh(delay)
    if refreshTimer then refreshTimer:Cancel() end
    refreshTimer = C_Timer.NewTimer(delay or 0.3, function()
        refreshTimer = nil
        if ns.UI and ns.UI:IsShown() then ns.Refresh() end
    end)
end

events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("GET_ITEM_INFO_RECEIVED")
events:RegisterEvent("PLAYER_LEVEL_UP")
events:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
events:RegisterEvent("QUEST_TURNED_IN")
events:RegisterEvent("QUEST_ACCEPTED")
events:RegisterEvent("UPDATE_FACTION")
events:RegisterEvent("PLAYER_LOGOUT")
events:RegisterEvent("QUEST_LOG_UPDATE")
for _, e in ipairs({ "CHARACTER_POINTS_CHANGED", "PLAYER_TALENT_UPDATE", "ACTIVE_TALENT_GROUP_CHANGED" }) do
    pcall(events.RegisterEvent, events, e)
end

events:SetScript("OnEvent", function(_, event, arg1, arg2)
    if event == "ADDON_LOADED" and arg1 == ADDON then
        PlanDeMisionesDB = PlanDeMisionesDB or {}
        ApplyDefaults(PlanDeMisionesDB, DEFAULTS)
        if PlanDeMisionesDB.itemsVersion ~= ITEM_CACHE_VERSION then
            PlanDeMisionesDB.items = {}
            PlanDeMisionesDB.itemsVersion = ITEM_CACHE_VERSION
        end
        PlanDeMisionesCharDB = PlanDeMisionesCharDB or {}
        ApplyDefaults(PlanDeMisionesCharDB, CHAR_DEFAULTS)
        ns.char = PlanDeMisionesCharDB
        -- «Oficio en Zona» was a tab here while it was being tested; it lives in Plan de Oficios now
        if ns.char.tab ~= "GEAR" and ns.char.tab ~= "REP" and ns.char.tab ~= "RARE" and ns.char.tab ~= "MINE"
            and ns.char.tab ~= "WRITS" then ns.char.tab = "GEAR" end
        ns.char.profOff = nil
        -- 1.0.0 had an "only my armor type" checkbox
        if ns.char.onlyMyArmor ~= nil then
            ns.char.armorType = ns.char.onlyMyArmor and "AUTO" or "ANY"
            ns.char.onlyMyArmor = nil
        end
        InitQuiet()
    elseif event == "PLAYER_LOGOUT" then
        -- Saved variables are written after this event: clearing them here erases the addon's data.
        if ns.uninstalling then PlanDeMisionesDB = nil; PlanDeMisionesCharDB = nil end
    elseif event == "PLAYER_LOGIN" then
        if ns.quietPending then
            ns.quietPending = nil
            if ns.SetQuietQuestie(true) then
                PlanDeMisionesDB.quietInit = true
                ns.Print(L.QUIET_ON)
                if StaticPopup_Show then StaticPopup_Show("PLANDEMISIONES_RELOAD", L.RELOAD_ASK) end
            end
        elseif ns.IsQuestieQuiet() then
            -- Questie's settings were reset outside the game (Reiniciar-Questie.bat): it is no longer quiet.
            local p = QuestieProfile()
            if p and p.enabled and p.trackerEnabled then
                PlanDeMisionesDB.quietQuestie = false
                PlanDeMisionesDB.quietBackup = {}
            end
        end
        if ns.IsQuestieQuiet() then ns.EnsureBlizzardQuestMarkers() end
        ns.EnsureClassSettings()
        if ns.CreateMinimapButton then ns.CreateMinimapButton() end
        if ns.Bags then ns.Bags.Init() end
        -- Give Questie time to finish its own login work first.
        C_Timer.After(6, ns.BuildIndex)
    elseif event == "GET_ITEM_INFO_RECEIVED" then
        if pendingItems[arg1] then
            pendingItems[arg1] = nil
            ns.pendingCount = math.max(0, ns.pendingCount - 1)
            if arg2 == false then
                -- the server does not have this item: do not ask again (only refresh to clear the status)
                itemGone[arg1] = true
                if ns.pendingCount == 0 then ns.RequestRefresh(0.6) end
            else
                local c = itemCache[arg1]
                if c then c.link = nil end
                ns.RequestRefresh(0.6)
            end
        end
    elseif event == "PLAYER_LEVEL_UP" or event == "QUEST_TURNED_IN" or event == "QUEST_ACCEPTED" or event == "UPDATE_FACTION" then
        -- a picked level you have now reached goes back to "my level"
        if event == "PLAYER_LEVEL_UP" and ns.char and ns.char.planLevel and ns.char.planLevel <= (tonumber(arg1) or UnitLevel("player") or 1) then
            ns.char.planLevel = nil
        end
        if ns.UI and ns.UI.UpdateLevel then ns.UI:UpdateLevel() end
        if event == "PLAYER_LEVEL_UP" then ns.ResetTalentRole() end
        if ns.InvalidateZoneQuests and event ~= "UPDATE_FACTION" then ns.InvalidateZoneQuests() end
        ns.RequestRefresh(0.5)
    elseif event == "QUEST_LOG_UPDATE" then
        -- «Mis misiones» sigue al registro (no cuando lo lee el propio addon: abre y cierra cabeceras)
        if ns.char and ns.char.tab == "MINE" and not ns.ReadingLog() then ns.RequestRefresh(1) end
    elseif event == "PLAYER_EQUIPMENT_CHANGED" then
        ns.ResetEquippedCache()
        ns.RequestRefresh(0.5)
    elseif event == "CHARACTER_POINTS_CHANGED" or event == "PLAYER_TALENT_UPDATE" or event == "ACTIVE_TALENT_GROUP_CHANGED" then
        -- talents only decide your group role in «General» (Plan de Encargos); the stats don't change
        local before = ns.TalentRole()
        ns.ResetTalentRole()
        if ns.char and ns.TalentRole() ~= before and ns.ChosenRole(select(2, UnitClass("player"))) == "AUTO" then
            if ns.OnRoleChanged then ns.OnRoleChanged() end
        end
    end
end)

---------------------------------------------------------------------------
-- Slash commands
---------------------------------------------------------------------------
SLASH_PLANDEMISIONES1 = "/pdm"
SLASH_PLANDEMISIONES2 = "/planmisiones"
SLASH_PLANDEMISIONES3 = "/questplan"
SLASH_PLANDEMISIONES4 = "/qr"
SlashCmdList.PLANDEMISIONES = function(msg)
    msg = strtrim(msg or ""):lower()
    local cmd, rest = msg:match("^(%S*)%s*(.-)$")
    if cmd == "" then
        ns.ToggleUI()
    elseif cmd == "lang" then
        if rest == "es" then ns.SetLang("esES")
        elseif rest == "en" then ns.SetLang("enUS")
        else ns.SetLang(ns.GetLang() == "esES" and "enUS" or "esES") end
    elseif cmd == "dots" then
        PlanDeMisionesDB.bagDots = not PlanDeMisionesDB.bagDots
        ns.Print(PlanDeMisionesDB.bagDots and L.DOTS_ON or L.DOTS_OFF)
        if ns.Bags then ns.Bags.Update() end
        if ns.UI and ns.UI.SyncWidgets then ns.UI:SyncWidgets() end
    elseif cmd == "questie" then
        ns.ToggleQuietQuestie()
        if ns.UI and ns.UI.SyncWidgets then ns.UI:SyncWidgets() end
    elseif cmd == "tutorial" or cmd == "guia" or cmd == "guía" then
        if ns.ShowTutorial then ns.ShowTutorial() end
    elseif cmd == "libranzas" or cmd == "writs" then
        ns.char.tab = "WRITS"
        local ui = ns.CreateUI()
        if ui:IsShown() then ui:SyncWidgets(); ns.Refresh() else ui:Show() end
    elseif cmd == "minimapa" or cmd == "minimap" then
        ns.SetMinimapShown(PlanDeMisionesDB.minimap.hide and true or false)
    elseif cmd == "mazmorra" or cmd == "mazmorras" or cmd == "dungeon" or cmd == "dungeons" or cmd == "m" then
        if ns.ToggleDungeonPlan then
            if rest == "tutorial" or rest == "guia" or rest == "guía" then ns.ShowDungeonTutorial()
            elseif rest == "minimapa" or rest == "minimap" then ns.SetDungeonMinimapShown(PlanDeMisionesDB.minimapDungeon.hide and true or false)
            else ns.ToggleDungeonPlan() end
        else
            ns.Print(L.NO_DUNGEON_ADDON)
        end
    elseif cmd == "uninstall" or cmd == "desinstalar" then
        ns.AskUninstall()
    elseif cmd == "reset" then
        ns.ResetChar()
        PlanDeMisionesDB.framePos = nil
        PlanDeMisionesDB.dungeonPos = nil
        if ns.UI then ns.UI:ClearAllPoints(); ns.UI:SetPoint("CENTER"); ns.UI:SyncWidgets(); ns.Refresh() end
        if ns.DungeonUI then ns.DungeonUI:ClearAllPoints(); ns.DungeonUI:SetPoint("CENTER") end
        ns.Print(L.RESET_DONE)
    else
        ns.Print(L.HELP)
    end
end

function ns.SetLang(lang)
    local K = rawget(_G, "Kaballaddon")
    if type(K) == "table" and type(K.SetLanguage) == "function" then
        -- the language lives in Kaballaddon: /pdm lang changes it there (for every module)
        K.SetLanguage(lang == "esES" and "es" or "en")
        if K.RefreshMain then K.RefreshMain() end
    else
        PlanDeMisionesDB.lang = lang
    end
    ns.Print(L.LANG_SET)
    if ns.UI and ns.UI.ApplyLanguage then ns.UI:ApplyLanguage() end
    if ns.DungeonUI and ns.DungeonUI.ApplyLanguage then ns.DungeonUI:ApplyLanguage() end
    local helper = ns.HelperPanel and ns.HelperPanel()
    if helper then helper:ApplyLanguage() end
    if ns.Equipo and ns.Equipo.UI and ns.Equipo.UI.ApplyLanguage then ns.Equipo.UI:ApplyLanguage() end
end
