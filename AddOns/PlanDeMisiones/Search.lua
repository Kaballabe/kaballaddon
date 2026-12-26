local ADDON, ns = ...
local L, D = ns.L, ns.Data

local MAX_RESULTS = 400
local npcFactionCache = {}

local function NpcFaction(npcId)
    local f = npcFactionCache[npcId]
    if f == nil then
        f = ns.NGet(npcId, "friendlyToFaction") or false
        npcFactionCache[npcId] = f
    end
    return f or nil
end

-- over: optional overrides (class, slot, stats, onlyUpgrades...) for other modules (Plan de Equipo).
function ns.BuildContext(over)
    local ctx = ns.BuildBaseContext()
    for k, v in pairs(over or {}) do ctx[k] = v end
    if over and over.stats then ctx.hasStats = next(over.stats) ~= nil end
    if over and over.level then ctx.maxLevel = over.level + (ctx.ahead or 0) end
    -- another class (Plan de Equipo): its own role
    if over and over.class and over.role == nil then ctx.role = ns.RoleFor(over.class) or false end
    return ctx
end

function ns.BuildBaseContext()
    local c = ns.char
    local level = UnitLevel("player")
    local ahead = c.showAhead and (c.ahead or 3) or 0
    local playerClass = select(2, UnitClass("player"))
    local classFile = c.class or playerClass
    local classId = ns.ClassId(classFile)
    local selected = ns.SelectedStats()
    local hasStats = next(selected) ~= nil

    local corrections = ns.Module("QuestieCorrections")
    local questieDB = ns.Module("QuestieDB")

    return {
        tab = c.tab,
        level = level,
        maxLevel = level + ahead,
        ahead = ahead,
        greenRange = ns.GreenRange(),
        hideGray = c.hideGray,
        onlyReady = c.onlyReady,
        class = classFile,
        role = ns.RoleFor(classFile) or false,
        lore = ns.LoreOn(),
        loreCtx = ns.LoreOn() and ns.LoreContext() or nil,
        classFlag = classId and 2 ^ (classId - 1) or nil,
        isPlayerClass = (classFile == playerClass),
        raceFlag = ns.PlayerRaceFlag(),
        factionLetter = ns.FactionLetter(),
        slot = c.slot or "ANY",
        armorMode = c.armorType or "AUTO",
        onlyUpgrades = c.onlyUpgrades,
        stats = selected,
        hasStats = hasStats,
        faction = c.faction or 0,
        onlyUsable = c.onlyUsable,
        rare = c.rare,
        hidden = corrections and corrections.hiddenQuests,
        blacklist = questieDB and questieDB.autoBlacklist,
        idx = ns.index,
    }
end

-- Checks that apply to every tab. Returns a result skeleton or nil.
local function BaseFilter(qid, ctx)
    if ctx.hidden and ctx.hidden[qid] then return nil end
    local bl = ctx.blacklist and ctx.blacklist[qid]
    if bl and (bl ~= "class" or ctx.isPlayerClass) then return nil end

    local rec = ns.Quest(qid)
    if not rec or not rec.name then return nil end

    local req = rec.requiredLevel
    if not req or req <= 0 then req = 1 end
    local ql = rec.questLevel
    if not ql or ql <= 0 then ql = math.max(req, ctx.level) end

    if req > ctx.maxLevel then return nil end
    if rec.requiredMaxLevel and rec.requiredMaxLevel > 0 and ctx.level > rec.requiredMaxLevel then return nil end
    if ctx.hideGray and (ctx.level - ql) > ctx.greenRange then return nil end
    if not ns.HasFlag(rec.requiredRaces, ctx.raceFlag) then return nil end
    if not ns.HasFlag(rec.requiredClasses, ctx.classFlag) then return nil end
    if ns.IsCompleted(qid) then return nil end

    if rec.exclusiveTo then
        for _, other in ipairs(rec.exclusiveTo) do
            if ns.IsCompleted(other) or ns.IsOnQuest(other) then return nil end
        end
    end

    -- Quest giver must be friendly to the player's faction.
    local starters = rec.startedBy
    local npcs = starters and starters[1]
    if type(npcs) == "table" and npcs[1] then
        local friendly = NpcFaction(npcs[1])
        if type(friendly) == "string" and friendly ~= "" and not friendly:find(ctx.factionLetter, 1, true) then
            return nil
        end
    end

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
    if onQuest then ready = true end
    if ctx.onlyReady and not ready then return nil end

    return {
        qid = qid, rec = rec, reqLevel = req, questLevel = ql,
        group = (req <= ctx.level) and 0 or req,
        ready = ready, onQuest = onQuest,
        classQuest = rec.requiredClasses and rec.requiredClasses > 0,
    }
