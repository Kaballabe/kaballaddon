-- Plan de Misiones · «Libranzas»: las 150 libranzas del artesano (Craftsman's Writ) de WoW Forever.
-- Desde el 8 de diciembre de 2026 cada una se entrega UNA sola vez por personaje: aquí se ve cuáles te
-- quedan, qué piden, qué dan y dónde se entregan. El objeto, el cliente y el sitio salen de Questie; si
-- ya está hecha lo dice el propio juego (IsQuestFlaggedCompleted), así que cuentan también las de antes
-- de instalar el addon.
local ADDON, ns = ...
local L = ns.L

-- Los ids van seguidos: por rango, y dentro de cada rango por profesión en este orden
local PROFS = { "ALCHEMY", "BLACKSMITHING", "ENGINEERING", "LEATHERWORKING", "TAILORING" }
local TIERS = { "JOURNEYMAN", "EXPERT", "ARTISAN" }
local BLOCKS = {
    { tier = "JOURNEYMAN", first = 94211, each = 9 },   -- (la primera de todas no va seguida: es la 94004)
    { tier = "EXPERT", first = 94256, each = 12 },
    { tier = "ARTISAN", first = 94316, each = 9 },
}
local MOVED = { [94211] = 94004 }
-- Lo que da cada rango (cambios del 8 de diciembre de 2026): reputación y lo máximo de la bolsa, en cobre
local REWARD = {
    JOURNEYMAN = { rep = 175, pouch = 10000, color = "40c040", order = 1 },
    EXPERT = { rep = 225, pouch = 25000, color = "4090ff", order = 2 },
    ARTISAN = { rep = 300, pouch = 60000, color = "c060ff", order = 3 },
}
-- Las que pueden hacer dos profesiones, y la única que pide más de una pieza
local ALSO = { [94265] = "ENGINEERING", [94344] = "TAILORING" }
local COUNT = { [94237] = 200 }
local FACTION = { A = 2586, H = 2587 }   -- Azeroth Commerce Authority / Durotar Supply and Logistics

local ORDER = { TURNIN = 1, ACTIVE = 2, HAVE = 3, OPEN = 4, LEVEL = 5, DONE = 6 }

ns.WRIT_PROFS, ns.WRIT_TIERS, ns.WRIT_REWARD = PROFS, TIERS, REWARD

---------------------------------------------------------------------------
-- La lista
---------------------------------------------------------------------------
local writs, byItem

-- { qid, tier, prof, prof2, rep, pouch, item (lo que piden), count, writItem (la libranza) }
function ns.Writs()
    if writs then return writs end
    if not ns.HasQuestie() then return {} end
    local list, map = {}, {}
    for _, b in ipairs(BLOCKS) do
        for i = 0, b.each * #PROFS - 1 do
            local qid = MOVED[b.first + i] or (b.first + i)
            local rec = ns.Quest(qid)
            if rec then
                local starts = type(rec.startedBy) == "table" and rec.startedBy[3]
                local w = { qid = qid, rec = rec, tier = b.tier, prof = PROFS[math.floor(i / b.each) + 1], prof2 = ALSO[qid],
                    rep = REWARD[b.tier].rep, pouch = REWARD[b.tier].pouch, count = COUNT[qid] or 1,
                    writItem = type(starts) == "table" and starts[1] or nil }
                local obj = ns.QGet(qid, "objectives")
                for _, o in ipairs(type(obj) == "table" and type(obj[3]) == "table" and obj[3] or {}) do
                    if type(o) == "table" and o[1] and o[1] ~= w.writItem then w.item = o[1] end
                end
                list[#list + 1] = w
                if w.writItem then map[w.writItem] = w end
            end
        end
    end
    if #list > 0 then writs, byItem = list, map end
    return list
end

-- La libranza de un objeto (el papel que cae o se compra en la subasta), o nil
function ns.WritByItem(itemId)
    ns.Writs()
    return byItem and byItem[itemId] or nil
end

function ns.WritFaction() return FACTION[ns.FactionLetter()] or FACTION.A end

local turnedIn = {}   -- entregadas en esta sesión: el juego puede tardar un momento en apuntarlas
function ns.WritDone(qid) return turnedIn[qid] or ns.IsCompleted(qid) end

local function ItemCount(id)
    local fn = C_Item and C_Item.GetItemCount or rawget(_G, "GetItemCount")
    if not (fn and id) then return 0 end
    local ok, n = pcall(fn, id, true)   -- (true: también lo del banco)
    return ok and tonumber(n) or 0
end

-- En qué punto está: TURNIN, ACTIVE, HAVE (tienes el papel), OPEN, LEVEL (te falta nivel) o DONE
function ns.WritState(w)
    if ns.IsOnQuest(w.qid) then return ns.QuestReadyToTurnIn(w.qid) and "TURNIN" or "ACTIVE" end
    if ns.WritDone(w.qid) then return "DONE" end
    if (UnitLevel("player") or 1) < (w.rec.requiredLevel or 0) then return "LEVEL" end
    if ItemCount(w.writItem) > 0 then return "HAVE" end
    return "OPEN"
end

local function ZoneOf(areaId)
    local name = ns.ZoneName(areaId)
    if not name and areaId and C_Map and C_Map.GetAreaInfo then
        local ok, n = pcall(C_Map.GetAreaInfo, areaId)
        name = ok and n or nil
    end
    return name or ""
end

-- A quién se entrega: nombre, zona, x, y
function ns.WritPlace(w)
    local pt = ns.QuestPoint(w.qid, "end")
    if not pt then return nil end
    return pt.name or "?", ZoneOf(pt.areaId), pt.x, pt.y
end

local function PlaceText(w)
    local who, zone, x, y = ns.WritPlace(w)
    if not who then return L.WR_NO_PLACE end
    if x and x >= 0 then return ("%s - %s (%.0f, %.0f)"):format(who, zone, x, y) end
    return ("%s - %s"):format(who, zone)
end

local function ProfText(w)
    return L["WR_P_" .. w.prof] .. (w.prof2 and (" / " .. L["WR_P_" .. w.prof2]) or "")
end

-- Resultados con los filtros de la izquierda, y las cuentas de todas (sin filtros)
function ns.WritResults()
    local f = ns.char.writs
    local out, sum = {}, { total = 0, done = 0, repLeft = 0 }
    for _, w in ipairs(ns.Writs()) do
        local state = ns.WritState(w)
        sum.total = sum.total + 1
        if state == "DONE" then sum.done = sum.done + 1 else sum.repLeft = sum.repLeft + w.rep end
        if (f.prof == "ANY" or w.prof == f.prof or w.prof2 == f.prof) and (f.tier == "ANY" or w.tier == f.tier)
            and (f.showDone or state ~= "DONE") then
            local info = w.item and ns.GetItem(w.item)
            local paper = w.writItem and ns.GetItem(w.writItem)
            local items = {}
            if info then items[1] = { info = info } end
            if paper then items[#items + 1] = { info = paper } end
            local _, zone = ns.WritPlace(w)
            local name = info and info.name or (w.rec.name or "?"):gsub("^.-:%s*", "")
            if w.count > 1 then name = w.count .. " x " .. name end
            out[#out + 1] = { qid = w.qid, rec = w.rec, writ = w, state = state, items = items,
                name = name, zoneText = zone or "", have = ItemCount(w.item) }
        end
    end
    table.sort(out, function(a, b)
        if a.state ~= b.state then return ORDER[a.state] < ORDER[b.state] end
        local ta, tb = REWARD[a.writ.tier].order, REWARD[b.writ.tier].order
        if ta ~= tb then return ta < tb end
        if a.zoneText ~= b.zoneText then return a.zoneText < b.zoneText end   -- las de una zona, juntas: un solo viaje
        return a.qid < b.qid
    end)
    return out, sum
end

function ns.WritEntries(results)
    local entries, counts, last = {}, {}, nil
    for _, r in ipairs(results) do counts[r.state] = (counts[r.state] or 0) + 1 end
    for _, r in ipairs(results) do
        if r.state ~= last then
            last = r.state
            entries[#entries + 1] = { header = L["WR_G_" .. r.state]:format(counts[r.state]) }
        end
        entries[#entries + 1] = { result = r }
    end
    return entries
end

-- Lo que pinta la fila: nombre (con la marca de que ya tienes lo que piden) y, a la derecha, rango y reputación
function ns.WritRowText(r)
    local w = r.writ
    local name = r.name
    if r.state == "DONE" then name = "|cff808080" .. name .. "|r"
    elseif r.have >= w.count then name = name .. " |cff33ff33(" .. L.WR_TAG_HAVE .. ")|r" end
    local right = r.state == "DONE" and ("|cff808080%s|r"):format(L.WR_TAG_DONE)
        or ("|cff%s%s|r +%d"):format(REWARD[w.tier].color, L["WR_T_" .. w.tier], w.rep)
    return name, right
end

---------------------------------------------------------------------------
-- Fichas al pasar el ratón
---------------------------------------------------------------------------
function ns.ShowWritTooltip(row)
    local r = row.result
    local w = r and r.writ
    if not w then return end
    local tt = GameTooltip
    tt:SetOwner(row, "ANCHOR_RIGHT")
    tt:AddLine(w.rec.name or r.name, 1, 0.82, 0)
    if r.state == "DONE" then tt:AddLine(L.WR_S_DONE, 0.6, 0.6, 0.6, true)
    elseif r.state == "LEVEL" then tt:AddLine(L.WR_S_LEVEL:format(w.rec.requiredLevel or 0), 1, 0.4, 0.3, true)
    else tt:AddLine(L["WR_S_" .. r.state], 0.2, 1, 0.2, true) end
    tt:AddLine(" ")
    tt:AddDoubleLine(L.WR_TIER, ("|cff%s%s|r"):format(REWARD[w.tier].color, L["WR_T_" .. w.tier]), 0.8, 0.8, 0.8, 1, 1, 1)
    tt:AddDoubleLine(L.WR_PROF, ProfText(w), 0.8, 0.8, 0.8, 1, 1, 1)
    tt:AddDoubleLine(L.WR_ASKS, r.name, 0.8, 0.8, 0.8, 1, 1, 1)
    tt:AddDoubleLine(L.WR_YOU_HAVE, ("%d/%d"):format(r.have, w.count), 0.8, 0.8, 0.8, 1, 1, 1)
    tt:AddDoubleLine(L.ENDS, PlaceText(w), 0.8, 0.8, 0.8, 1, 1, 1)
    tt:AddLine(" ")
    tt:AddLine(L.REWARDS, 1, 0.82, 0)
    local fid = ns.WritFaction()
    tt:AddLine(L.WR_REP:format(w.rep, ns.FactionName(fid)), 0.3, 1, 0.3)
    tt:AddLine(L.WR_POUCH:format(ns.MoneyText(w.pouch)), 1, 1, 1)
    if ns.FactionStanding(fid) == 8 then tt:AddLine(L.WR_EXALTED, 1, 0.6, 0.2, true) end
    if r.state ~= "DONE" then
        tt:AddLine(" ")
        if r.state == "OPEN" or r.state == "LEVEL" then tt:AddLine(L.WR_WHERE, 0.9, 0.9, 0.9, true) end
        tt:AddLine(L.WR_BOE, 1, 0.6, 0.2, true)
    end
    tt:AddLine(L.WR_HINT, 0.7, 0.7, 0.7, true)
    tt:Show()
end

-- Líneas para la ficha del papel en bolsas, banco o subasta: ¿me sirve todavía?
function ns.WritItemLines(itemId)
    local w = ns.WritByItem(itemId)
    if not w then return nil end
    local state = ns.WritState(w)
    if state == "DONE" then return { { L.WR_TT_DONE, 1, 0.3, 0.3 } } end
    local lines = {}
    if state == "LEVEL" then lines[1] = { L.WR_S_LEVEL:format(w.rec.requiredLevel or 0), 1, 0.4, 0.3 }
    elseif state == "TURNIN" or state == "ACTIVE" then lines[1] = { L["WR_S_" .. state], 0.2, 1, 0.2 }
    else lines[1] = { L.WR_TT_OPEN, 0.2, 1, 0.2 } end
    lines[2] = { L.WR_REP:format(w.rep, ns.FactionName(ns.WritFaction())), 1, 1, 1 }
    lines[3] = { L.ENDS .. ": " .. PlaceText(w), 0.8, 0.8, 0.8 }
    return lines
end

---------------------------------------------------------------------------
-- La pestaña en la ventana
---------------------------------------------------------------------------
function ns.RefreshWrits()
    if not ns.UI then return end
    local results, sum = ns.WritResults()
    local status = L.WR_STATUS:format(sum.done, sum.total, sum.repLeft)
    local fid = ns.WritFaction()
    local standing, cur, max = ns.FactionStanding(fid)
    if standing then
        status = status .. ("  ·  %s: %s %d/%d"):format(ns.FactionName(fid), L.STANDINGS[standing] or "?", cur or 0, max or 0)
    end
    if (ns.pendingCount or 0) > 0 then status = status .. "  ·  " .. L.LOADING_ITEMS:format(ns.pendingCount) end
    ns.UI:SetStatus(status)
    ns.UI:SetEntries(ns.WritEntries(results), "WRITS", #results == 0 and (sum.total == 0 and L.WR_NO_DATA or L.WR_EMPTY) or nil)
end

local ev = CreateFrame("Frame")
for _, e in ipairs({ "BAG_UPDATE_DELAYED", "QUEST_LOG_UPDATE", "QUEST_REMOVED", "QUEST_TURNED_IN" }) do pcall(ev.RegisterEvent, ev, e) end
ev:SetScript("OnEvent", function(_, event, qid)
    if event == "QUEST_TURNED_IN" and qid then turnedIn[qid] = true end
    if ns.char and ns.char.tab == "WRITS" then ns.RequestRefresh(0.5) end
end)
