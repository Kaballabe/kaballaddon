local ADDON, ns = ...
local L = ns.L

-- Dots on quest items in the bags and the bank:
--   green  = you have the quest it is for
--   red    = quest item, but you don't have that quest (abandoned, completed or never taken)
--   yellow = the item starts a quest you haven't done
local Bags = {}
ns.Bags = Bags

local COLORS = {
    active   = { 0.15, 1.00, 0.15 },
    inactive = { 1.00, 0.15, 0.15 },
    starts   = { 1.00, 0.85, 0.10 },
}
local QUEST_ITEM_CLASS = 12
local dots = {}
local dotByButton = setmetatable({}, { __mode = "k" })

-- Status of an item: "active" | "inactive" | "starts" | nil, plus the related quest ids.
function ns.ItemQuestStatus(itemId)
    if not itemId or not ns.index.ready then return nil end
    local quests = ns.index.questsByItem[itemId]
    local startsQuest = ns.index.startsByItem[itemId]
    if not quests and not startsQuest then
        local info = ns.GetItem(itemId)
        if info.classID == QUEST_ITEM_CLASS then return "inactive", nil end
        return nil
    end
    if quests then
        for _, qid in ipairs(quests) do
            if ns.IsOnQuest(qid) then return "active", quests end
        end
    end
    if startsQuest and not ns.IsCompleted(startsQuest) and not ns.IsOnQuest(startsQuest) then
        return "starts", quests
    end
    local info = ns.GetItem(itemId)
    if info.classID == QUEST_ITEM_CLASS then return "inactive", quests end
    -- Ordinary items (cloth, herbs...) only count while a quest needs them.
    return nil, quests
end