end

ns.BaseFilter = function(qid, ctx) return BaseFilter(qid, ctx) end

local function SlotMatches(info, slot)
    if slot == "BAG" then
        return info.classID == 1 or info.equipLoc == "INVTYPE_BAG"
    elseif slot == "ANY" then
        return D.INV_SLOTS[info.equipLoc] ~= nil
    end
    local locs = D.SLOT_LOCS[slot]
    return locs and locs[info.equipLoc] or false
end

ns.SlotMatches = SlotMatches

local function EvalGear(res, ctx)
    local itemIds = ctx.idx.rewardsByQuest[res.qid]
    if not itemIds then return false end
    local targetLevel = math.max(ctx.level, res.reqLevel)
    local passed = {}
    for _, itemId in ipairs(itemIds) do
        local info = ns.GetItem(itemId)
        local ok = SlotMatches(info, ctx.slot)
        if ok and ctx.slot ~= "BAG" then ok = ns.CanUse(ctx.class, info, targetLevel, ctx.armorMode) end
        if ok and info.reqLevel and info.reqLevel > ctx.maxLevel then ok = false end
        if ok then
            local score = ns.Score(info.stats, ctx.class, ctx.stats, ctx.role)
            local equipped, upgrade
            if score and ctx.isPlayerClass and ns.EquippedScore and D.INV_SLOTS[info.equipLoc] then
                equipped = ns.EquippedScore(info.equipLoc, ctx.class, ctx.stats, ctx.role)
                upgrade = score > (equipped or 0)
            end
            if ctx.slot ~= "BAG" and ctx.hasStats and score == 0 then ok = false end
            if ok and ctx.onlyUpgrades and ns.EquippedScore and score and not upgrade then ok = false end
            if ok then
                passed[#passed + 1] = { info = info, score = score, equipped = equipped, upgrade = upgrade }
            end
        end
    end
    if #passed == 0 then return false end
    table.sort(passed, function(a, b) return (a.score or -1) > (b.score or -1) end)
    res.items = passed
    res.sortValue = passed[1].score or 0
    res.upgrade = passed[1].upgrade
    return true
end
ns.EvalGear = EvalGear

local function RareKinds(info)
    local kinds = {}
    if info.classID == 1 or info.equipLoc == "INVTYPE_BAG" then kinds.BAG = true end
    if info.equipLoc == "INVTYPE_TRINKET" then kinds.TRINKET = true end
    if info.classID == 15 and info.subClassID == 2 then kinds.PET = true end
    if info.classID == 15 and info.subClassID == 5 then kinds.MOUNT = true end
    if info.classID == 9 then kinds.RECIPE = true end
    if info.quality and info.quality >= 3 then kinds.QUALITY = true end
    return kinds
end
ns.RareKinds = RareKinds

local function EvalRare(res, ctx)
    local itemIds = ctx.idx.rewardsByQuest[res.qid]
    if not itemIds then return false end
    local targetLevel = math.max(ctx.level, res.reqLevel)
    local passed = {}
    for _, itemId in ipairs(itemIds) do
        local info = ns.GetItem(itemId)
        local kinds = RareKinds(info)
        local match = false
        for kind in pairs(kinds) do
            if ctx.rare[kind] then match = true break end
        end
        if match and ctx.onlyUsable and (info.classID == 2 or info.classID == 4) then
            match = ns.CanUse(ctx.class, info, targetLevel, "ANY")
        end
        if match then passed[#passed + 1] = { info = info, kinds = kinds } end
    end
    if #passed == 0 then return false end
    table.sort(passed, function(a, b) return (a.info.quality or 0) > (b.info.quality or 0) end)
    res.items = passed
    res.sortValue = passed[1].info.quality or 0
    return true
end

local function EvalRep(res, ctx, factionsSeen)
    local rewards = ns.ReputationRewards(res.qid)
    local best, bestFaction = 0, nil
    for _, pair in ipairs(rewards) do
        local fid, value = pair[1], pair[2]
        if fid and value and value > 0 then
            factionsSeen[fid] = (factionsSeen[fid] or 0) + 1
            if (ctx.faction == 0 or ctx.faction == fid) and value > best then
                best, bestFaction = value, fid
            end
        end
    end
    if not bestFaction then return false end
    res.rep = rewards
    res.repFaction = bestFaction
    res.sortValue = best
    local itemIds = ctx.idx.rewardsByQuest[res.qid]
    if itemIds then
        res.items = {}
        for i = 1, math.min(3, #itemIds) do res.items[i] = { info = ns.GetItem(itemIds[i]) } end
    end
    return true
end

-- Lore Accurate: drops quests out of place for your race (another race's starting zone) and
-- notes how well the rest fit (3 your story, 2 your faction, 1 neutral). Run after the tab's own
-- check, because it may look up the reputation rewards.
local function LoreOK(res, ctx)
    if not ctx.lore then return true end
    local tier, why = ns.LoreTier(res.rec, ctx.loreCtx)
    if tier == 0 then return false end
    res.lore, res.loreWhy = tier, why
    return true
end
ns.LoreOK = LoreOK

local function LoreSort(a, b)
    return (a.lore or 1) > (b.lore or 1)
end

-- Runs the search for the current tab in the background, then hands the results to the UI.
-- Quests whose rewards fit one equipment slot (Plan de Equipo): runs as a job, then done(results).
-- over: context overrides (slot, stats, onlyUpgrades...). Same filters as the Gear tab otherwise.
function ns.FindQuestRewards(over, done)
    if not ns.HasQuestie() then done({}) return end
    if not ns.index.ready then
        ns.BuildIndex()
        ns.OnIndexReady(function() ns.FindQuestRewards(over, done) end)
        return
    end
    local ctx = ns.BuildContext(over)
    ctx.hideGray = true
    ns.ResetEquippedCache()
    local results = {}
    ns.RunJob("search-slot", function()
        local n = 0
        for qid in pairs(ctx.idx.rewardsByQuest) do
            local res = BaseFilter(qid, ctx)
            if res and EvalGear(res, ctx) and LoreOK(res, ctx) then results[#results + 1] = res end
            n = n + 1
            if n % 150 == 0 then coroutine.yield() end
        end
    end, function()
        table.sort(results, function(a, b)
            if a.group ~= b.group then return a.group < b.group end
            if ctx.lore and (a.lore or 1) ~= (b.lore or 1) then return LoreSort(a, b) end
            return (a.sortValue or 0) > (b.sortValue or 0)
        end)
        done(results)
    end)
end

function ns.Refresh()
    if not ns.UI then return end
    if not ns.HasQuestie() then
        ns.UI:SetStatus(L.NO_QUESTIE)
        ns.UI:SetResults({}, {})
        return
    end
    if not ns.index.ready then
        ns.BuildIndex()
        ns.UI:SetStatus(L.INDEXING:format(math.floor((ns.index.progress or 0) * 100)))
        ns.OnIndexReady(function() ns.RequestRefresh(0.05) end)
        C_Timer.After(0.5, function()
            if not ns.index.ready and ns.UI:IsShown() then ns.Refresh() end
        end)
        return
    end

    -- «Mis misiones» va por su cuenta (MyQuests.lua)
    if ns.char.tab == "MINE" then return ns.RefreshMyQuests() end
    if ns.char.tab == "WRITS" then return ns.RefreshWrits() end   -- (Writs.lua)

    ns.UI:SetStatus(L.SEARCHING)
    local ctx = ns.BuildContext({ level = ns.PlanLevel() })
    ns.ResetEquippedCache()
    local results, factionsSeen = {}, {}

    ns.RunJob("search", function()
        local n = 0
        local function step()
            n = n + 1
            if n % 150 == 0 then coroutine.yield() end
        end
        if ctx.tab == "REP" then
            for _, qid in ipairs(ctx.idx.repQuests) do
                local res = BaseFilter(qid, ctx)
                if res and EvalRep(res, ctx, factionsSeen) and LoreOK(res, ctx) then results[#results + 1] = res end
                step()
            end
        else
            local eval = (ctx.tab == "RARE") and EvalRare or EvalGear
            for qid in pairs(ctx.idx.rewardsByQuest) do
                local res = BaseFilter(qid, ctx)
                if res and eval(res, ctx) and LoreOK(res, ctx) then results[#results + 1] = res end
                step()
            end
        end
    end, function()
        table.sort(results, function(a, b)
            if a.group ~= b.group then return a.group < b.group end
            if ctx.lore and (a.lore or 1) ~= (b.lore or 1) then return LoreSort(a, b) end
            if (a.sortValue or 0) ~= (b.sortValue or 0) then return (a.sortValue or 0) > (b.sortValue or 0) end
            if a.questLevel ~= b.questLevel then return a.questLevel > b.questLevel end
            return a.qid < b.qid
        end)
        local total = #results
        if total > MAX_RESULTS then
            for i = total, MAX_RESULTS + 1, -1 do results[i] = nil end
        end
        local status = L.RESULTS:format(total)
        if ns.pendingCount > 0 then status = status .. "  ·  " .. L.LOADING_ITEMS:format(ns.pendingCount) end
        ns.UI:SetStatus(status)
        ns.UI:SetResults(results, factionsSeen)
    end)
end
