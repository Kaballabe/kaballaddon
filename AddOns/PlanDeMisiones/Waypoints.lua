local ADDON, ns = ...
local L = ns.L

local function PickSpawn(spawns, preferZone)
    if type(spawns) ~= "table" then return nil end
    local zone
    if preferZone and preferZone > 0 and type(spawns[preferZone]) == "table" and spawns[preferZone][1] then
        zone = preferZone
    else
        for z, list in pairs(spawns) do
            if type(list) == "table" and list[1] then zone = z break end
        end
    end
    if not zone then return nil end
    local s = spawns[zone][1]
    return { areaId = zone, x = s[1], y = s[2] }
end

local function NpcPoint(npcId, prefer)
    local pt = PickSpawn(ns.NGet(npcId, "spawns"), prefer)
    if pt then pt.name = ns.NGet(npcId, "name") end
    return pt
end

local function ObjectPoint(objId, prefer)
    local pt = PickSpawn(ns.OGet(objId, "spawns"), prefer)
    if pt then pt.name = ns.OGet(objId, "name") end
    return pt
end

-- First creature or object of a startedBy / finishedBy list with a known place
local function GiverPoint(givers, prefer)
    if type(givers) ~= "table" then return nil end
    for _, npcId in ipairs(givers[1] or {}) do
        local pt = NpcPoint(npcId, prefer)
        if pt then return pt end
    end
    for _, objId in ipairs(givers[2] or {}) do
        local pt = ObjectPoint(objId, prefer)
        if pt then return pt end
    end
    return nil
end

---------------------------------------------------------------------------
-- De dónde sale un objeto (para las misiones que empiezan con uno): quién lo suelta o lo vende, qué cofre
-- o cosa del suelo lo tiene, qué misión lo da, o dentro de qué otro objeto viene.
---------------------------------------------------------------------------
local WORLD_DROP = 15   -- si lo sueltan más bichos que estos, no tiene un sitio propio
local KIND_SCORE = { VENDOR = 300, OBJECT = 200, REWARD = 100, DROP = 0, CONTAINER = -500 }
local sourceCache, sourceLevel = {}, nil