local function GetDot(button)
    local dot = dotByButton[button]
    if not dot then
        dot = CreateFrame("Frame", nil, button)
        dot:SetSize(11, 11)
        dot:SetPoint("TOPLEFT", button, "TOPLEFT", 2, -2)
        dot:SetFrameLevel(button:GetFrameLevel() + 5)
        local border = dot:CreateTexture(nil, "OVERLAY", nil, 6)
        border:SetTexture("Interface\\CHARACTERFRAME\\TempPortraitAlphaMask")
        border:SetVertexColor(0, 0, 0, 0.9)
        border:SetAllPoints()
        local fill = dot:CreateTexture(nil, "OVERLAY", nil, 7)
        fill:SetTexture("Interface\\CHARACTERFRAME\\TempPortraitAlphaMask")
        fill:SetPoint("TOPLEFT", 1.5, -1.5)
        fill:SetPoint("BOTTOMRIGHT", -1.5, 1.5)
        dot.fill = fill
        dotByButton[button] = dot
        dots[#dots + 1] = dot
    end
    return dot
end

local function ContainerItemId(bag, slot)
    if C_Container and C_Container.GetContainerItemID then
        return C_Container.GetContainerItemID(bag, slot)
    end
    if GetContainerItemID then return GetContainerItemID(bag, slot) end
end

local function ButtonBagSlot(button, frame)
    local bag
    if button.GetBagID then
        local ok, b = pcall(button.GetBagID, button)
        if ok then bag = b end
    end
    if bag == nil and frame then bag = frame:GetID() end
    return bag, button:GetID()
end

local function ContainerFrames()
    local frames = {}
    for i = 1, (NUM_CONTAINER_FRAMES or 13) do
        local f = _G["ContainerFrame" .. i]
        if f then frames[#frames + 1] = f end
    end
    if _G.ContainerFrameCombinedBags then frames[#frames + 1] = _G.ContainerFrameCombinedBags end
    return frames
end

-- Bank: the main bank slots (classic BankFrameItemN, bag -1) and, if the client
-- has the newer tabbed bank (BankPanel), its item buttons. The bank's own bags
-- open as normal container frames and are covered above.
local function BankShown()
    return (BankFrame and BankFrame:IsShown()) or (BankPanel and BankPanel:IsShown())
end

local function ForEachBankButton(fn)
    if not BankShown() then return end
    local bankBag = BANK_CONTAINER or (Enum and Enum.BagIndex and Enum.BagIndex.Bank) or -1
    for j = 1, (NUM_BANKGENERIC_SLOTS or 28) do
        local button = _G["BankFrameItem" .. j]
        if not button then break end
        if button:IsVisible() then fn(button, bankBag, button:GetID()) end
    end
    if BankPanel and BankPanel:IsShown() and type(BankPanel.EnumerateValidItems) == "function" then
        local ok, iter, state, start = pcall(BankPanel.EnumerateValidItems, BankPanel)
        if ok and iter then
            for button in iter, state, start do
                if button:IsShown() and button.GetBankTabID and button.GetContainerSlotID then
                    local okB, bag = pcall(button.GetBankTabID, button)
                    local okS, slot = pcall(button.GetContainerSlotID, button)
                    if okB and okS then fn(button, bag, slot) end
                end
            end
        end
    end
end

local function ForEachBagButton(fn)
    for _, f in ipairs(ContainerFrames()) do
        if f:IsShown() then
            local handled = false
            if type(f.Items) == "table" then
                for _, button in ipairs(f.Items) do
                    if button:IsShown() then fn(button, ButtonBagSlot(button, f)) end
                end
                handled = true
            end
            if not handled and f:GetName() then
                for j = 1, 40 do
                    local button = _G[f:GetName() .. "Item" .. j]
                    if not button then break end
                    if button:IsShown() then fn(button, ButtonBagSlot(button, f)) end
                end
            end
        end
    end
    ForEachBankButton(fn)
end

function Bags.Update()
    for _, dot in ipairs(dots) do dot:Hide() end
    if not PlanDeMisionesDB or not PlanDeMisionesDB.bagDots or not ns.index.ready then return end
    ForEachBagButton(function(button, bag, slot)
        if bag == nil or slot == nil then return end
        local itemId = ContainerItemId(bag, slot)
        if not itemId then return end
        local status = ns.ItemQuestStatus(itemId)
        if status then
            local dot = GetDot(button)
            local c = COLORS[status]
            dot.fill:SetVertexColor(c[1], c[2], c[3], 1)
            dot:Show()
        end
    end)
end

local scheduled = false
function Bags.Schedule()
    if scheduled then return end
    scheduled = true
    C_Timer.After(0.1, function()
        scheduled = false
        Bags.Update()
    end)
end

---------------------------------------------------------------------------
-- Tooltip: which quest an item is for
---------------------------------------------------------------------------
local function AddTooltipLines(tooltip, itemId, show)
    if not itemId or not ns.index.ready then return end
    if tooltip.IsForbidden and tooltip:IsForbidden() then return end
    local status, quests = ns.ItemQuestStatus(itemId)
    local startsQuest = ns.index.startsByItem[itemId]
    local info = ns.GetItem(itemId)
    local isQuestItem = info.classID == QUEST_ITEM_CLASS
    local lines = {}

    local writLines = ns.WritItemLines(itemId)   -- libranzas: si aún te sirve, qué da y dónde se entrega
    if writLines then
        lines, quests, isQuestItem = writLines, nil, false
    elseif startsQuest and not ns.IsCompleted(startsQuest) and not ns.IsOnQuest(startsQuest) then
        local rec = ns.Quest(startsQuest)
        lines[#lines + 1] = { L.TT_STARTS:format(rec and rec.name or ("#" .. startsQuest)), 1, 0.85, 0.1 }
    end
    if quests then
        local shown = 0
        for _, qid in ipairs(quests) do
            local rec = ns.Quest(qid)
            local name = rec and rec.name or ("#" .. qid)
            if ns.IsOnQuest(qid) then
                lines[#lines + 1] = { L.TT_ACTIVE:format(name), 0.2, 1, 0.2 }
                shown = shown + 1
            elseif isQuestItem then
                if ns.IsCompleted(qid) then
                    lines[#lines + 1] = { L.TT_DONE:format(name), 0.6, 0.6, 0.6 }
                else
                    lines[#lines + 1] = { L.TT_NOT_ACTIVE:format(name), 1, 0.3, 0.3 }
                end
                shown = shown + 1
            end
            if shown >= 6 then break end
        end
    elseif isQuestItem and status == "inactive" then
        lines[#lines + 1] = { L.TT_UNKNOWN, 1, 0.3, 0.3 }
    end
    if #lines == 0 then return end

    tooltip:AddLine(" ")
    tooltip:AddLine("|cff33ccff" .. L.TT_HEADER .. "|r")
    for _, line in ipairs(lines) do tooltip:AddLine(line[1], line[2], line[3], line[4], true) end
    if show then tooltip:Show() end
end

local function ItemIdFromTooltip(tooltip, data)
    if data and data.id then return data.id end
    if tooltip.GetItem then
        local _, link = tooltip:GetItem()
        if link then return tonumber(link:match("item:(%d+)")) end
    end
end

local function HookTooltips()
    local viaProcessor = false
    if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
        viaProcessor = pcall(TooltipDataProcessor.AddTooltipPostCall, Enum.TooltipDataType.Item, function(tooltip, data)
            if tooltip ~= GameTooltip and tooltip ~= ItemRefTooltip then return end
            pcall(AddTooltipLines, tooltip, ItemIdFromTooltip(tooltip, data))
        end)
    end
    if not viaProcessor then
        for _, tt in ipairs({ GameTooltip, ItemRefTooltip }) do
            pcall(tt.HookScript, tt, "OnTooltipSetItem", function(self)
                pcall(AddTooltipLines, self, ItemIdFromTooltip(self), true)
            end)
        end
    end
end

---------------------------------------------------------------------------
function Bags.Init()
    HookTooltips()
    for _, f in ipairs(ContainerFrames()) do
        f:HookScript("OnShow", Bags.Schedule)
        for _, method in ipairs({ "UpdateItems", "Update" }) do
            if type(f[method]) == "function" then pcall(hooksecurefunc, f, method, Bags.Schedule) end
        end
    end
    if type(ContainerFrame_Update) == "function" then hooksecurefunc("ContainerFrame_Update", Bags.Schedule) end
    if BankFrame then BankFrame:HookScript("OnShow", Bags.Schedule) end
    if type(BankFrameItemButton_Update) == "function" then
        pcall(hooksecurefunc, "BankFrameItemButton_Update", Bags.Schedule)
    end
    if BankPanel then
        pcall(BankPanel.HookScript, BankPanel, "OnShow", Bags.Schedule)
        for _, method in ipairs({ "RefreshBankPanel", "GenerateItemSlotsForSelectedTab", "SelectTab" }) do
            if type(BankPanel[method]) == "function" then pcall(hooksecurefunc, BankPanel, method, Bags.Schedule) end
        end
    end

    local ev = CreateFrame("Frame")
    for _, e in ipairs({ "BAG_UPDATE_DELAYED", "QUEST_LOG_UPDATE", "QUEST_ACCEPTED", "QUEST_REMOVED",
        "QUEST_TURNED_IN", "BANKFRAME_OPENED", "PLAYERBANKSLOTS_CHANGED", "PLAYERBANKBAGSLOTS_CHANGED" }) do
        pcall(ev.RegisterEvent, ev, e)
    end
    ev:SetScript("OnEvent", Bags.Schedule)
    ns.OnIndexReady(Bags.Schedule)
end
