-- Plan de Misiones · misiones por zona para otros módulos: Plan de Oficios («Oficio en Zona») pregunta
-- qué misiones puedes hacer en cada zona y dónde están en el mapa.
local ADDON, ns = ...

-- Mapa de la zona de una misión (su zona o donde está quien la da), con caché
local mapOfArea = {}
local function AreaMap(areaId)
    if not areaId or areaId <= 0 then return nil end
    local m = mapOfArea[areaId]
    if m == nil then
        m = ns.UiMapForArea and ns.UiMapForArea(areaId) or false
        mapOfArea[areaId] = m
    end
    return m or nil
end
local function QuestMap(rec)
    local m = AreaMap(rec.zoneOrSort)
    if m then return m end
    local pt = ns.QuestPoint(rec.id, "start")
    return pt and AreaMap(pt.areaId) or nil
end
ns.QuestMap = QuestMap

-- Las misiones disponibles se buscan en segundo plano (recorre toda la base de Questie) y se guardan un rato.
local cache -- { key, at, quests }
function ns.InvalidateZoneQuests() cache = nil end

-- Llama a done(quests) con { [mapa] = { resultado, ... } }: misiones que puedes coger ya (o llevas) a tu nivel,
-- sin grises y respetando Lore Accurate. Cada resultado: qid, rec, questLevel, reqLevel, onQuest.
-- done(nil) si no hay Questie.
function ns.ZoneQuests(done)
    if not (ns.HasQuestie() and ns.char) then done(nil) return end
    local level = UnitLevel("player") or 1
    local key = ("%d:%s"):format(level, tostring(ns.LoreOn()))
    local now = GetTime and GetTime() or 0
    if cache and cache.key == key and now - cache.at < 30 then done(cache.quests) return end
    local ctx = ns.BuildContext({ level = level })
    ctx.level, ctx.maxLevel = level, level
    ctx.hideGray, ctx.onlyReady = true, true
    local quests = {}
    local ids = ns.AllQuestIds()
    ns.RunJob("zone-quests", function()
        for i = 1, #ids do
            local res = ns.BaseFilter(ids[i], ctx)
            if res and ns.LoreOK(res, ctx) then
                local map = QuestMap(res.rec)
                if map then
                    local t = quests[map]
                    if not t then t = {}; quests[map] = t end
                    t[#t + 1] = res
                end
            end
            if i % 150 == 0 then coroutine.yield() end
        end
    end, function()
        cache = { key = key, at = GetTime and GetTime() or 0, quests = quests }
        done(quests)
    end)
end

-- Dónde dibujar una misión en el mapa: las que llevas, su objetivo (o la entrega); las demás, quien la da.
-- Devuelve map, x, y (0-100) o nil.
function ns.QuestMapPoint(r)
    local pt
    if r.onQuest then
        if ns.QuestReadyToTurnIn and ns.QuestReadyToTurnIn(r.qid) then pt = ns.QuestPoint(r.qid, "end")
        else pt = ns.ObjectivePoint and ns.ObjectivePoint(r.qid) or ns.QuestPoint(r.qid, "end") end
    else
        pt = ns.QuestPoint(r.qid, "start")
    end
    if not pt then return nil end
    return ns.AreaToMap(pt.areaId, pt.x, pt.y)
end

