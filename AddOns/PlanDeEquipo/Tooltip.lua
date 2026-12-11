local ADDON = ...
local ns = PlanDeMisiones
local E = ns.Equipo
local T = E.T
local D = ns.Data

---------------------------------------------------------------------------
-- Al pasar el ratón por una pieza que te puedes poner (bolsas, botín, vendedor, recompensas de misión,
-- enlaces del chat): cuánto sube o baja ese hueco junto al nombre (el mismo % que la ventana) y debajo
-- con cuánto se quedaría. No en lo que llevas puesto ni en la ventana de Plan de Equipo (ya lo dicen).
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

-- kind ("up" | "same" | "down"), % con esta pieza, % ahora, hueco, nivel que pide. nil si no se puede comparar.
function E.CompareLink(link)
    local id = ItemId(link)
    if not id or not ns.GetItem then return nil end
    local ok, info = pcall(ns.GetItem, id)
    if not ok or not info then return nil end
    local loc = info.equipLoc
    if not loc or loc == "" or not (D.INV_SLOTS and D.INV_SLOTS[loc]) then return nil end
    local level = UnitLevel("player") or 1
    if not ns.CanUse(PlayerClass(), info, level, "ANY") then return nil end
    E.Evaluate() -- 15 huecos: barato, y así siempre compara con lo que llevas ahora
    local e = SlotEntryFor(loc)
    if not e then return nil end
    local get = E.ItemFn("GetItemInfo")
    local quality
    if get then
        local okq, name, _, q = pcall(get, link)
        if okq and name then quality = q end
    end
    local cand = { id = id, link = link, stats = ns.ReadStats(link) or info.stats, quality = quality or info.quality }
    local kind, newPct, nowPct = E.Trend(cand, e)
    if not kind then return nil end
    return kind, newPct, nowPct, e, info.reqLevel
end

local function DiffText(kind, newPct, nowPct)
    local d = newPct - (nowPct or 0)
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
    local kind, newPct, nowPct, e, reqLevel = E.CompareLink(link)
    if not kind then return end
    local name = tooltip.GetName and tooltip:GetName()
    local first = name and _G[name .. "TextLeft1"]
    local diff = DiffText(kind, newPct, nowPct)
    if first and first.GetText then
        local txt = first:GetText()
        if txt and not txt:find("|cff%x%x%x%x%x%x[%+%-]%d+%%|r$") then first:SetText(txt .. "  " .. diff) end
    end
    local head = (kind == "up" and T("Mejora tu %s", "Improves your %s"))
        or (kind == "same" and T("Más o menos igual que tu %s", "About the same as your %s"))
        or T("Peor que tu %s", "Worse than your %s")
    tooltip:AddLine(" ")
    tooltip:AddLine("|cffb84dffPlan de Equipo:|r " .. head:format(E.SlotName(e.slot):lower()) .. " " .. diff, 1, 0.82, 0)
    local tier = E.Tier(newPct)
    local hex = ("%02x%02x%02x"):format(tier.r * 255, tier.g * 255, tier.b * 255)
    local line = nowPct and (T("Con esta pieza: |cff%s%d%%|r (ahora %d%%)", "With this piece: |cff%s%d%%|r (now %d%%)")):format(hex, newPct, nowPct)
        or (T("Con esta pieza: |cff%s%d%%|r (ahora vacío)", "With this piece: |cff%s%d%%|r (now empty)")):format(hex, newPct)
    tooltip:AddLine(line, 1, 1, 1)
    if (reqLevel or 1) > (UnitLevel("player") or 1) then
        tooltip:AddLine((T("Te la podrás poner a nivel %d.", "You can wear it at level %d.")):format(reqLevel), 1, 0.53, 0)
    end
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

