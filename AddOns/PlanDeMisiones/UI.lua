local ADDON, ns = ...
local L, D = ns.L, ns.Data

local W, H = 900, 590
local LEFT_W = 262
local ROW_H = 24
local LIST_X = 12 + LEFT_W + 10
local LIST_W = W - LIST_X - 12 - 30

local UI
local texts, syncers = {}, {}
local zoneCache = {}

-- «Mis misiones» y «Libranzas» no usan los filtros de búsqueda
local function IsSearchTab(tab) return tab ~= "MINE" and tab ~= "WRITS" end

-- Shared look of the plans (Kaballaddon's K.Kit): nil without Kaballaddon (then the game's look stays)
local function Kit()
    local K = rawget(_G, "Kaballaddon")
    return type(K) == "table" and K.Kit or nil
end
ns.KbKit = Kit

-- Register a text setter that re-runs when the language changes.
local function T(fn)
    texts[#texts + 1] = fn
    fn()
end

local function Label(parent, template, textFn)
    local fs = parent:CreateFontString(nil, "OVERLAY", template or "GameFontNormalSmall")
    fs:SetJustifyH("LEFT")
    T(function() fs:SetText(textFn()) end)
    return fs
end

local function Check(parent, width, textFn, get, set)
    local cb = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
    cb:SetSize(22, 22)
    if type(cb.Text) == "table" then cb.Text:SetText("") end
    if type(cb.text) == "table" then cb.text:SetText("") end
    local fs = cb:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    if Kit() then Kit().Font(fs, 11); fs:SetTextColor(0.9, 0.9, 0.9) end
    fs:SetPoint("LEFT", cb, "RIGHT", 2, 1)
    fs:SetWidth(width or (LEFT_W - 30))
    fs:SetJustifyH("LEFT")
    fs:SetWordWrap(false)
    T(function() fs:SetText(textFn()) end)
    cb:SetScript("OnClick", function(self)
        set(self:GetChecked() and true or false)
    end)
    local function sync() cb:SetChecked(get() and true or false) end
    syncers[#syncers + 1] = sync
    sync()
    cb.label = fs
    return cb
end

local fallbackMenu
local function OpenMenu(owner, items, onPick)
    if MenuUtil and MenuUtil.CreateContextMenu then
        MenuUtil.CreateContextMenu(owner, function(_, root)
            if #items > 22 and root.SetScrollMode then pcall(root.SetScrollMode, root, 440) end
            for _, it in ipairs(items) do
                root:CreateRadio(it.text, function() return it.selected end, function()
                    onPick(it.value)
                    return MenuResponse and MenuResponse.Close
                end)
            end
        end)
        return
    end
    if not (UIDropDownMenu_Initialize and ToggleDropDownMenu) then return end
    fallbackMenu = fallbackMenu or CreateFrame("Frame", "PlanDeMisionesFallbackMenu", UIParent, "UIDropDownMenuTemplate")
    UIDropDownMenu_Initialize(fallbackMenu, function(_, level)
        for _, it in ipairs(items) do
            local info = UIDropDownMenu_CreateInfo()
            info.text, info.checked = it.text, it.selected
            info.func = function()
                onPick(it.value)
                CloseDropDownMenus()
            end
            UIDropDownMenu_AddButton(info, level)
        end
    end, "MENU")
    ToggleDropDownMenu(1, nil, fallbackMenu, owner, 0, 0)
end

-- Button that opens a menu of choices and shows the current one.
local function Selector(parent, width, itemsFn, get, set)
    local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    b:SetSize(width, 22)
    local arrow = b:CreateTexture(nil, "OVERLAY")
    arrow:SetTexture("Interface\\ChatFrame\\UI-ChatIcon-ScrollDown-Up")
    arrow:SetSize(16, 16)
    arrow:SetPoint("RIGHT", -4, 0)
    local function sync()
        local text = ""
        for _, it in ipairs(itemsFn()) do
            if it.value == get() then text = it.text end
        end
        b:SetText(text)
        local fs = b:GetFontString()
        if fs then
            fs:ClearAllPoints()
            fs:SetPoint("LEFT", 8, 0)
            fs:SetPoint("RIGHT", -20, 0)
            fs:SetJustifyH("LEFT")
        end
    end
    b:SetScript("OnClick", function(self)
        local items = itemsFn()
        for _, it in ipairs(items) do it.selected = (it.value == get()) end
        OpenMenu(self, items, function(value)
            set(value)
            sync()
        end)
    end)
    b.Sync = sync
    syncers[#syncers + 1] = sync
    return b
end

local function ColorHex(r, g, b)
    return ("%02x%02x%02x"):format(math.floor(r * 255), math.floor(g * 255), math.floor(b * 255))
end

local function QualityColor(q)
    if q and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q] then
        local c = ITEM_QUALITY_COLORS[q]
        return c.r, c.g, c.b
    end
    return 0.4, 0.4, 0.4
end

local function DifficultyHex(level)
    if GetQuestDifficultyColor then
        local ok, c = pcall(GetQuestDifficultyColor, level)
        if ok and c then return ColorHex(c.r, c.g, c.b) end
    end
    return "ffd100"
end

local function ClassColored(file, text)
    local c = RAID_CLASS_COLORS and RAID_CLASS_COLORS[file]
    if c then return "|cff" .. ColorHex(c.r, c.g, c.b) .. text .. "|r" end
    return text
end

local function Refresh()
    if UI and UI.scroll then UI.scroll:SetVerticalScroll(0) end
    ns.RequestRefresh(0.05)
end

---------------------------------------------------------------------------
-- Rows
---------------------------------------------------------------------------
local function ShowItemTooltip(self)
    local data = self.data
    if not data then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    if GameTooltip.SetItemByID then
        GameTooltip:SetItemByID(data.info.id)
    else
        GameTooltip:SetHyperlink("item:" .. data.info.id)
    end
    -- Si te mejora o no lo dice Plan de Equipo con su línea "+X%" (si está instalado)
    GameTooltip:AddLine(L.HINT_ICON, 0.7, 0.7, 0.7)
    GameTooltip:Show()
end

local function DescribePoint(qid, which)
    local pt, startItem = ns.QuestPoint(qid, which)
    if startItem then
        return L.STARTED_BY_ITEM:format(ns.ItemLinkOrName(ns.GetItem(startItem))), startItem
    elseif pt then
        local zone = ns.ZoneName(pt.areaId) or ""
        if pt.x and pt.x >= 0 then
            return ("%s - %s (%.0f, %.0f)"):format(pt.name or "?", zone, pt.x, pt.y)
        end
        return ("%s - %s"):format(pt.name or "?", zone)
    end
end

local function ShowQuestTooltip(row)
    local r = row.result
    if not r then return end
    if r.writ then return ns.ShowWritTooltip(row) end
    local rec = r.rec
    GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
    GameTooltip:AddLine(rec.name, 1, 0.82, 0)
    -- «Mis misiones»: qué hacer con ella y por qué
    if r.verdict then
        GameTooltip:AddLine(L["MQ_G_" .. r.verdict]:gsub("%s*%(%%d%)", ""), 0.2, 0.8, 1)
        for _, why in ipairs(r.reasons or {}) do
            GameTooltip:AddLine("|cff" .. (why.color or "ffffff") .. "- " .. why.text .. "|r", 1, 1, 1, true)
        end
        GameTooltip:AddLine(" ")
    end
    GameTooltip:AddLine(L.QUEST_LEVEL:format(r.questLevel, r.reqLevel), 1, 1, 1)
    local zone = r.zoneText or zoneCache[r.qid]
    if zone and zone ~= "" then GameTooltip:AddDoubleLine(L.ZONE, zone, 0.8, 0.8, 0.8, 1, 1, 1) end
    local starts, startItem = DescribePoint(r.qid, "start")
    if starts then GameTooltip:AddDoubleLine(L.STARTS, starts, 0.8, 0.8, 0.8, 1, 1, 1) end
    if startItem and not r.onQuest then   -- de dónde sale ese objeto
        for _, line in ipairs(ns.ItemSourceLines(startItem, rec.zoneOrSort, 3)) do GameTooltip:AddLine("   " .. line, 1, 0.82, 0.4, true) end
    end
    local ends = DescribePoint(r.qid, "end")
    if ends then GameTooltip:AddDoubleLine(L.ENDS, ends, 0.8, 0.8, 0.8, 1, 1, 1) end
    if r.onQuest and not r.verdict then GameTooltip:AddLine(L.IN_LOG, 0.2, 1, 0.2) end
    if not r.ready then GameTooltip:AddLine(L.PREREQ_MISSING, 1, 0.55, 0) end
    if r.classQuest then GameTooltip:AddLine(L.CLASS_QUEST, 0.64, 0.21, 0.93) end
    if r.lore and r.loreWhy then
        local why = L["LORE_" .. r.loreWhy]
        if r.lore >= 3 then GameTooltip:AddLine(why, 0.9, 0.8, 0.5)
        elseif r.lore == 2 then GameTooltip:AddLine(why, 0.5, 0.7, 1)
        else GameTooltip:AddLine(why, 0.6, 0.6, 0.6) end
    end
    ns.AddChainLines(GameTooltip, r.qid)

    if type(rec.objectivesText) == "table" and #rec.objectivesText > 0 then
        local text = table.concat(rec.objectivesText, " ")
        if #text > 320 then text = text:sub(1, 317) .. "..." end
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine(text, 0.9, 0.9, 0.9, true)
    end

    -- Recompensas: dinero y objetos (la reputación no: casi nunca decide). A la derecha de cada pieza, el %
    -- de Plan de Equipo respecto a lo que llevas (sin Plan de Equipo no se compara).
    local rewardIds = ns.index.rewardsByQuest and ns.index.rewardsByQuest[r.qid]
    local money = 0
    local getMoney = rawget(_G, "GetQuestLogRewardMoney")
    if getMoney then
        local ok, m = pcall(getMoney, r.qid)
        if ok and type(m) == "number" then money = m end
    end
    if rewardIds or money > 0 then
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine(L.REWARDS, 1, 0.82, 0)
        if money > 0 then GameTooltip:AddLine(ns.MoneyText(money), 1, 1, 1) end
        local compare = ns.Equipo and ns.Equipo.CompareLink
        local COLOR = { up = "40ff40", same = "ff9933", down = "ff4040" }
        for i, itemId in ipairs(rewardIds or {}) do
            if i > 8 then break end
            local info = ns.GetItem(itemId)
            local right = ""
            if compare then
                local ok, kind, d = pcall(compare, "item:" .. itemId)
                if ok and kind and COLOR[kind] then
                    if kind == "up" then d = math.max(1, d or 0) elseif kind == "down" then d = math.min(-1, d or 0) end
                    right = ("|cff%s%+d%%|r"):format(COLOR[kind], d or 0)
                end
            end
            GameTooltip:AddDoubleLine("|T" .. info.icon .. ":0|t " .. ns.ItemLinkOrName(info), right, 1, 1, 1, 1, 1, 1)
        end
    end
    local step = ns.NextStep and ns.NextStep(r.qid)
    GameTooltip:AddLine(" ")
    -- en las cadenas el paso siguiente ya va marcado arriba (<< siguiente); aquí solo para misiones sueltas
    if step and (step.total or 1) <= 1 then GameTooltip:AddLine("|cff33ccff" .. L.NEXT_LABEL .. "|r " .. ns.NextStepText(step), 1, 1, 1, true) end
    -- (otras ventanas que usan este tooltip ponen sus propios clics en row.hint)
    GameTooltip:AddLine(row.hint or L.HINT_ROW, 0.7, 0.7, 0.7, true)
    GameTooltip:Show()
end

-- Quest chain steps, so a long chain can be told at a glance.
function ns.AddChainLines(tooltip, qid)
    local chain = ns.QuestChain(qid)
    if #chain < 2 then return end
    local left = 0
    for _, s in ipairs(chain) do if not s.done then left = left + 1 end end
    tooltip:AddLine(" ")
    tooltip:AddLine(L.CHAIN_STEPS:format(#chain, left), 1, 0.82, 0)
    local MAX = 14
    local first = math.max(1, #chain - MAX + 1)
    if first > 1 then tooltip:AddLine(L.CHAIN_MORE:format(first - 1), 0.6, 0.6, 0.6) end
    local nextIndex
    for i, s in ipairs(chain) do if ns.StepPending(s) then nextIndex = i break end end
    for i = first, #chain do
        local s = chain[i]
        local lvl = (s.rec.questLevel and s.rec.questLevel > 0) and s.rec.questLevel or (s.rec.requiredLevel or 0)
        local mark, r, g, b
        if s.done then mark, r, g, b = "|cff40ff40+|r", 0.5, 0.5, 0.5
        elseif s.qid == qid then mark, r, g, b = "|cffffd100>|r", 1, 0.82, 0
        elseif s.onQuest then mark, r, g, b = "|cff33ff33o|r", 0.6, 1, 0.6
        else mark, r, g, b = "|cffff8800-|r", 1, 1, 1 end
        local tag = ""
        if s.onQuest and not s.done then tag = " |cff33ff33(" .. L.TAG_LOG .. ")|r" end
        if s.optional and not s.done then tag = tag .. " |cff808080(" .. L.TAG_OPTIONAL .. ")|r" end
        if i == nextIndex then tag = tag .. " |cff33ccff<< " .. L.NEXT_TAG .. "|r" end
        tooltip:AddLine(("%s %d. [%d] %s%s"):format(mark, i, lvl, s.rec.name or "?", tag), r, g, b)
    end
end

-- Shared with the Dungeon Plan window.
ns.UIKit = {
    QualityColor = QualityColor, DifficultyHex = DifficultyHex, ColorHex = ColorHex,
    ShowItemTooltip = ShowItemTooltip, ShowQuestTooltip = ShowQuestTooltip, OpenMenu = OpenMenu,
}

local function RowClick(row, button)
    if row.result and row.result.writ then return ns.GoTo(row.result.qid, "end") end
    if row.result then ns.GoTo(row.result.qid, button == "RightButton" and "end" or "start") end
end

local function CreateRow(index)
    local row = CreateFrame("Button", nil, UI.content)
    row:SetHeight(ROW_H)
    row:SetPoint("TOPLEFT", 0, -(index - 1) * ROW_H)
    row:SetPoint("RIGHT", UI.content, "RIGHT")
    row:RegisterForClicks("LeftButtonUp", "RightButtonUp")

    row.bg = row:CreateTexture(nil, "BACKGROUND")
    row.bg:SetAllPoints()
    local hl = row:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(1, 1, 1, 0.08)

    row.icons = {}
    for k = 1, 3 do
        local ib = CreateFrame("Button", nil, row)
        ib:SetSize(20, 20)
        ib:SetPoint("LEFT", 3 + (k - 1) * 22, 0)
        ib:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        ib.border = ib:CreateTexture(nil, "BACKGROUND")
        ib.border:SetPoint("TOPLEFT", -1, 1)
        ib.border:SetPoint("BOTTOMRIGHT", 1, -1)
        ib.tex = ib:CreateTexture(nil, "ARTWORK")
        ib.tex:SetAllPoints()
        ib.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        ib:SetScript("OnEnter", ShowItemTooltip)
        ib:SetScript("OnLeave", GameTooltip_Hide)
        ib:SetScript("OnClick", function(self, button)
            local info = self.data and self.data.info
            if info and IsModifiedClick("CHATLINK") then
                local link = info.link or select(2, (C_Item and C_Item.GetItemInfo or GetItemInfo)(info.id))
                if link then ChatEdit_InsertLink(link) end
            elseif info and IsModifiedClick("DRESSUP") and DressUpItemLink then
                if info.link then DressUpItemLink(info.link) end
            else
                RowClick(row, button)
            end
        end)
        row.icons[k] = ib
    end

    -- 2nd column: skull when the quest belongs to a dungeon; click opens the Dungeon Plan on it.
    local db = CreateFrame("Button", nil, row)
    db:SetSize(18, 18)
    db:SetPoint("LEFT", 72, 0)
    db.tex = db:CreateTexture(nil, "ARTWORK")
    db.tex:SetAllPoints()
    db.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    local dhl = db:CreateTexture(nil, "HIGHLIGHT")
    dhl:SetAllPoints()
    dhl:SetColorTexture(1, 1, 1, 0.25)
    db:SetScript("OnClick", function(self)
        if self.dungeon and ns.OpenDungeonPlan then ns.OpenDungeonPlan(self.dungeon) end
    end)
    db:SetScript("OnEnter", function(self)
        if not self.dungeon then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        local d = self.dungeon
        GameTooltip:AddLine(L.QP_DUNGEON_TT:format(ns.DungeonName and ns.DungeonName(d) or d.key), 1, 0.82, 0)
        GameTooltip:AddLine(L.DP_RANGE:format(d.min, d.max), 1, 1, 1)
        GameTooltip:AddLine(L.QP_DUNGEON_CLICK, 0.7, 0.7, 0.7, true)
        GameTooltip:Show()
    end)
    db:SetScript("OnLeave", GameTooltip_Hide)
    db:Hide()
    row.dungeonBtn = db

    row.name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    row.name:SetPoint("LEFT", 94, 0)
    row.name:SetWidth(240)
    row.name:SetJustifyH("LEFT")
    row.name:SetWordWrap(false)

    row.zone = row:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    row.zone:SetPoint("LEFT", 340, 0)
    row.zone:SetWidth(120)
    row.zone:SetJustifyH("LEFT")
    row.zone:SetWordWrap(false)

    row.right = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.right:SetPoint("RIGHT", -4, 0)
    row.right:SetWidth(LIST_W - 466)
    row.right:SetJustifyH("RIGHT")
    row.right:SetWordWrap(false)

    row.header = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    row.header:SetPoint("LEFT", 6, 0)

    -- «Mis misiones»: abandon (asks first)
    local ab = CreateFrame("Button", nil, row)
    ab:SetSize(18, 18)
    ab:SetPoint("RIGHT", -2, 0)
    ab:SetNormalTexture("Interface\\Buttons\\UI-StopButton")
    ab:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
    ab:SetScript("OnClick", function() if row.result then ns.AskAbandon(row.result) end end)
    ab:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine(L.MQ_ABANDON, 1, 0.3, 0.3)
        GameTooltip:AddLine(L.MQ_ABANDON_TT, 1, 1, 1, true)
        GameTooltip:Show()
    end)
    ab:SetScript("OnLeave", GameTooltip_Hide)
    ab:Hide()
    row.abandon = ab

    row:SetScript("OnClick", RowClick)
    row:SetScript("OnEnter", ShowQuestTooltip)
    row:SetScript("OnLeave", GameTooltip_Hide)
    return row
end

local function RightText(r, tab)
    if tab == "MINE" then
        if r.upgrade then return ("|cff00ff00%s|r +%d%%"):format(L.MQ_UPGRADE_SHORT, r.upgradePct or 0) end
        if (r.xp or 0) > 0 and r.verdict ~= "ABANDON" then return ("|cff80c0ff%s%s XP|r"):format(r.xpExact and "" or "~", ns.XPText(r.xp)) end
        if (r.money or 0) > 0 then return ns.MoneyText(r.money) end
        return ""
    elseif tab == "REP" then
        local name = ns.FactionName(r.repFaction)
        if #name > 18 then name = name:sub(1, 17) .. "." end
        return ("|cff4dff4d+%d|r %s"):format(r.sortValue or 0, name)
    elseif tab == "RARE" then
        local first = r.items and r.items[1]
        local parts = {}
        if first then
            for _, kind in ipairs(D.RARE_ORDER) do
                if first.kinds and first.kinds[kind] then parts[#parts + 1] = L["RARE_" .. kind] end
            end
        end
        return "|cffffd100" .. table.concat(parts, ", ") .. "|r"
    end
    local best = r.items and r.items[1]
    if not best then return "" end
    if best.score == nil then return "|cff888888" .. L.NOT_LOADED .. "|r" end
    local s = ("%.1f"):format(best.score)
    if best.upgrade then return "|cff00ff00" .. L.UPGRADE .. "|r  " .. s end
    return s
end

local function RenderRow(row, entry, index, tab)
    row.bg:SetColorTexture(1, 1, 1, (index % 2 == 0) and 0.03 or 0)
    row.abandon:Hide()
    row.right:ClearAllPoints()
    row.right:SetPoint("RIGHT", -4, 0)
    if entry.header then
        row.result = nil
        row.header:SetText(entry.header)
        row.header:Show()
        row.name:SetText("")
        row.zone:SetText("")
        row.right:SetText(entry.right or "")
        for _, ib in ipairs(row.icons) do ib:Hide() end
        row.dungeonBtn:Hide()
        row.dungeonBtn.dungeon = nil
        row.bg:SetColorTexture(0.2, 0.6, 1, 0.12)
        row:Show()
        return
    end
    local r = entry.result
    row.result = r
    row.header:Hide()

    local tags, writRight = "", nil
    if r.onQuest then tags = tags .. " |cff33ff33(" .. L.TAG_LOG .. ")|r" end
    if not r.ready then tags = tags .. " |cffff8800(" .. L.TAG_CHAIN .. ")|r" end
    if r.classQuest then tags = tags .. " |cffa335ee(" .. L.TAG_CLASS .. ")|r" end
    if r.writ then
        local text
        text, writRight = ns.WritRowText(r)
        row.name:SetText(text)
    else
        -- Lore Accurate: a star on the quests of your own story
        local star = (r.lore and r.lore >= 3 and not r.classQuest) and "|cffe6cc80*|r " or ""
        row.name:SetText(("%s|cff%s[%d]|r %s%s"):format(star, DifficultyHex(r.questLevel), r.questLevel, r.rec.name, tags))
    end

    if r.zoneText then
        row.zone:SetText(r.zoneText)
    else
        if zoneCache[r.qid] == nil then zoneCache[r.qid] = ns.QuestZoneName(r.rec) or "" end
        row.zone:SetText(zoneCache[r.qid])
    end
    row.right:SetText(writRight or RightText(r, tab))
    if tab == "MINE" and r.logIndex then
        row.abandon:Show()
        row.right:ClearAllPoints()
        row.right:SetPoint("RIGHT", -24, 0)
    end

    local dungeon = not r.writ and ns.QuestDungeon and r.qid and r.qid > 0 and ns.QuestDungeon(r.qid, r.rec)
    row.dungeonBtn.dungeon = dungeon
    if dungeon then
        if ns.SetDungeonTexture then ns.SetDungeonTexture(row.dungeonBtn.tex) else row.dungeonBtn.tex:SetTexture(ns.DUNGEON_ICON) end
        row.dungeonBtn:Show()
    else
        row.dungeonBtn:Hide()
    end

    for k, ib in ipairs(row.icons) do
        local it = r.items and r.items[k]
        if it then
            ib.data = it
            ib.tex:SetTexture(it.info.icon)
            ib.border:SetColorTexture(QualityColor(it.info.quality))
            ib:Show()
        else
            ib.data = nil
            ib:Hide()
        end
    end
    row:Show()
end

---------------------------------------------------------------------------
-- Window
---------------------------------------------------------------------------
local function SavePosition(frame)
    local point, _, relPoint, x, y = frame:GetPoint()
    PlanDeMisionesDB.framePos = { point, relPoint, x, y }
end

local function BuildLeftPanel()
    local c = function() return ns.char end
    local left = CreateFrame("Frame", nil, UI)
    left:SetPoint("TOPLEFT", 12, -64)
    left:SetSize(LEFT_W, H - 104)
    UI.left = left
    if Kit() then
        local box = Kit().Inset(UI)
        box:SetPoint("TOPLEFT", 6, -60)
        box:SetPoint("BOTTOMLEFT", 6, 34)
        box:SetWidth(LEFT_W + 10)
        box:SetFrameLevel(math.max(0, left:GetFrameLevel() - 1))
        UI.leftBox = box
    end

    local classLabel = Label(left, "GameFontNormalSmall", function() return L.CLASS end)
    classLabel:SetPoint("TOPLEFT", 2, 0)
    Selector(left, 126, function()
        local items = {}
        for _, cls in ipairs(D.GetClasses()) do
            items[#items + 1] = { value = cls.file, text = ClassColored(cls.file, ns.ClassName(cls.file)) }
        end
        return items
    end, function() return c().class end, function(v)
        c().class = v
        ns.EnsureClassSettings()
        UI:SyncWidgets()
        Refresh()
    end):SetPoint("TOPLEFT", 0, -14)

    -- Role of the build (DPS / healer / tank): which stats count
    Label(left, "GameFontNormalSmall", function() return L.ROLE end):SetPoint("TOPLEFT", 132, 0)
    local roleSel = Selector(left, 130, function()
        local items = {}
        for _, r in ipairs(ns.RolesFor(c().class)) do
            items[#items + 1] = { value = r, text = ns.RoleName(r, c().class) }
        end
        return items
    end, function() return ns.ChosenRole(c().class) end, function(v)
        ns.SetRole(c().class, v)
        ns.Print(L.ROLE_SET:format(ns.ClassName(c().class), ns.RoleName(v, c().class)))
        UI:SyncWidgets()
        Refresh()
    end)
    roleSel:SetPoint("TOPLEFT", 130, -14)
    roleSel:HookScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine(L.ROLE, 1, 0.82, 0)
        GameTooltip:AddLine(L.ROLE_TT, 1, 1, 1, true)
        GameTooltip:Show()
    end)
    roleSel:HookScript("OnLeave", GameTooltip_Hide)

    -- Search filters (level, next levels, gray, ready): not used by «Mis misiones»
    local tabLeft = left
    left = CreateFrame("Frame", nil, tabLeft)
    left:SetAllPoints(tabLeft)
    UI.filters = left

    -- Level to search for: yours by default, or pick another one with - / + (Shift: 5 at a time)
    local levelLabel = left:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    levelLabel:SetPoint("TOPLEFT", 2, -46)
    levelLabel:SetWidth(78)
    levelLabel:SetJustifyH("LEFT")
    UI.levelLabel = levelLabel
    local function LevelButton(w)
        local b = CreateFrame("Button", nil, left, "UIPanelButtonTemplate")
        b:SetSize(w, 18)
        b:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:AddLine(L.LEVEL_PICK_TT, 1, 1, 1, true)
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", GameTooltip_Hide)
        return b
    end
    local minus = LevelButton(22)
    minus:SetText("-")
    minus:SetPoint("LEFT", levelLabel, "RIGHT", 2, 0)
    local plus = LevelButton(22)
    plus:SetText("+")
    plus:SetPoint("LEFT", minus, "RIGHT", 2, 0)
    local mine = LevelButton(80)
    mine:SetPoint("LEFT", plus, "RIGHT", 6, 0)
    function UI:UpdateLevel()
        local custom = ns.char.planLevel ~= nil
        levelLabel:SetText(L.LEVEL:format(ns.PlanLevel()) .. (custom and " |cffff9933*|r" or ""))
        mine:SetText(L.DP_MY_LEVEL)
        mine:SetShown(custom)
    end
    local function Step(delta)
        ns.SetPlanLevel(ns.PlanLevel() + delta)
        UI:UpdateLevel()
        Refresh()
    end
    minus:SetScript("OnClick", function() Step(IsShiftKeyDown() and -5 or -1) end)
    plus:SetScript("OnClick", function() Step(IsShiftKeyDown() and 5 or 1) end)
    mine:SetScript("OnClick", function()
        ns.char.planLevel = nil
        UI:UpdateLevel()
        Refresh()
    end)
    T(function() UI:UpdateLevel() end)

    Check(left, nil, function() return L.SHOW_AHEAD end, function() return c().showAhead end, function(v)
        c().showAhead = v
        Refresh()
    end):SetPoint("TOPLEFT", 0, -62)

    local aheadItems = function()
        local items = {}
        for i = 1, 10 do items[i] = { value = i, text = L.AHEAD_N:format(i) } end
        return items
    end
    Selector(left, 130, aheadItems, function() return c().ahead end, function(v)
        c().ahead = v
        c().showAhead = true
        UI:SyncWidgets()
        Refresh()
    end):SetPoint("TOPLEFT", 26, -86)

    Check(left, nil, function() return L.HIDE_GRAY end, function() return c().hideGray end, function(v)
        c().hideGray = v
        Refresh()
    end):SetPoint("TOPLEFT", 0, -112)
    Check(left, nil, function() return L.ONLY_READY end, function() return c().onlyReady end, function(v)
        c().onlyReady = v
        Refresh()
    end):SetPoint("TOPLEFT", 0, -134)

    left = tabLeft

    -- Gear tab options (with the shared look, the «Gear | Reputation | Rare» buttons go just above them)
    local GOAL_Y = UI.goalSeg and -196 or -164
    local gear = CreateFrame("Frame", nil, left)
    gear:SetPoint("TOPLEFT", 0, GOAL_Y)
    gear:SetSize(LEFT_W, 270)
    UI.panels = { GEAR = gear }

    Label(gear, "GameFontNormalSmall", function() return L.SLOT end):SetPoint("TOPLEFT", 2, 0)
    Selector(gear, 200, function()
        local items = {}
        for _, key in ipairs(D.SLOT_ORDER) do items[#items + 1] = { value = key, text = L.SLOTS[key] } end
        return items
    end, function() return c().slot end, function(v)
        c().slot = v
        Refresh()
    end):SetPoint("TOPLEFT", 0, -14)
    Label(gear, "GameFontNormalSmall", function() return L.ARMOR end):SetPoint("TOPLEFT", 2, -45)
    Selector(gear, 160, function()
        local items = {}
        for _, key in ipairs(D.ARMOR_ORDER) do items[#items + 1] = { value = key, text = L.ARMORS[key] } end
        return items
    end, function() return c().armorType or "AUTO" end, function(v)
        c().armorType = v
        Refresh()
    end):SetPoint("TOPLEFT", 74, -40)
    local onlyUp = Check(gear, nil, function() return L.ONLY_UPGRADES end, function() return c().onlyUpgrades end, function(v)
        c().onlyUpgrades = v
        Refresh()
    end)
    onlyUp:SetPoint("TOPLEFT", 0, -62)
    if not ns.EquippedScore then onlyUp:Hide() end -- comparar con lo puesto es de Plan de Equipo

    Label(gear, "GameFontNormalSmall", function() return L.STATS end):SetPoint("TOPLEFT", 2, -94)
    local preset = CreateFrame("Button", nil, gear, "UIPanelButtonTemplate")
    preset:SetSize(110, 20)
    preset:SetPoint("TOPRIGHT", gear, "TOPRIGHT", -4, -88)
    T(function() preset:SetText(L.PRESET) end)
    preset:SetScript("OnClick", function()
        ns.ApplyStatPreset(c().class)
        UI:SyncWidgets()
        Refresh()
    end)

    for i, stat in ipairs(D.STATS) do
        local col = (i - 1) % 2
        local rowIdx = math.floor((i - 1) / 2)
        local key = stat.key
        Check(gear, 100, function() return L.STATNAMES[key] end, function()
            return ns.SelectedStats()[key]
        end, function(v)
            ns.SelectedStats()[key] = v or nil
            Refresh()
        end):SetPoint("TOPLEFT", col * 128, -110 - rowIdx * 21)
    end

    -- Reputation tab options
    local rep = CreateFrame("Frame", nil, left)
    rep:SetPoint("TOPLEFT", 0, GOAL_Y)
    rep:SetSize(LEFT_W, 120)
    UI.panels.REP = rep
    Label(rep, "GameFontNormalSmall", function() return L.FACTION end):SetPoint("TOPLEFT", 2, 0)
    UI.factionSelector = Selector(rep, 240, function()
        local items = { { value = 0, text = L.ALL_FACTIONS } }
        local list = {}
        local seen = UI.factionsSeen or {}
        if c().faction ~= 0 then seen[c().faction] = seen[c().faction] or 0 end
        for fid in pairs(seen) do list[#list + 1] = { value = fid, text = ns.FactionName(fid) } end
        table.sort(list, function(a, b) return a.text < b.text end)
        for _, it in ipairs(list) do items[#items + 1] = it end
        return items
    end, function() return c().faction end, function(v)
        c().faction = v
        UI:UpdateStanding()
        Refresh()
    end)
    UI.factionSelector:SetPoint("TOPLEFT", 0, -14)
    UI.standing = rep:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    UI.standing:SetPoint("TOPLEFT", 2, -44)
    UI.standing:SetWidth(LEFT_W - 6)
    UI.standing:SetJustifyH("LEFT")

    -- Rare rewards tab options
    local rare = CreateFrame("Frame", nil, left)
    rare:SetPoint("TOPLEFT", 0, GOAL_Y)
    rare:SetSize(LEFT_W, 180)
    UI.panels.RARE = rare
    Check(rare, nil, function() return L.ONLY_USABLE end, function() return c().onlyUsable end, function(v)
        c().onlyUsable = v
        Refresh()
    end):SetPoint("TOPLEFT", 0, 0)
    for i, kind in ipairs(D.RARE_ORDER) do
        Check(rare, nil, function() return L["RARE_" .. kind] end, function() return c().rare[kind] end, function(v)
            c().rare[kind] = v
            Refresh()
        end):SetPoint("TOPLEFT", 0, -28 - (i - 1) * 22)
    end

    -- «Mis misiones»: what it does
    local mine = CreateFrame("Frame", nil, left)
    mine:SetPoint("TOPLEFT", 0, -50)
    mine:SetSize(LEFT_W, 300)
    UI.panels.MINE = mine
    local mineHelp = Label(mine, "GameFontHighlightSmall", function() return L.MQ_HELP end)
    mineHelp:SetPoint("TOPLEFT", 2, 0)
    mineHelp:SetWidth(LEFT_W - 8)
    mineHelp:SetJustifyV("TOP")

    -- «Libranzas»: profesión, rango y si salen las hechas
    local wr = CreateFrame("Frame", nil, left)
    wr:SetPoint("TOPLEFT", 0, 0)
    wr:SetSize(LEFT_W, H - 104)
    UI.panels.WRITS = wr
    local function WritFilter(x, width, labelKey, field, keys, prefix)
        Label(wr, "GameFontNormalSmall", function() return L[labelKey] end):SetPoint("TOPLEFT", x + 2, 0)
        local sel = Selector(wr, width, function()
            local items = { { value = "ANY", text = L.WR_ANY } }
            for _, k in ipairs(keys) do items[#items + 1] = { value = k, text = L[prefix .. k] } end
            return items
        end, function() return c().writs[field] end, function(v)
            c().writs[field] = v
            Refresh()
        end)
        sel:SetPoint("TOPLEFT", x, -14)
    end
    WritFilter(0, 126, "WR_PROF", "prof", ns.WRIT_PROFS, "WR_P_")
    WritFilter(130, 130, "WR_TIER", "tier", ns.WRIT_TIERS, "WR_T_")
    Check(wr, nil, function() return L.WR_SHOW_DONE end, function() return c().writs.showDone end, function(v)
        c().writs.showDone = v
        Refresh()
    end):SetPoint("TOPLEFT", 0, -42)
    local wrHelp = Label(wr, "GameFontHighlightSmall", function() return L.WR_HELP end)
    wrHelp:SetPoint("TOPLEFT", 2, -74)
    wrHelp:SetWidth(LEFT_W - 8)
    wrHelp:SetJustifyV("TOP")

    -- Always visible (with Kaballaddon: small, in line at the top right)
    if UI.inlineOpts then return end
    local parent = UI
    local dotsCheck = Check(parent, 400, function() return L.BAG_DOTS end, function() return PlanDeMisionesDB.bagDots end, function(v)
        PlanDeMisionesDB.bagDots = v
        if ns.Bags then ns.Bags.Update() end
    end)
    local quietCheck = Check(parent, 400, function() return L.QUIET_QUESTIE end, ns.IsQuestieQuiet, function(v)
        ns.ToggleQuietQuestie(v)
    end)
    dotsCheck:SetPoint("BOTTOMLEFT", 12, 8)
    quietCheck:SetPoint("BOTTOMLEFT", 12, 30)
end

function ns.CreateUI()
    if UI then return UI end
    UI = CreateFrame("Frame", "PlanDeMisionesFrame", UIParent, "BasicFrameTemplateWithInset")
    ns.UI = UI
    UI:SetSize(W, H)
    ns.Skin(UI)
    UI:SetFrameStrata("HIGH")
    UI:SetToplevel(true)
    UI:SetClampedToScreen(true)
    UI:SetMovable(true)
    UI:EnableMouse(true)
    UI:RegisterForDrag("LeftButton")
    UI:SetScript("OnDragStart", UI.StartMoving)
    UI:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        SavePosition(self)
    end)
    local pos = PlanDeMisionesDB.framePos
    if pos then
        UI:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4])
    else
        UI:SetPoint("CENTER")
    end
    tinsert(UISpecialFrames, "PlanDeMisionesFrame")
    UI:Hide()

    local kit = Kit()
    UI.tabs = {}
    if kit then
        -- same look as Plan de Oficios: icon + gold title, tabs on the right, goal as a choice
        local head = kit.Header(UI, L.ADDON_NAME, { icon = "Interface\\Icons\\INV_Misc_Spyglass_02" })
        T(function() head.title:SetText(L.ADDON_NAME) end)
        local help = kit.HelpButton(UI, function() return L.TUTORIAL end, function() return L.TUTORIAL_TT end,
            function() if ns.ShowTutorial then ns.ShowTutorial() end end)
        help:SetPoint("LEFT", head.title, "RIGHT", 6, 0)
        -- «Buscar misiones · Mis misiones»: pestañas doradas arriba a la izquierda, encima del menú
        UI.kbTabs = { buttons = {} }
        local specs = {
            { key = "SEARCH", label = function() return L.TAB_SEARCH end },
            { key = "MINE", label = function() return L.TAB_MINE end },
            { key = "WRITS", label = function() return L.TAB_WRITS end },
        }
        local prevTab
        for _, sp in ipairs(specs) do
            local b = kit.TabButton(UI, 24)
            if prevTab then b:SetPoint("LEFT", prevTab, "RIGHT", 4, 0) else b:SetPoint("TOPLEFT", 6, -33) end
            b:SetScript("OnClick", function()
                if not IsSearchTab(sp.key) then ns.char.tab = sp.key else ns.char.tab = ns.char.goal or "GEAR" end
                UI:SyncWidgets()
                Refresh()
            end)
            UI.kbTabs.buttons[sp.key] = b
            prevTab = b
        end
        function UI.kbTabs.Select(key)
            for k, b in pairs(UI.kbTabs.buttons) do b:SetSelected(k == key) end
        end
        T(function() for _, sp in ipairs(specs) do UI.kbTabs.buttons[sp.key]:SetLabel(sp.label()) end end)
        -- qué buscas: Equipo | Reputación | Raras, en el menú de la izquierda encima de sus opciones (antes eran pestañas)
        UI.goalSeg = kit.IconSeg(UI, LEFT_W, {
            { value = "GEAR", icon = "Interface\\Icons\\INV_Chest_Chain_05", label = function() return L.GOAL_GEAR end, tip = function() return L.GOAL_GEAR_TT end },
            { value = "REP", icon = "Interface\\Icons\\INV_BannerPVP_02", label = function() return L.GOAL_REP end, tip = function() return L.GOAL_REP_TT end },
            { value = "RARE", icon = "Interface\\Icons\\INV_Misc_Gem_Ruby_01", label = function() return L.GOAL_RARE end, tip = function() return L.GOAL_RARE_TT end },
        }, function() return ns.char.tab end, function(v)
            ns.char.tab, ns.char.goal = v, v
            UI:SyncWidgets()
            Refresh()
        end)
        T(function() UI.goalSeg:Update() end)
        -- opciones en línea, arriba a la derecha (pequeñas): Lore Accurate · Puntos en bolsas · Questie discreto
        UI.inlineOpts = true
        local function SmallCheck(textFn, tipTitle, tipFn, get, set)
            local cb = CreateFrame("CheckButton", nil, UI, "UICheckButtonTemplate")
            cb:SetSize(20, 20)
            if type(cb.Text) == "table" then cb.Text:SetText("") end
            if type(cb.text) == "table" then cb.text:SetText("") end
            cb.label = kit.Text(UI, 11, 0.9, 0.9, 0.9)
            cb.label:SetJustifyV("MIDDLE")
            cb.label:SetPoint("LEFT", cb, "RIGHT", 1, 0)
            T(function() cb.label:SetText(textFn()) end)
            cb:SetScript("OnClick", function(self) set(self:GetChecked() and true or false) end)
            cb:SetScript("OnEnter", function(self)
                GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
                GameTooltip:AddLine(tipTitle(), 1, 0.82, 0)
                GameTooltip:AddLine(tipFn(), 1, 1, 1, true)
                GameTooltip:Show()
            end)
            cb:SetScript("OnLeave", GameTooltip_Hide)
            syncers[#syncers + 1] = function() cb:SetChecked(get() and true or false) end
            return cb
        end
        local quiet = SmallCheck(function() return L.QUIET_SHORT end, function() return L.QUIET_SHORT end,
            function() return L.QUIET_QUESTIE end, ns.IsQuestieQuiet, function(v) ns.ToggleQuietQuestie(v) end)
        local dots = SmallCheck(function() return L.BAG_DOTS_SHORT end, function() return L.BAG_DOTS_SHORT end,
            function() return L.BAG_DOTS end, function() return PlanDeMisionesDB.bagDots end, function(v)
                PlanDeMisionesDB.bagDots = v
                if ns.Bags then ns.Bags.Update() end
            end)
        local lore = SmallCheck(function() return "|cffe6cc80" .. L.LORE .. "|r" end, function() return L.LORE end,
            function() return L.LORE_TT end, ns.LoreOn, function(v) ns.SetLore(v) end)
        -- de derecha a izquierda: cada casilla, a la izquierda del texto de la siguiente
        local function Place()
            quiet.label:ClearAllPoints()
            quiet:ClearAllPoints()
            quiet:SetPoint("TOPRIGHT", -14 - math.ceil(quiet.label:GetStringWidth() or 80) - 1, -35)
            quiet.label:SetPoint("LEFT", quiet, "RIGHT", 1, 0)
            dots:ClearAllPoints()
            dots:SetPoint("RIGHT", quiet, "LEFT", -12 - math.ceil(dots.label:GetStringWidth() or 80), 0)
            lore:ClearAllPoints()
            lore:SetPoint("RIGHT", dots, "LEFT", -12 - math.ceil(lore.label:GetStringWidth() or 80), 0)
        end
        T(Place)
    else
        local title = (type(UI.TitleText) == "table") and UI.TitleText
        if not title then
            title = UI:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
            title:SetPoint("TOP", 0, -5)
        end
        T(function() title:SetText("|cff33ccff" .. L.ADDON_NAME .. "|r") end)

        -- Tutorial (the language is chosen in Kaballaddon: /kb opciones)
        local help = CreateFrame("Button", nil, UI, "UIPanelButtonTemplate")
        help:SetSize(70, 18)
        help:SetPoint("TOPRIGHT", -30, -3)
        T(function() help:SetText("? " .. L.TUTORIAL) end)
        help:SetScript("OnClick", function() if ns.ShowTutorial then ns.ShowTutorial() end end)
        help:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
            GameTooltip:AddLine(L.TUTORIAL_TT)
            GameTooltip:Show()
        end)
        help:SetScript("OnLeave", GameTooltip_Hide)

        -- Tabs
        UI.tabs = {}
        local tabKeys = { "GEAR", "REP", "RARE", "MINE", "WRITS" }
        -- each tab as wide as its text (it changes with the language), one after another
        local function LayoutTabs()
            local x = 12
            for _, key in ipairs(tabKeys) do
                local tb = UI.tabs[key]
                if tb then
                    local fs = tb:GetFontString()
                    local w = math.max(76, math.floor((fs and fs:GetStringWidth() or 60) + 24))
                    tb:SetWidth(w)
                    tb:ClearAllPoints()
                    tb:SetPoint("TOPLEFT", x, -30)
                    x = x + w + 4
                end
            end
        end
        for _, key in ipairs(tabKeys) do
            local tb = CreateFrame("Button", nil, UI, "UIPanelButtonTemplate")
            tb:SetSize(110, 24)
            UI.tabs[key] = tb
            T(function()
                tb:SetText(L["TAB_" .. key])
                LayoutTabs()
            end)
            tb:SetScript("OnClick", function()
                ns.char.tab = key
                UI:SyncWidgets()
                Refresh()
            end)
        end

        local dungeonBtn = CreateFrame("Button", nil, UI, "UIPanelButtonTemplate")
        dungeonBtn:SetSize(140, 24)
        dungeonBtn:SetPoint("TOPRIGHT", -12, -30)
        T(function() dungeonBtn:SetText("|cffffd100" .. L.OPEN_DUNGEON_PLAN .. "|r") end)
        dungeonBtn:SetScript("OnClick", function() if ns.ToggleDungeonPlan then ns.ToggleDungeonPlan() end end)
        -- Plan de Mazmorra is its own addon (PlanDeMazmorra): without it, no button.
        dungeonBtn:SetShown(ns.ToggleDungeonPlan ~= nil)

        -- Lore Accurate: quests that fit your race, faction and class (shared with Plan de Mazmorra)
        local lore = Check(UI, 100, function() return "|cffe6cc80" .. L.LORE .. "|r" end, ns.LoreOn, function(v) ns.SetLore(v) end)
        lore:SetPoint("LEFT", UI.tabs.WRITS, "RIGHT", 6, 0)
        lore:HookScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
            GameTooltip:AddLine(L.LORE, 1, 0.82, 0)
            GameTooltip:AddLine(L.LORE_TT, 1, 1, 1, true)
            GameTooltip:Show()
        end)
        lore:HookScript("OnLeave", GameTooltip_Hide)

    end

    BuildLeftPanel()

    -- Result list
    local list = CreateFrame("Frame", nil, UI)
    list:SetPoint("TOPLEFT", LIST_X, -64)
    list:SetPoint("BOTTOMRIGHT", -12, 34)
    UI.list = list
    if Kit() then
        Kit().InsetOn(list)
    else
        local bg = list:CreateTexture(nil, "BACKGROUND")
        bg:SetAllPoints()
        bg:SetColorTexture(0, 0, 0, 0.3)
    end
    local scroll = CreateFrame("ScrollFrame", "PlanDeMisionesScroll", list, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 4, -4)
    scroll:SetPoint("BOTTOMRIGHT", -26, 4)
    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(LIST_W, 1)
    scroll:SetScrollChild(content)
    UI.scroll, UI.content, UI.rows = scroll, content, {}

    UI.empty = list:CreateFontString(nil, "OVERLAY", "GameFontDisable")
    UI.empty:SetPoint("CENTER")
    UI.empty:SetWidth(LIST_W - 40)

    UI.status = UI:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    UI.status:SetPoint("BOTTOMLEFT", LIST_X + 2, 14)
    UI.status:SetJustifyH("LEFT")

    -- Removing it is done from Kaballaddon (Options > Modules > Remove)
    UI.status:SetWidth(W - LIST_X - 2 - 12)

    UI:SetScript("OnShow", function()
        UI:UpdateLevel()
        UI:SyncWidgets()
        ns.Refresh()
    end)

    function UI:SetStatus(text)
        self.status:SetText(text or "")
    end

    function UI:UpdateStanding()
        local fid = ns.char.faction
        if not fid or fid == 0 then
            self.standing:SetText("")
            return
        end
        local standing, cur, max = ns.FactionStanding(fid)
        if standing then
            local names = L.STANDINGS
            self.standing:SetText(L.STANDING:format(names[standing] or tostring(standing), cur or 0, max or 0))
        else
            self.standing:SetText(L.STANDING_NONE)
        end
    end

    function UI:SyncWidgets()
        for _, fn in ipairs(syncers) do fn() end
        local tab = ns.char.tab
        if tab == "GEAR" or tab == "REP" or tab == "RARE" then ns.char.goal = tab end
        for key, panel in pairs(self.panels) do panel:SetShown(key == tab) end
        self.filters:SetShown(IsSearchTab(tab))
        for key, tb in pairs(self.tabs) do
            if key == tab then tb:LockHighlight() else tb:UnlockHighlight() end
        end
        if self.kbTabs then
            local search = IsSearchTab(tab)
            self.kbTabs.Select(search and "SEARCH" or tab)
            -- «Equipo | Reputación | Raras», justo encima de lo que cambia al pulsarlos (debajo de los filtros)
            self.goalSeg:SetShown(search)
            self.goalSeg:Update()
            self.goalSeg:ClearAllPoints()
            self.goalSeg:SetPoint("TOPLEFT", self.left, "TOPLEFT", 0, -162)
        end
        self:UpdateStanding()
    end

    function UI:ApplyLanguage()
        for _, fn in ipairs(texts) do fn() end
        self:SyncWidgets()
        if self:IsShown() then ns.Refresh() end
    end

    function UI:SetResults(results, factionsSeen)
        local tab = ns.char.tab
        if tab == "REP" then
            self.factionsSeen = factionsSeen
            self.factionSelector.Sync()
            self:UpdateStanding()
        end
        local entries, lastGroup = {}, nil
        for _, r in ipairs(results) do
            if r.group ~= lastGroup then
                lastGroup = r.group
                entries[#entries + 1] = { header = (r.group == 0) and L.GROUP_NOW or L.GROUP_LEVEL:format(r.group) }
            end
            entries[#entries + 1] = { result = r }
        end
        self:SetEntries(entries, tab, (#entries == 0 and ns.index.ready and ns.HasQuestie()) and L.NO_RESULTS or nil)
    end

    -- Rows already built (headers and quests). empty: text when there is nothing to show.
    function UI:SetEntries(entries, tab, empty)
        if self.scrollTab ~= tab then
            self.scrollTab = tab
            self.scroll:SetVerticalScroll(0)
        end
        for i, entry in ipairs(entries) do
            local row = self.rows[i] or CreateRow(i)
            self.rows[i] = row
            RenderRow(row, entry, i, tab)
        end
        for i = #entries + 1, #self.rows do self.rows[i]:Hide() end
        self.content:SetHeight(math.max(1, #entries * ROW_H))
        self.empty:SetText(#entries == 0 and (empty or "") or "")
        if GameTooltip:IsShown() then
            local owner = GameTooltip:GetOwner()
            if owner and owner.result ~= nil and owner:IsMouseOver() then ShowQuestTooltip(owner) end
        end
    end

    UI:SyncWidgets()
    return UI
end

function ns.ToggleUI()
    local ui = ns.CreateUI()
    ui:SetShown(not ui:IsShown())
end

---------------------------------------------------------------------------
-- Minimap buttons: one for the quest plan, one for the dungeon plan
---------------------------------------------------------------------------
local function MinimapButton(name, iconPath, settings, title, tooltip, onLeft, onRight)
    local b = CreateFrame("Button", name, Minimap)
    b:SetSize(31, 31)
    b:SetFrameStrata("MEDIUM")
    b:SetFrameLevel(8)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b:RegisterForDrag("LeftButton")
    b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

    local icon = b:CreateTexture(nil, "BACKGROUND")
    icon:SetSize(20, 20)
    icon:SetPoint("TOPLEFT", 7, -5)
    if type(iconPath) == "function" then
        iconPath(icon)
        -- atlas icons carry a transparent margin: larger, so they fill the ring like the others
        if icon.GetAtlas and icon:GetAtlas() then
            icon:ClearAllPoints()
            icon:SetSize(30, 30)
            icon:SetPoint("CENTER", b, "TOPLEFT", 17, -15)
        end
    else
        icon:SetTexture(iconPath)
        icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    end
    local border = b:CreateTexture(nil, "OVERLAY")
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    border:SetSize(53, 53)
    border:SetPoint("TOPLEFT")

    local function place()
        local angle = math.rad(settings().angle or 200)
        local radius = (Minimap:GetWidth() / 2) + 10
        b:ClearAllPoints()
        b:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * radius, math.sin(angle) * radius)
    end
    place()

    -- Another button (another addon's, the game's or our other one) at that angle of the minimap edge?
    local function occupied(angleDeg)
        local r = (Minimap:GetWidth() / 2) + 10
        local x, y = math.cos(math.rad(angleDeg)) * r, math.sin(math.rad(angleDeg)) * r
        local mx, my = Minimap:GetCenter()
        local ms = Minimap:GetEffectiveScale()
        if not (mx and my and ms) then return false end
        local parents = { Minimap }
        if MinimapCluster then parents[#parents + 1] = MinimapCluster end
        for _, parent in ipairs(parents) do
            for _, child in ipairs({ parent:GetChildren() }) do
                if child ~= b and child ~= Minimap and child.IsShown and child:IsShown() then
                    local w, h = child:GetWidth(), child:GetHeight()
                    if w and h and w >= 14 and w <= 48 and h >= 14 and h <= 48 then
                        local cx, cy = child:GetCenter()
                        local cs = child:GetEffectiveScale()
                        if cx and cy and cs then
                            cx, cy = cx * cs / ms - mx, cy * cs / ms - my
                            if (cx - x) ^ 2 + (cy - y) ^ 2 < 28 ^ 2 then return true end
                        end
                    end
                end
            end
        end
        return false
    end

    -- Until you drag it yourself, the button looks for a free spot on the edge (by default the
    -- spyglass sat at 200 degrees and the skull at 225, on top of other addons' buttons such as Spoken's).
    local function avoidOverlap()
        local o = settings()
        if o.moved or not b:IsShown() then return end
        local start = o.angle or 200
        local ok, busy = pcall(occupied, start)
        if not ok or not busy then return end
        for k = 1, 14 do
            local a2 = (start + math.ceil(k / 2) * 24 * ((k % 2 == 1) and 1 or -1)) % 360
            local ok2, busy2 = pcall(occupied, a2)
            if ok2 and not busy2 then
                o.angle = a2
                place()
                return
            end
        end
    end
    -- other addons create their buttons on login: look a bit later
    C_Timer.After(5, avoidOverlap)
    C_Timer.After(16, avoidOverlap)

    b:SetScript("OnDragStart", function(self)
        self:SetScript("OnUpdate", function()
            local mx, my = Minimap:GetCenter()
            local scale = Minimap:GetEffectiveScale()
            local cx, cy = GetCursorPosition()
            cx, cy = cx / scale, cy / scale
            local atan2 = math.atan2 or math.atan
            settings().angle = math.deg(atan2(cy - my, cx - mx))
            place()
        end)
    end)
    b:SetScript("OnDragStop", function(self)
        self:SetScript("OnUpdate", nil)
        settings().moved = true
    end)
    b:SetScript("OnClick", function(_, button)
        if button == "RightButton" then onRight() else onLeft() end
    end)
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:AddLine(title())
        GameTooltip:AddLine(tooltip(), 1, 1, 1)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", GameTooltip_Hide)
    b:SetShown(not settings().hide)
    return b
end

ns.MakeMinimapButton = MinimapButton

-- Clic derecho en un botón de plan: su página en Kaballaddon (/kb). Sin Kaballaddon, fallback().
function ns.OpenKbPage(key, fallback)
    local K = rawget(_G, "Kaballaddon")
    if K and K.ShowMain then K.ShowMain(key) elseif fallback then fallback() end
end

function ns.CreateMinimapButton()
    if ns.minimapButton or not Minimap then return end
    ns.minimapButton = MinimapButton("PlanDeMisionesMinimapButton", "Interface\\Icons\\INV_Misc_Spyglass_02",
        function() return PlanDeMisionesDB.minimap end,
        function() return "|cff33ccff" .. L.ADDON_NAME .. "|r" end,
        function() return L.MINIMAP_TT end,
        ns.ToggleUI, function() ns.OpenKbPage("misiones", ns.ToggleUI) end)
    -- The skull (Plan de Mazmorra) is created by the PlanDeMazmorra addon.
    if ns.CreateDungeonMinimapButton then ns.CreateDungeonMinimapButton() end
end

-- Show or hide the spyglass (/pdm minimap, or the Kaballaddon module page).
function ns.SetMinimapShown(show)
    PlanDeMisionesDB.minimap.hide = not show
    if ns.minimapButton then ns.minimapButton:SetShown(show) end
    ns.Print(show and L.MINIMAP_ON or L.MINIMAP_OFF)
end

-- Role or Lore Accurate changed (here, in Plan de Mazmorra, Plan de Equipo or the Kaballaddon page)
local function Changed()
    if UI then
        UI:SyncWidgets()
        if UI:IsShown() then ns.RequestRefresh(0.05) end
    end
end
ns.Listen("role", Changed)
ns.Listen("lore", Changed)
