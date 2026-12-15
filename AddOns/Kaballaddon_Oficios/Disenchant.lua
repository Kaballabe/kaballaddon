-- Plan de Oficios: ¿desencanto o vendo? (para encantadores)
-- Para cada arma o armadura verde, azul o morada de las bolsas compara lo que suele salir al
-- desencantarla (cuánto polvo, esencia o fragmento × su precio en la subasta) con lo que te dan
-- al venderla (subasta o vendedor; lo ligado, solo vendedor). Los precios son los de
-- «¿Vendo o espero?»: tu escaneo, Auctionator, los de la hermandad o los de referencia.
local ADDON, ns = ...

local WEAPON, ARMOR = 2, 4
local MARGIN = 1.15        -- desencantar tiene que ganar por más de un 15% (lo que sale va a suerte)
local AH_CUT = 0.95

-- Verdes por nivel de objeto (Classic): { desde, hasta, polvo, cuánto, esencia, cuánta, fragmento, habilidad }
local BANDS = {
    { 5, 15, 10940, 1.5, 10938, 1.5, nil, 1 },
    { 16, 20, 10940, 2.5, 10939, 1.5, 10978, 1 },
    { 21, 25, 10940, 5, 10998, 1.5, 10978, 25 },
    { 26, 30, 11083, 1.5, 11082, 1.5, 11084, 50 },
    { 31, 35, 11083, 3.5, 11134, 1.5, 11138, 75 },
    { 36, 40, 11137, 1.5, 11135, 1.5, 11139, 100 },
    { 41, 45, 11137, 3.5, 11174, 1.5, 11177, 125 },
    { 46, 50, 11176, 1.5, 11175, 1.5, 11178, 150 },
    { 51, 55, 11176, 3.5, 16202, 1.5, 14343, 175 },
    { 56, 60, 16204, 1.5, 16203, 1.5, 14344, 200 },
    { 61, 65, 16204, 3.5, 16203, 2.5, 14344, 225 },
}
-- Morados: { desde, hasta, qué sale, cuánto }
local EPICS = {
    { 40, 45, 11177, 3 }, { 46, 50, 11178, 3 }, { 51, 55, 14343, 3 },
    { 56, 60, 20725, 1 }, { 61, 100, 20725, 1.5 },
}