local function CollectSources(itemId, prefer, level, out, via, seen)
    if seen[itemId] then return end
    seen[itemId] = true
    local letter = ns.FactionLetter()
    local function Add(kind, id, name, pt, bonus)
        local s = { kind = kind, id = id, name = name or "?", point = pt, via = via }
        s.score = KIND_SCORE[kind] + (bonus or 0) + (not pt and -1000 or (pt.x < 0 and -150 or 0))   -- mejor los que tienen coordenadas
            + ((pt and prefer and pt.areaId == prefer) and 10 or 0)
        out[#out + 1] = s
        return s
    end
    -- ¿Es amigo de tu facción? nil si no lo es de ninguna
    local function Friendly(npcId)
        local f = ns.NGet(npcId, "friendlyToFaction")
        if type(f) ~= "string" or f == "" then return nil end
        return f:find(letter, 1, true) and true or false
    end
    for _, npcId in ipairs(ns.IGet(itemId, "vendors") or {}) do
        Add("VENDOR", npcId, ns.NGet(npcId, "name"), NpcPoint(npcId, prefer), Friendly(npcId) == false and -2000 or 0)
    end
    for _, objId in ipairs(ns.IGet(itemId, "objectDrops") or {}) do
        Add("OBJECT", objId, ns.OGet(objId, "name"), ObjectPoint(objId, prefer))
    end
    for _, qid in ipairs(ns.IGet(itemId, "questRewards") or {}) do
        local rec = ns.Quest(qid)
        if rec then Add("REWARD", qid, rec.name, GiverPoint(rec.startedBy, rec.zoneOrSort)) end
    end
    for _, npcId in ipairs(ns.IGet(itemId, "npcDrops") or {}) do
        local lo = ns.NGet(npcId, "minLevel") or 0
        local hi = ns.NGet(npcId, "maxLevel") or lo
        local chance = ns.DropChance(itemId, npcId)
        local bonus = math.min(chance or 0, 100) - math.max(0, lo - level) * 3
        if Friendly(npcId) then bonus = bonus - 2000 end
        local s = Add("DROP", npcId, ns.NGet(npcId, "name"), NpcPoint(npcId, prefer), bonus)
        s.min, s.max, s.chance = lo, hi, chance
    end
    for _, box in ipairs(ns.IGet(itemId, "itemDrops") or {}) do
        local before = #out
        CollectSources(box, prefer, level, out, via or box, seen)
        if #out == before and not via then Add("CONTAINER", box, ns.IGet(box, "name")) end
    end
end

-- Lista de sitios de donde sale, el mejor primero (sin repetir nombre y zona). many = cuántos bichos lo
-- sueltan si es un botín suelto por el mundo; nil si tiene su sitio.
function ns.ItemSources(itemId, prefer)
    local level = UnitLevel("player") or 1
    if sourceLevel ~= level then sourceCache, sourceLevel = {}, level end
    local c = sourceCache[itemId]
    if c then return c, c.many end
    local all = {}
    CollectSources(itemId, prefer, level, all, nil, {})
    table.sort(all, function(a, b)
        if a.score ~= b.score then return a.score > b.score end
        return a.id < b.id
    end)
    c = {}
    local seen, drops = {}, 0
    for _, s in ipairs(all) do
        local key = s.kind .. ":" .. s.name .. ":" .. tostring(s.point and s.point.areaId)
        if not seen[key] then
            seen[key] = true
            c[#c + 1] = s
            if s.kind == "DROP" then drops = drops + 1 end
        end
    end
    if drops > WORLD_DROP and c[1].kind == "DROP" then c.many = drops end
    sourceCache[itemId] = c
    return c, c.many
end

-- "Lo suelta: Fulano (10-12) - Páramos de Poniente (44, 70) - 5%"
function ns.ItemSourceText(s)
    local text = L["SRC_" .. s.kind]:format(s.name)
    if s.kind == "DROP" and s.max and s.max > 0 then
        text = text .. " (" .. (s.min ~= s.max and ("%d-%d"):format(s.min, s.max) or tostring(s.max)) .. ")"
    end
    local pt = s.point
    if pt then
        local zone = ns.ZoneName(pt.areaId)
        if zone then text = text .. " - " .. zone end
        if pt.x and pt.x >= 0 then text = text .. (" (%.0f, %.0f)"):format(pt.x, pt.y) end
    end
    if s.chance then text = text .. (s.chance < 1 and " - %.1f%%" or " - %.0f%%"):format(s.chance) end
    if s.via then text = text .. " - " .. L.SRC_INSIDE:format(ns.IGet(s.via, "name") or "?") end
    return text
end

local function HasItem(itemId)
    local count = (C_Item and C_Item.GetItemCount) or rawget(_G, "GetItemCount")
    if not count then return false end
    local ok, n = pcall(count, itemId)
    return ok and type(n) == "number" and n > 0
end

-- Líneas de texto de dónde sale el objeto (max = cuántos sitios como mucho)
function ns.ItemSourceLines(itemId, prefer, max)
    if HasItem(itemId) then return { L.SRC_HAVE } end
    local list, many = ns.ItemSources(itemId, prefer)
    if #list == 0 then
        return { (ns.WritItemLines and ns.WritItemLines(itemId)) and L.SRC_WRIT or L.SRC_UNKNOWN }
    end
    local out = {}
    if many then out[1] = L.SRC_MANY:format(many) end
    local n = math.min(max or 3, #list)
    for i = 1, n do out[#out + 1] = ns.ItemSourceText(list[i]) end
    if #list > n and not many then out[#out + 1] = L.SRC_MORE:format(#list - n) end
    return out
end

-- Where to go for a quest. which = "start" | "end".
-- Returns point {areaId, x, y, name} or nil, startItemId. If the quest starts with an item, the point is where
-- the item comes from (nil if nobody knows or if it drops all over the world).
function ns.QuestPoint(qid, which)
    local rec = ns.Quest(qid)
    if not rec then return nil end
    if which == "end" then return GiverPoint(rec.finishedBy, rec.zoneOrSort) end
    local pt = GiverPoint(rec.startedBy, rec.zoneOrSort)
    if pt then return pt end
    local items = type(rec.startedBy) == "table" and rec.startedBy[3]
    local item = type(items) == "table" and items[1]
    if not item then return nil end
    local list, many = ns.ItemSources(item, rec.zoneOrSort)
    return not many and list[1] and list[1].point or nil, item
end

local function UiMapForArea(areaId)
    local zoneDB = ns.Module("ZoneDB")
    if not zoneDB or not areaId then return nil end
    local ok, map = pcall(zoneDB.GetUiMapIdByAreaId, zoneDB, areaId)
    if ok and map then return map end
    return nil
end
ns.UiMapForArea = UiMapForArea

-- AreaId + coords (0-100) -> uiMapId + coords. Dungeons map to their entrance.
function ns.AreaToMap(areaId, x, y)
    local map = UiMapForArea(areaId)
    if map and x and x >= 0 then return map, x, y end
    local zoneDB = ns.Module("ZoneDB")
    if zoneDB and zoneDB.GetDungeonLocation then
        local ok, loc = pcall(zoneDB.GetDungeonLocation, zoneDB, areaId)
        if ok and type(loc) == "table" then
            local e = (type(loc[1]) == "table") and loc[1] or loc
            local zone, dx, dy = e[1], e[2], e[3]
            local m = UiMapForArea(zone)
            if m and dx then return m, dx, dy end
        end
    end
    return nil
end

function ns.ZoneName(areaId)
    if not areaId or areaId <= 0 then return nil end
    local map = UiMapForArea(areaId)
    if map and C_Map and C_Map.GetMapInfo then
        local info = C_Map.GetMapInfo(map)
        if info and info.name then return info.name end
    end
    local zoneDB = ns.Module("ZoneDB")
    if zoneDB and zoneDB.GetLocalizedDungeonName then
        local ok, name = pcall(zoneDB.GetLocalizedDungeonName, zoneDB, areaId)
        if ok and name then return name end
    end
    return nil
end

-- Zone label for a quest: its zone, or where its giver stands.
function ns.QuestZoneName(rec)
    if rec.zoneOrSort and rec.zoneOrSort > 0 then
        local name = ns.ZoneName(rec.zoneOrSort)
        if name then return name end
    end
    local pt = ns.QuestPoint(rec.id, "start")
    return pt and ns.ZoneName(pt.areaId) or ""
end

-- ¿Deja el juego poner su chincheta en este mapa? (en continentes y mazmorras, no siempre)
local function CanPin(map)
    if not (C_Map and C_Map.CanSetUserWaypointOnMap) then return true end
    local ok, res = pcall(C_Map.CanSetUserWaypointOnMap, map)
    return ok and res and true or false
end

-- Si el mapa de la misión no admite chincheta, busca el mapa de encima que sí (la zona de una cueva,
-- el continente...) y pasa las coordenadas a ese mapa. Devuelve map, x, y (0-100) o nil.
local function PinPoint(map, x, y)
    if CanPin(map) then return map, x, y end
    if not (C_Map and C_Map.GetWorldPosFromMapPos and C_Map.GetMapPosFromWorldPos and C_Map.GetMapInfo and CreateVector2D) then
        return nil
    end
    local ok, continent, world = pcall(C_Map.GetWorldPosFromMapPos, map, CreateVector2D(x / 100, y / 100))
    if not (ok and continent and world) then return nil end
    local okI, info = pcall(C_Map.GetMapInfo, map)
    local up = okI and info and info.parentMapID
    for _ = 1, 6 do
        if not up or up == 0 then break end
        if CanPin(up) then
            local okP, _, pos = pcall(C_Map.GetMapPosFromWorldPos, continent, world, up)
            if okP and pos then
                local px, py = pos:GetXY()
                if px and py and px >= 0 and px <= 1 and py >= 0 and py <= 1 then return up, px * 100, py * 100 end
            end
        end
        local okU, upInfo = pcall(C_Map.GetMapInfo, up)
        up = okU and upInfo and upInfo.parentMapID
    end
    return nil
end

-- Abre el mapa del mundo donde está la chincheta (fuera de combate; si ya está abierto, solo cambia de mapa)
-- Se le pide al juego con C_Map.OpenWorldMap, que lo abre él mismo: llamar a OpenWorldMap() o a
-- WorldMapFrame:SetMapID() desde el addon podía acabar bloqueando el uso de objetos de las bolsas.
local function ShowMap(map)
    if not map or (InCombatLockdown and InCombatLockdown()) then return end
    if C_Map and C_Map.OpenWorldMap then
        pcall(C_Map.OpenWorldMap, map)
        return
    end
    local f = rawget(_G, "WorldMapFrame")
    if not f then return end
    if f:IsShown() then
        if f.SetMapID then pcall(f.SetMapID, f, map) end
    elseif OpenWorldMap then
        pcall(OpenWorldMap, map)
    end
end
ns.ShowMap = ShowMap

-- Con TomTom: su flecha, como siempre. Sin TomTom: la chincheta del mapa del juego, seguida en el
-- minimapa, y el mapa abierto en el sitio para que se vea dónde es.
local warnedNoTomTom = false
function ns.SetWaypoint(map, x, y, title, noMap)
    local tomtom = rawget(_G, "TomTom")
    if tomtom and tomtom.AddWaypoint then
        local ok = pcall(tomtom.AddWaypoint, tomtom, map, x / 100, y / 100, {
            title = title, persistent = false, minimap = true, world = true, crazy = true, from = "PlanDeMisiones",
        })
        if ok then
            ns.Print(L.WAYPOINT_SET:format(("%s (%.1f, %.1f)"):format(title, x, y)))
            return true
        end
    end
    if C_Map and C_Map.SetUserWaypoint and UiMapPoint then
        local pmap, px, py = PinPoint(map, x, y)
        local ok = pmap and pcall(C_Map.SetUserWaypoint, UiMapPoint.CreateFromCoordinates(pmap, px / 100, py / 100))
        if ok then
            if C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint then
                pcall(C_SuperTrack.SetSuperTrackedUserWaypoint, true)
            end
            if not warnedNoTomTom then
                warnedNoTomTom = true
                ns.Print(L.NO_TOMTOM)
            end
            ns.Print(L.WAYPOINT_SET:format(("%s (%.1f, %.1f)"):format(title, x, y)))
            if not noMap then ShowMap(pmap) end
            return true
        end
    end
    ns.Print(L.WAYPOINT_FAIL:format(("%s (%.1f, %.1f)"):format(title, x, y)))
    return false
end

---------------------------------------------------------------------------
-- Next step of a quest (or of its chain): pick it up, do its objectives or turn it in
---------------------------------------------------------------------------
-- Objectives of a quest in your log: { {text=, finished=}, ... } or nil if it isn't in the log.
local function LogObjectives(qid)
    if C_QuestLog and C_QuestLog.GetQuestObjectives then
        local ok, list = pcall(C_QuestLog.GetQuestObjectives, qid)
        if ok and type(list) == "table" and #list > 0 then return list end
    end
    local getIndex = rawget(_G, "GetQuestLogIndexByID")
    local idx = getIndex and getIndex(qid)
    if not idx or idx <= 0 then return nil end
    local out = {}
    local n = (GetNumQuestLeaderBoards and GetNumQuestLeaderBoards(idx)) or 0
    for i = 1, n do
        local text, kind, finished = GetQuestLogLeaderBoard(i, idx)
        out[#out + 1] = { text = text, type = kind, finished = finished and true or false }
    end
    return out
end

-- In your log with every objective done (ready to turn in)?
function ns.QuestReadyToTurnIn(qid)
    if C_QuestLog and C_QuestLog.IsComplete then
        local ok, v = pcall(C_QuestLog.IsComplete, qid)
        if ok and v ~= nil then return v and true or false end
    end
    local getIndex = rawget(_G, "GetQuestLogIndexByID")
    local idx = getIndex and getIndex(qid)
    if idx and idx > 0 and GetQuestLogTitle then
        local ok, _, _, _, _, _, isComplete = pcall(GetQuestLogTitle, idx)
        if ok and isComplete ~= nil then return isComplete == 1 or isComplete == true end
    end
    local list = LogObjectives(qid)
    if not list then return false end
    for _, o in ipairs(list) do if not o.finished then return false end end
    return true
end

-- Is the objective that mentions this name already done in the log? (nil = can't tell)
local function ObjectiveDone(logList, name)
    if not (logList and name) then return nil end
    local low = name:lower()
    for _, o in ipairs(logList) do
        if type(o.text) == "string" and o.text:lower():find(low, 1, true) then return o.finished and true or false end
    end
    return nil
end

-- Where to do the first objective still pending (from Questie: creatures, objects, items, kill credit).
-- Returns point {areaId, x, y, name} or nil.
function ns.ObjectivePoint(qid)
    local rec = ns.Quest(qid)
    local obj = rec and ns.QGet(qid, "objectives")
    if type(obj) ~= "table" then return nil end
    local prefer = rec.zoneOrSort
    local logList = LogObjectives(qid)
    local candidates = {}
    for _, o in ipairs(type(obj[1]) == "table" and obj[1] or {}) do           -- creatures
        local id = type(o) == "table" and o[1]
        if id then candidates[#candidates + 1] = { name = ns.NGet(id, "name"), point = function() return NpcPoint(id, prefer) end } end
    end
    for _, o in ipairs(type(obj[2]) == "table" and obj[2] or {}) do           -- objects
        local id = type(o) == "table" and o[1]
        if id then candidates[#candidates + 1] = { name = ns.OGet(id, "name"), point = function() return ObjectPoint(id, prefer) end } end
    end
    for _, o in ipairs(type(obj[3]) == "table" and obj[3] or {}) do           -- items: who drops them / where they lie
        local id = type(o) == "table" and o[1]
        if id then
            candidates[#candidates + 1] = { name = ns.IGet(id, "name"), point = function()
                for _, npc in ipairs(ns.IGet(id, "npcDrops") or {}) do
                    local pt = NpcPoint(npc, prefer)
                    if pt then return pt end
                end
                for _, o2 in ipairs(ns.IGet(id, "objectDrops") or {}) do
                    local pt = ObjectPoint(o2, prefer)
                    if pt then return pt end
                end
            end }
        end
    end
    for _, o in ipairs(type(obj[5]) == "table" and obj[5] or {}) do           -- kill credit: { {npcIds}, baseNpc, text }
        local ids = type(o) == "table" and o[1]
        if type(ids) == "table" then
            candidates[#candidates + 1] = { name = o[3] or (o[2] and ns.NGet(o[2], "name")), point = function()
                for _, id in ipairs(ids) do
                    local pt = NpcPoint(id, prefer)
                    if pt then return pt end
                end
            end }
        end
    end
    -- the first one not done yet; if the log can't tell, the first one with a known place
    for pass = 1, 2 do
        for _, c in ipairs(candidates) do
            local done = ObjectiveDone(logList, c.name)
            if (pass == 1 and done == false) or (pass == 2 and done ~= true) then
                local pt = c.point()
                if pt then return pt end
            end
        end
    end
    return nil
end

-- The step to do now for a quest from the list (it may be several quests into its chain):
-- { qid, rec, index, total, action = "PICKUP" | "OBJECTIVE" | "TURNIN" }
function ns.NextStep(qid)
    local chain = ns.QuestChain and ns.QuestChain(qid) or {}
    if #chain == 0 then
        local rec = ns.Quest(qid)
        if not rec then return nil end
        chain = { { qid = qid, rec = rec, done = ns.IsCompleted(qid), onQuest = ns.IsOnQuest(qid) } }
    end
    for i, s in ipairs(chain) do
        if ns.StepPending(s) then
            local action = "PICKUP"
            if s.onQuest then action = ns.QuestReadyToTurnIn(s.qid) and "TURNIN" or "OBJECTIVE" end
            return { qid = s.qid, rec = s.rec, index = i, total = #chain, action = action }
        end
    end
    return nil
end

local function StepLevel(rec)
    return (rec.questLevel and rec.questLevel > 0) and rec.questLevel or (rec.requiredLevel or 0)
end

-- One line for tooltips and chat: "Step 12/15: pick up [29] The Lost Ingots"
function ns.NextStepText(step)
    if not step then return nil end
    local key = (step.action == "TURNIN" and L.NEXT_TURNIN) or (step.action == "OBJECTIVE" and L.NEXT_OBJECTIVE) or L.NEXT_PICKUP
    local body = key:format(StepLevel(step.rec), step.rec.name or "?")
    if step.total > 1 then return L.NEXT_STEP_OF:format(step.index, step.total) .. " " .. body end
    return body
end

-- Arrow to a point of a quest; returns true if it was set.
local function GoToPoint(rec, pt, label)
    local title = (label and (label .. " ") or "") .. rec.name .. (pt.name and (" - " .. pt.name) or "")
    local map, x, y = ns.AreaToMap(pt.areaId, pt.x, pt.y)
    if not map then
        local zone = ns.ZoneName(pt.areaId) or ("#" .. tostring(pt.areaId))
        ns.Print(L.WAYPOINT_FAIL:format(("%s, %s (%.1f, %.1f)"):format(title, zone, pt.x or 0, pt.y or 0)))
        return false
    end
    return ns.SetWaypoint(map, x, y, title)
end

-- Misión que empieza con un objeto: dice en el chat de dónde sale y pone la flecha al mejor sitio.
local function GoToStartItem(rec, itemId, label)
    ns.Print(rec.name .. ": " .. L.STARTED_BY_ITEM:format(ns.ItemLinkOrName(ns.GetItem(itemId))))
    for _, line in ipairs(ns.ItemSourceLines(itemId, rec.zoneOrSort, 3)) do ns.Print(line) end
    if HasItem(itemId) then return false end
    local best = ns.ItemSources(itemId, rec.zoneOrSort)[1]
    if best and best.point then return GoToPoint(rec, best.point, label) end
    return false
end

-- Click on a quest: arrow to whatever comes next (pick up the step, do it, or turn it in).
function ns.GoToNext(qid)
    local step = ns.NextStep(qid)
    if not step then return ns.GoTo(qid, "end", true) end
    local label = step.total > 1 and ("%d/%d"):format(step.index, step.total) or nil
    ns.Print(ns.NextStepText(step))
    if step.action == "PICKUP" then
        local pt, startItem = ns.QuestPoint(step.qid, "start")
        if startItem then return GoToStartItem(step.rec, startItem, label) end
        if pt then return GoToPoint(step.rec, pt, label) end
        ns.Print(L.NO_LOCATION:format(step.rec.name))
        return false
    end
    if step.action == "OBJECTIVE" then
        local pt = ns.ObjectivePoint(step.qid)
        if pt then return GoToPoint(step.rec, pt, label) end
        ns.Print(L.NEXT_NO_OBJECTIVE)
    end
    local pt = ns.QuestPoint(step.qid, "end")
    if pt then return GoToPoint(step.rec, pt, label) end
    ns.Print(L.NO_LOCATION:format(step.rec.name))
    return false
end

-- which = "start": the next step (see GoToNext). "end": where this quest is turned in.
function ns.GoTo(qid, which, direct)
    if which ~= "end" and not direct then return ns.GoToNext(qid) end
    local rec = ns.Quest(qid)
    if not rec then return end
    local pt, startItem = ns.QuestPoint(qid, which)
    if startItem then GoToStartItem(rec, startItem) return end
    if not pt then
        ns.Print(L.NO_LOCATION:format(rec.name))
        return
    end
    local title = rec.name .. (pt.name and (" - " .. pt.name) or "")
    local map, x, y = ns.AreaToMap(pt.areaId, pt.x, pt.y)
    if not map then
        local zone = ns.ZoneName(pt.areaId) or ("#" .. tostring(pt.areaId))
        ns.Print(L.WAYPOINT_FAIL:format(("%s, %s (%.1f, %.1f)"):format(title, zone, pt.x or 0, pt.y or 0)))
        return
    end
    ns.SetWaypoint(map, x, y, title)
end
