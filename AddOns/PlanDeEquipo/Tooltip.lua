local ADDON = ...
local ns = PlanDeMisiones
local E = ns.Equipo
local D = ns.Data

---------------------------------------------------------------------------
-- Al pasar el ratón por una pieza que te puedes poner (bolsas, botín, vendedor, recompensas de misión,
-- enlaces del chat): abajo del todo, "Plan de Equipo: +12%", cuánto mejora o empeora lo que llevas en ese
-- hueco según los puntos de Plan de Misiones (los mismos que "puntos X · equipado Y"). No en lo que llevas
-- puesto ni en la ventana de Plan de Equipo (ya lo dicen).
---------------------------------------------------------------------------
local COLOR = { up = "40ff40", same = "ff9933", down = "ff4040" }

local function ItemId(link)
    return link and tonumber(link:match("item:(%d+)"))
end

local function PlayerClass() return select(2, UnitClass("player")) end

-- Lo que llevas en el hueco con el que se compara: el peor de los dos anillos; con un arma a dos manos
-- solo la mano derecha. nil si ese hueco no cuenta (abalorios, mano izquierda con arma a dos manos).
local function SlotEntryFor(equipLoc)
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

local function IsEquipped(link)
    local id = ItemId(link)
    if not id then return false end
    for _, s in ipairs(E.SLOTS) do
        if ItemId(GetInventoryItemLink("player", s.inv)) == id then return true end
    end
    return false
end

-- Compara con los mismos puntos que Plan de Misiones ("puntos X · equipado Y"): stats de la pieza por lo
-- que vale cada una para tu clase y rol, contra lo que llevas en ese hueco (el peor de los dos anillos...).
-- kind ("up" | "same" | "down"), diferencia en %, hueco, nivel que pide. nil si no se puede comparar.
function E.CompareLink(link)
    local id = ItemId(link)
    if not id or not ns.GetItem or not ns.Score or not ns.EquippedScore then return nil end
    local ok, info = pcall(ns.GetItem, id)
    if not ok or not info then return nil end
    local loc = info.equipLoc
    if not loc or loc == "" or not (D.INV_SLOTS and D.INV_SLOTS[loc]) then return nil end
    local level = UnitLevel("player") or 1
    local classFile = PlayerClass()
    if not ns.CanUse(classFile, info, level, "ANY") then return nil end
    E.Evaluate() -- 15 huecos: barato, y así sabemos qué huecos no cuentan (abalorios bajos, mano izquierda con 2 manos)
    local e = SlotEntryFor(loc)
    if not e then return nil end
    local selected = E.Stats(classFile)
    local score = ns.Score(ns.ReadStats(link) or info.stats, classFile, selected)
    if not score then return nil end
    local equipped = ns.EquippedScore(loc, classFile, selected) or 0
    local kind = (score > equipped and "up") or (score < equipped and "down") or "same"
    local diff
    if equipped > 0 then diff = math.floor((score / equipped - 1) * 100 + 0.5)
    elseif score > 0 then diff = 100
    else diff = 0 end
    return kind, diff, e, info.reqLevel
end

local function DiffText(kind, d)
    if kind == "up" then d = math.max(1, d) elseif kind == "down" then d = math.min(-1, d) end
    return ("|cff%s%+d%%|r"):format(COLOR[kind], d)
end

---------------------------------------------------------------------------
-- Información del objeto al pasar el ratón
---------------------------------------------------------------------------
local function InOurWindow(owner)
    local main = rawget(_G, "PlanDeEquipoFrame")
    local f = owner
    for _ = 1, 12 do
        if not f then return false end
        if f == main then return true end
        f = f.GetParent and f:GetParent()
    end
    return false
end

local function AddTooltip(tooltip, link, show)
    if not link or not E.Settings().tooltip then return end
    if tooltip.IsForbidden and tooltip:IsForbidden() then return end
    local owner = tooltip.GetOwner and tooltip:GetOwner()
    if InOurWindow(owner) or IsEquipped(link) then return end
    local kind, diff = E.CompareLink(link)
    if not kind then return end
    tooltip:AddLine("|cffb84dffPlan de Equipo:|r " .. DiffText(kind, diff))
    if show then tooltip:Show() end
end

local function LinkFromTooltip(tooltip, data)
    if tooltip.GetItem then
        local _, link = tooltip:GetItem()
        if link then return link end
    end
    if data and data.hyperlink then return data.hyperlink end
end

local function HookTooltips()
    local viaProcessor = false
    if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
        viaProcessor = pcall(TooltipDataProcessor.AddTooltipPostCall, Enum.TooltipDataType.Item, function(tooltip, data)
            if tooltip ~= GameTooltip and tooltip ~= ItemRefTooltip then return end
            pcall(AddTooltip, tooltip, LinkFromTooltip(tooltip, data))
        end)
    end
    if not viaProcessor then
        for _, tt in ipairs({ GameTooltip, ItemRefTooltip }) do
            if tt then
                pcall(tt.HookScript, tt, "OnTooltipSetItem", function(self)
                    pcall(AddTooltip, self, LinkFromTooltip(self), true)
                end)
            end
        end
    end
end

function E.SetTooltipShown(on)
    E.Settings().tooltip = on and true or false
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
ev:SetScript("OnEvent", function() pcall(HookTooltips) end)

