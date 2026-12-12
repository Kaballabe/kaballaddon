-- Plan de Misiones · «Mis misiones»: las misiones de tu registro y qué hacer con cada una
-- (entregar, hacer, si te pilla de paso, dejar para más tarde o abandonar), según su color
-- (nivel frente al tuyo), si su recompensa te mejora el equipo para tu clase y rol, la experiencia
-- y el dinero. Abandonar va siempre por un clic tuyo y una confirmación.
local ADDON, ns = ...
local L, D = ns.L, ns.Data

---------------------------------------------------------------------------
-- Leer el registro de misiones
---------------------------------------------------------------------------
local readingUntil = 0
-- El propio addon abre y cierra cabeceras al leer: esos QUEST_LOG_UPDATE no cuentan.
function ns.ReadingLog() return (GetTime and GetTime() or 0) < readingUntil end

local function NumEntries()
    if GetNumQuestLogEntries then
        local ok, n = pcall(GetNumQuestLogEntries)
        if ok and type(n) == "number" then return n end
    end
    if C_QuestLog and C_QuestLog.GetNumQuestLogEntries then
        local ok, n = pcall(C_QuestLog.GetNumQuestLogEntries)
        if ok and type(n) == "number" then return n end
    end
    return 0
end

-- title, level, suggestedGroup, isHeader, isCollapsed, isComplete (1 hecha, -1 fallida), questID
local function LogTitle(i)
    if GetQuestLogTitle then
        local ok, title, level, group, isHeader, collapsed, complete, _, qid = pcall(GetQuestLogTitle, i)
        if ok then return title, level, group, isHeader, collapsed, complete, qid end
        return nil
    end
    if C_QuestLog and C_QuestLog.GetInfo then
        local ok, info = pcall(C_QuestLog.GetInfo, i)
        if ok and type(info) == "table" then
            local complete
            if info.questID and C_QuestLog.IsComplete then
                local ok2, v = pcall(C_QuestLog.IsComplete, info.questID)
                if ok2 and v then complete = 1 end
            end
            if info.isFailed then complete = -1 end
            return info.title, info.level, info.suggestedGroup, info.isHeader, info.isCollapsed, complete, info.questID
        end
    end
    return nil
end