local function Band(ilvl)
    for _, b in ipairs(BANDS) do
        if ilvl >= b[1] and ilvl <= b[2] then return b end
    end
    if ilvl > 65 then return BANDS[#BANDS] end
    return nil
end

-- Lo que suele salir: { { id, cuánto de media }, ... } y la habilidad que hace falta
function ns.DEYield(classID, quality, ilvl)
    if (classID ~= WEAPON and classID ~= ARMOR) or not ilvl then return nil end
    local b = Band(ilvl)
    if quality == 2 then
        if not b then return nil end
        local dust, ess, shard = 0.75, 0.20, 0.05
        if not b[7] then dust, ess, shard = 0.80, 0.20, 0 end
        if classID == WEAPON then dust, ess = ess, dust end   -- las armas dan sobre todo esencia
        local out = { { b[3], dust * b[4] }, { b[5], ess * b[6] } }
        if b[7] then out[3] = { b[7], shard } end
        return out, b[8]
    elseif quality == 3 then
        if not b then return nil end
        return { { b[7] or 10978, 1 } }, b[8]
    elseif quality == 4 then
        for _, e in ipairs(EPICS) do
            if ilvl >= e[1] and ilvl <= e[2] then return { { e[3], e[4] } }, (b and b[8]) or 225 end
        end
    end
    return nil
end

-- Lo que vale desencantarlo (vendiendo lo que sale en la subasta, sin el 5%)
function ns.DEValue(yield)
    local total, priced = 0, false
    for _, y in ipairs(yield or {}) do
        local p = ns.Price(y[1])
        if p then total = total + p * y[2]; priced = true end
    end
    if not priced then return nil end
    return math.floor(total * AH_CUT)
end

local function ItemInfo(link)
    local get = (C_Item and C_Item.GetItemInfo) or rawget(_G, "GetItemInfo")
    if not get then return nil end
    local ok, name, _, quality, ilvl, _, _, _, _, _, _, sell, classID = pcall(get, link)
    if not ok or not name then return nil end
    local detailed = (C_Item and C_Item.GetDetailedItemLevelInfo) or rawget(_G, "GetDetailedItemLevelInfo")
    if detailed then
        local ok2, d = pcall(detailed, link)
        if ok2 and type(d) == "number" and d > 0 then ilvl = d end
    end
    return { name = name, quality = quality, ilvl = ilvl, sell = sell, classID = classID }
end

function ns.IsEnchanter()
    return ns.profs and ns.profs[333] and true or false
end

-- Lo que el plan de Encantamiento te pide ahora (lo guarda ns.DEBagLine)
ns.deNeed = {}

-- El consejo para una pieza: nil si no es para desencantar o no hay precios.
-- { code = "de" | "sell" | "skill", label, color, de, sell, sellSrc, req, need }
function ns.DECheck(link, bound, id)
    if not (link and ns.IsEnchanter()) then return nil end
    local info = ItemInfo(link)
    if not info or not info.quality or info.quality < 2 or info.quality > 4 then return nil end
    local yield, req = ns.DEYield(info.classID, info.quality, info.ilvl)
    if not yield then return nil end
    local de = ns.DEValue(yield)
    if not de or de <= 0 then return nil end
    local ci = rawget(_G, "C_Item")
    local instant = (type(ci) == "table" and ci.GetItemInfoInstant) or rawget(_G, "GetItemInfoInstant")
    id = id or (instant and instant(link))
    local sell, src
    if bound then
        sell, src = info.sell or (id and ns.VendorSell(id)) or 0, "vendedor"
    else
        if id then sell, src = ns.SellValue(id) end
        sell = sell or info.sell or 0
        src = src or "vendedor"
    end
    local r = { de = de, sell = sell, sellSrc = src, req = req, bound = bound, yield = yield }
    for _, y in ipairs(yield) do
        if ns.deNeed[y[1]] and y[2] >= 0.5 then r.need = y[1] end
    end
    -- si lo que sale te hace falta para subir, vale lo que te costaría comprarlo (sin margen)
    local needWins = false
    if r.need then
        local buy = 0
        for _, y in ipairs(yield) do
            local p = (ns.BuyCost and ns.BuyCost(y[1])) or ns.Price(y[1])
            if p then buy = buy + p * y[2] end
        end
        needWins = buy >= sell
    end
    local skill = ns.profs[333].rank or 0
    if skill < (req or 1) then
        r.code, r.label, r.color = "skill", (ns.L("Necesitas %d en Encantamiento")):format(req), "ff9040"
    elseif needWins or sell <= 0 or de >= sell * MARGIN then
        r.code, r.label, r.color = "de", ns.L("DESENCANTA"), "c080ff"
    else
        r.code, r.label, r.color = "sell", bound and ns.L("Véndelo al vendedor") or ns.L("Véndelo"), "40ff40"
    end
    r.detail = (ns.L("Desencantar: ~%s · Vender: %s (%s)")):format(ns.Money(de), ns.Money(sell),
        src == "subasta" and ns.L("subasta") or ns.L("vendedor"))
    if r.need and r.code == "de" then
        r.detail = r.detail .. "\n" .. (ns.L("Te da %s, que necesitas para subir.")):format(ns.ItemName(r.need))
    end
    return r
end

-- Las piezas de las bolsas con consejo: { { bag, slot, id, link, check }, ... }
function ns.DEBagItems()
    local out = {}
    if not ns.IsEnchanter() then return out end
    local numSlots = (C_Container and C_Container.GetContainerNumSlots) or rawget(_G, "GetContainerNumSlots")
    local getLink = (C_Container and C_Container.GetContainerItemLink) or rawget(_G, "GetContainerItemLink")
    local getID = (C_Container and C_Container.GetContainerItemID) or rawget(_G, "GetContainerItemID")
    if not (numSlots and getLink) then return out end
    for _, bag in ipairs(ns.BagList()) do
        for slot = 1, (numSlots(bag) or 0) do
            local link = getLink(bag, slot)
            if link then
                local id = getID and getID(bag, slot)
                local bound = ns.SlotBound and ns.SlotBound(bag, slot) or false
                local c = ns.DECheck(link, bound, id)
                if c then out[#out + 1] = { bag = bag, slot = slot, id = id, link = link, check = c } end
            end
        end
    end
    return out
end

-- Las que conviene desencantar, por objeto: { [id] = check } (para no aconsejar venderlas)
function ns.DESet()
    local set = {}
    for _, it in ipairs(ns.DEBagItems()) do
        if it.id and it.check.code == "de" then set[it.id] = it.check end
    end
    return set
end

-- Línea de la tarjeta de Encantamiento: qué hacer con lo que llevas
function ns.DEBagLine(e, need)
    ns.deNeed = need or {}
    local items = ns.DEBagItems()
    if #items == 0 then return end
    local nDE, vDE, nSell, nSkill = 0, 0, 0, 0
    for _, it in ipairs(items) do
        local c = it.check
        if c.code == "de" then nDE, vDE = nDE + 1, vDE + c.de
        elseif c.code == "skill" then nSkill = nSkill + 1
        else nSell = nSell + 1 end
    end
    local parts = {}
    if nDE > 0 then parts[#parts + 1] = (ns.L("|cffc080ff%d para desencantar|r (~%s)")):format(nDE, ns.Money(vDE)) end
    if nSell > 0 then parts[#parts + 1] = (ns.L("%d mejor venderlas")):format(nSell) end
    if nSkill > 0 then parts[#parts + 1] = (ns.L("%d piden más habilidad")):format(nSkill) end
    e.lines[#e.lines + 1] = ns.L("En tus bolsas: ") .. table.concat(parts, ", ") .. "."
    e.deCount = nDE
end

-- Al pasar el ratón por una pieza de las bolsas
local function AddTip(tip, bag, slot)
    if not (tip and tip.AddLine and ns.IsEnchanter()) then return end
    local getLink = (C_Container and C_Container.GetContainerItemLink) or rawget(_G, "GetContainerItemLink")
    local link = getLink and getLink(bag, slot)
    if not link then return end
    local getID = (C_Container and C_Container.GetContainerItemID) or rawget(_G, "GetContainerItemID")
    local c = ns.DECheck(link, ns.SlotBound and ns.SlotBound(bag, slot) or false, getID and getID(bag, slot))
    if not c then return end
    tip:AddLine((ns.PlanIconMarkup and ns.PlanIconMarkup(14) or ("|T" .. ns.ICON .. ":0|t")) .. " |cffd4a017" .. ns.L("Plan de Oficios") .. ":|r |cff" .. c.color .. c.label .. "|r")
    for line in c.detail:gmatch("[^\n]+") do tip:AddLine(line, 0.8, 0.8, 0.8) end
    tip:Show()
end

local hooked = false
function ns.HookDETooltip()
    if hooked or not GameTooltip then return end
    hooked = true
    if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
        TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tip)
            if tip ~= GameTooltip then return end
            local info = tip.info or tip.processingInfo
            if info and info.getterName == "GetBagItem" and info.getterArgs then
                ns.Safe("desencantar (ratón)", AddTip, tip, info.getterArgs[1], info.getterArgs[2])
            end
        end)
    elseif hooksecurefunc then
        hooksecurefunc(GameTooltip, "SetBagItem", function(tip, bag, slot)
            ns.Safe("desencantar (ratón)", AddTip, tip, bag, slot)
        end)
    end
end

ns.Safe("desencantar (ratón)", ns.HookDETooltip)