local function Call(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, a = pcall(fn, ...)
    if ok then return a end
    return nil
end

-- Las misiones del registro: { index, title, level, group, complete, qid, header, money, xp }
function ns.ReadQuestLog()
    readingUntil = (GetTime and GetTime() or 0) + 1.5
    local n = NumEntries()
    -- cabeceras plegadas: se despliegan para leer y se vuelven a plegar después
    local collapsed, selQid = {}, nil
    local sel = Call(rawget(_G, "GetQuestLogSelection"))
    for i = 1, n do
        local title, _, _, isHeader, isCollapsed, _, qid = LogTitle(i)
        if isHeader and isCollapsed and title then collapsed[title] = true end
        if i == sel then selQid = qid end
    end
    local expanded = false
    if next(collapsed) and rawget(_G, "ExpandQuestHeader") then
        expanded = pcall(ExpandQuestHeader, 0)
        n = NumEntries()
    end
    local select = rawget(_G, "SelectQuestLogEntry")
    local list, header = {}, nil
    for i = 1, n do
        local title, level, group, isHeader, _, complete, qid = LogTitle(i)
        if isHeader then
            header = title
        elseif title then
            local e = { index = i, title = title, level = tonumber(level) or 0, group = tonumber(group) or 0,
                complete = complete, qid = qid, header = header }
            -- el dinero (y la experiencia, si el juego la da) se leen con la misión seleccionada
            if select and pcall(select, i) then
                e.money = Call(rawget(_G, "GetQuestLogRewardMoney"))
                local xp = Call(rawget(_G, "GetQuestLogRewardXP"))
                if type(xp) == "number" and xp > 0 then e.xp = xp end
            end
            list[#list + 1] = e
        end
    end
    if expanded and rawget(_G, "CollapseQuestHeader") then
        for i = NumEntries(), 1, -1 do
            local title, _, _, isHeader = LogTitle(i)
            if isHeader and title and collapsed[title] then pcall(CollapseQuestHeader, i) end
        end
    end
    -- vuelve a dejar seleccionada la misión que tenías
    if select then
        local back = 0
        if selQid then
            for i = 1, NumEntries() do
                local _, _, _, isHeader, _, _, qid = LogTitle(i)
                if not isHeader and qid == selQid then back = i break end
            end
        end
        pcall(select, back)
    end
    return list
end

---------------------------------------------------------------------------
-- Experiencia y dinero
---------------------------------------------------------------------------
-- Experiencia por diferencia de nivel (reglas clásicas): de 6 niveles por encima de la misión, menos
local function XPFactor(level, ql)
    local d = level - ql
    if d <= 5 then return 1 end
    if d >= 10 then return 0.1 end
    return ({ [6] = 0.8, [7] = 0.6, [8] = 0.4, [9] = 0.2 })[d]
end

-- Experiencia de una misión para ti: número y true si es exacta (Questie o el juego), false si es aproximada
function ns.QuestXP(qid, ql, level, fromLog)
    if level >= ns.MaxPlayerLevel() then return 0, true end
    if fromLog and fromLog > 0 then return fromLog, true end
    local qx = ns.Module("QuestXP")
    if qid and qx and qx.GetQuestLogRewardXP then
        local ok, v = pcall(qx.GetQuestLogRewardXP, qx, qid, false)
        if ok and type(v) == "number" and v > 0 then return v, true end
    end
    local base = math.max(80, 140 * ql - 450)
    return math.floor(base * XPFactor(level, ql) / 10 + 0.5) * 10, false
end

local COIN = {
    g = "|TInterface\\MoneyFrame\\UI-GoldIcon:0:0:1:0|t",
    s = "|TInterface\\MoneyFrame\\UI-SilverIcon:0:0:1:0|t",
    c = "|TInterface\\MoneyFrame\\UI-CopperIcon:0:0:1:0|t",
}
function ns.MoneyText(copper)
    copper = math.floor(copper or 0)
    local g, s, c = math.floor(copper / 10000), math.floor(copper / 100) % 100, copper % 100
    if g > 0 then return s > 0 and ("%d%s %d%s"):format(g, COIN.g, s, COIN.s) or ("%d%s"):format(g, COIN.g) end
    if s > 0 then return c > 0 and ("%d%s %d%s"):format(s, COIN.s, c, COIN.c) or ("%d%s"):format(s, COIN.s) end
    return ("%d%s"):format(c, COIN.c)
end

function ns.XPText(xp)
    if xp >= 10000 then return ("%.0fk"):format(xp / 1000) end
    if xp >= 1000 then return ("%.1fk"):format(xp / 1000) end
    return tostring(xp)
end

---------------------------------------------------------------------------
-- Qué hacer con cada misión
---------------------------------------------------------------------------
ns.MQ_ORDER = { "TURNIN", "DO", "OPTIONAL", "LATER", "ABANDON" }
local ORDER = {}
for i, v in ipairs(ns.MQ_ORDER) do ORDER[v] = i end

-- Color de la misión como el del juego: rojo, naranja, amarillo, verde o gris
function ns.QuestColor(ql, level, green)
    local d = ql - level
    if d >= 5 then return "RED" end
    if d >= 3 then return "ORANGE" end
    if d >= -2 then return "YELLOW" end
    if -d <= (green or 8) then return "GREEN" end
    return "GRAY"
end

local COLOR_PTS = { ORANGE = 4, YELLOW = 3.5, GREEN = 1.5, GRAY = 0, RED = 2 }

-- La siguiente misión de la cadena (si no la tienes hecha): rec o nil
local function NextInChain(rec)
    local nxt = rec and rec.nextQuestInChain
    if type(nxt) == "number" and nxt > 0 and not ns.IsCompleted(nxt) then return ns.Quest(nxt) end
    return nil
end

-- Los stats y el contexto de búsqueda de equipo para tu propia clase (no la del filtro)
local function GearContext(level)
    local pc = select(2, UnitClass("player"))
    local stats = ns.char.statsByClass and ns.char.statsByClass[pc]
    if not stats then
        ns.ApplyStatPreset(pc)
        stats = ns.char.statsByClass[pc] or {}
    end
    local ctx = ns.BuildContext({ class = pc, isPlayerClass = true, slot = "ANY", armorMode = "AUTO",
        onlyUpgrades = false, stats = stats, level = level })
    ctx.level, ctx.maxLevel = level, level + 2
    return ctx
end

-- Evalúa una misión del registro. Devuelve el resultado para la lista (con verdict y reasons).
-- e: entrada de ReadQuestLog. ctx: GearContext. Las pruebas la llaman directamente.
function ns.JudgeQuest(e, level, ctx, green)
    local rec = e.qid and ns.Quest(e.qid)
    local known = rec ~= nil
    rec = rec or { id = e.qid or 0, name = e.title }
    local ql = (e.level and e.level > 0) and e.level or ((rec.questLevel and rec.questLevel > 0) and rec.questLevel) or level
    local req = (rec.requiredLevel and rec.requiredLevel > 0) and rec.requiredLevel or ql
    local r = {
        qid = e.qid or 0, rec = rec, questLevel = ql, reqLevel = req, ready = true, onQuest = true,
        classQuest = rec.requiredClasses and rec.requiredClasses > 0, logIndex = e.index, logTitle = e.title,
        zoneText = e.header, group = e.group or 0,
    }
    local reasons = {}
    local function Add(text, color) reasons[#reasons + 1] = { text = text, color = color } end
    local maxed = level >= ns.MaxPlayerLevel()
    local color = ns.QuestColor(ql, level, green)
    r.color = color

    -- recompensa: ¿te mejora el equipo?
    local pct
    if known and ctx and ctx.idx and ctx.idx.rewardsByQuest and ns.EvalGear then
        local ok, has = pcall(ns.EvalGear, r, ctx)
        if not ok or not has then r.items = nil end
        local best = r.items and r.items[1]
        if best and best.upgrade and best.score then
            local eq = best.equipped or 0
            pct = eq > 0 and math.floor((best.score / eq - 1) * 100 + 0.5) or 100
        end
    end

    -- experiencia y dinero
    local xp, exact = ns.QuestXP(e.qid, ql, level, e.xp)
    r.xp, r.xpExact, r.money = xp, exact, e.money or 0

    -- puntos (equilibrado: primero color/experiencia, luego equipo, el dinero desempata)
    local value = maxed and 0 or COLOR_PTS[color]
    if pct then value = value + 2.5 + math.min(2, pct / 25)
    elseif r.items then value = value + 0.3 end
    local moneyRef = math.max(100, level * level * 4)
    value = value + math.min(maxed and 4 or 1.5, (r.money or 0) / moneyRef * (maxed and 2 or 1))
    if r.classQuest then value = value + 1 end
    local nextRec = NextInChain(rec)
    if nextRec then value = value + 0.5 end
    r.sortValue = value

    -- veredicto
    local verdict
    local dungeon = known and ns.QuestDungeon and ns.QuestDungeon(r.qid, rec)
    if e.complete == 1 or e.complete == true then
        verdict = "TURNIN"
        Add(L.MQ_R_COMPLETE, "33ff33")
    elseif e.complete == -1 then
        verdict = "ABANDON"
        Add(L.MQ_R_FAILED, "ff5050")
    elseif color == "RED" then
        verdict = "LATER"
        Add(L.MQ_R_RED:format(ql, level), "ff5050")
    elseif dungeon and dungeon.min and level < dungeon.min then
        verdict = "LATER"
        Add(L.MQ_R_DUNGEON:format(ns.DungeonName and ns.DungeonName(dungeon) or dungeon.key or "?", dungeon.min), "ff9933")
    elseif color == "ORANGE" and (r.group or 0) > 1 then
        verdict = "LATER"
        Add(L.MQ_R_ORANGE:format(ql), "ff9933")
    elseif color == "GRAY" then
        if pct or r.classQuest or (nextRec and ns.QuestColor(nextRec.questLevel or ql, level, green) ~= "GRAY") then
            verdict = "OPTIONAL"
        else
            verdict = maxed and ((r.money or 0) >= moneyRef and "OPTIONAL" or "ABANDON") or "ABANDON"
        end
        Add(maxed and L.MQ_R_MAXLEVEL or L.MQ_R_GRAY, "9d9d9d")
    elseif color == "GREEN" then
        verdict = (value >= 3) and "DO" or "OPTIONAL"
        Add(L.MQ_R_GREEN, "40c040")
    else
        verdict = "DO"
        Add(color == "ORANGE" and L.MQ_R_ORANGE:format(ql) or L.MQ_R_YELLOW, color == "ORANGE" and "ff9933" or "ffff00")
    end
    if verdict ~= "TURNIN" and verdict ~= "ABANDON" and (r.group or 0) > 1 then Add(L.MQ_R_GROUP:format(r.group), "ff9933") end
    if dungeon and verdict ~= "LATER" then
        Add(L.MQ_R_IN_DUNGEON:format(ns.DungeonName and ns.DungeonName(dungeon) or dungeon.key or "?"), "ff9933")
    end
    if pct then
        Add(L.MQ_R_UPGRADE:format(ns.ItemLinkOrName(r.items[1].info), pct), "00ff00")
    elseif r.items then
        Add(L.MQ_R_USABLE, "cccccc")
    end
    if not maxed and xp > 0 then Add(L.MQ_R_XP:format((exact and "" or "~") .. ns.XPText(xp)), "80c0ff") end
    if (r.money or 0) > 0 then Add(L.MQ_R_MONEY:format(ns.MoneyText(r.money)), "ffd100") end
    if r.classQuest then Add(L.MQ_R_CLASS, "a335ee") end
    if nextRec then Add(L.MQ_R_CHAIN:format(nextRec.name or "?"), "cccccc") end
    if not known then Add(L.MQ_R_UNKNOWN, "9d9d9d") end

    r.verdict, r.reasons = verdict, reasons
    r.upgrade, r.upgradePct = pct and true or nil, pct
    return r
end

-- «Mis misiones»: la lista para la ventana, agrupada por lo que conviene hacer
function ns.MyQuestResults()
    local level = UnitLevel("player") or 1
    local green = ns.GreenRange()
    local ctx = ns.index.ready and GearContext(level) or nil
    if ns.ResetEquippedCache then ns.ResetEquippedCache() end
    local out = {}
    for _, e in ipairs(ns.ReadQuestLog()) do
        local ok, r = pcall(ns.JudgeQuest, e, level, ctx, green)
        if ok and r then out[#out + 1] = r elseif not ok then geterrorhandler()(r) end
    end
    table.sort(out, function(a, b)
        if a.verdict ~= b.verdict then return ORDER[a.verdict] < ORDER[b.verdict] end
        if a.sortValue ~= b.sortValue then return a.sortValue > b.sortValue end
        return (a.logIndex or 0) < (b.logIndex or 0)
    end)
    return out
end

-- Las filas de la lista: cabecera por grupo y debajo sus misiones
function ns.MyQuestEntries(results)
    local entries, counts = {}, {}
    for _, r in ipairs(results) do counts[r.verdict] = (counts[r.verdict] or 0) + 1 end
    local last
    for _, r in ipairs(results) do
        if r.verdict ~= last then
            last = r.verdict
            entries[#entries + 1] = { header = L["MQ_G_" .. r.verdict]:format(counts[r.verdict]), verdict = r.verdict }
        end
        entries[#entries + 1] = { result = r }
    end
    return entries
end

---------------------------------------------------------------------------
-- Abandonar (siempre con un clic tuyo y una confirmación)
---------------------------------------------------------------------------
local function FindLogIndex(qid, title)
    local n = NumEntries()
    for i = 1, n do
        local t, _, _, isHeader, _, _, id = LogTitle(i)
        if not isHeader and ((qid and qid > 0 and id == qid) or (t and t == title)) then return i end
    end
    return nil
end

-- Lo que el juego tenga para abandonar: las órdenes de siempre o las de C_QuestLog (clientes nuevos)
local function AbandonFns()
    local q = rawget(_G, "C_QuestLog")
    local set = rawget(_G, "SetAbandonQuest") or (type(q) == "table" and q.SetAbandonQuest)
    local go = rawget(_G, "AbandonQuest") or (type(q) == "table" and q.AbandonQuest)
    return set, go
end

local function StillInLog(qid, title)
    for _, e in ipairs(ns.ReadQuestLog()) do
        if (qid and qid > 0 and e.qid == qid) or (e.title and e.title == title) then return true end
    end
    return false
end

function ns.AbandonQuest(qid, title)
    -- la misión puede estar bajo una cabecera plegada: se despliega para encontrarla y se vuelve a plegar
    local collapsed = {}
    for i = 1, NumEntries() do
        local t, _, _, isHeader, isCollapsed = LogTitle(i)
        if isHeader and isCollapsed and t then collapsed[t] = true end
    end
    local expanded = next(collapsed) and rawget(_G, "ExpandQuestHeader") and pcall(ExpandQuestHeader, 0)

    local i = FindLogIndex(qid, title)
    local set, go = AbandonFns()
    local done, why = false, nil
    if not i then
        why = "not in log"
    elseif not (set and go) then
        why = "no API"
    else
        local q = rawget(_G, "C_QuestLog")
        if qid and qid > 0 and type(q) == "table" and type(q.SetSelectedQuest) == "function" then pcall(q.SetSelectedQuest, qid) end
        local sel = rawget(_G, "SelectQuestLogEntry")
        if sel then pcall(sel, i) end
        local ok1, e1 = pcall(set)
        local ok2, e2 = false, nil
        if ok1 then ok2, e2 = pcall(go) end
        done = ok1 and ok2
        if not done then why = tostring(e1 or e2) end
    end

    if expanded and rawget(_G, "CollapseQuestHeader") then
        for j = NumEntries(), 1, -1 do
            local t, _, _, isHeader = LogTitle(j)
            if isHeader and t and collapsed[t] then pcall(CollapseQuestHeader, j) end
        end
    end

    if not done then
        ns.Print(L.MQ_ABANDON_FAIL:format(title or "?") .. " |cff888888(" .. (why or "?") .. ")|r")
        return false
    end
    -- se comprueba que de verdad ha salido del registro
    C_Timer.After(1.5, function()
        if StillInLog(qid, title) then
            ns.Print(L.MQ_ABANDON_FAIL:format(title or "?") .. " |cff888888(still in log)|r")
        else
            ns.Print(L.MQ_ABANDONED:format(title or "?"))
        end
        ns.RequestRefresh(0.1)
    end)
    return true
end

if type(StaticPopupDialogs) == "table" then
    StaticPopupDialogs["PLANDEMISIONES_ABANDON"] = {
        text = "%s",
        button1 = YES or "Yes",
        button2 = NO or "No",
        OnAccept = function(self, data)
            data = data or (self and self.data)
            if type(data) == "table" then ns.AbandonQuest(data.qid, data.title) end
        end,
        timeout = 0, whileDead = true, hideOnEscape = true, showAlert = true, preferredIndex = 3,
    }
end

function ns.AskAbandon(r)
    if not r then return end
    local name = r.logTitle or (r.rec and r.rec.name) or "?"
    if StaticPopup_Show then
        StaticPopup_Show("PLANDEMISIONES_ABANDON", L.MQ_ABANDON_ASK:format(name), nil, { qid = r.qid, title = name })
    end
end

-- La pestaña en la ventana
function ns.RefreshMyQuests()
    if not ns.UI then return end
    local results = ns.MyQuestResults()
    local status = L.MQ_STATUS:format(#results)
    if (ns.pendingCount or 0) > 0 then status = status .. "  ·  " .. L.LOADING_ITEMS:format(ns.pendingCount) end
    ns.UI:SetStatus(status)
    ns.UI:SetEntries(ns.MyQuestEntries(results), "MINE", #results == 0 and L.MQ_EMPTY or nil)
end
