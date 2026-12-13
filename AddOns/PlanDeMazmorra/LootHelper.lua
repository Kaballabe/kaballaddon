local ADDON = ...
-- Plan de Mazmorra shares Plan de Misiones' namespace (its Questie access, items, scoring, filters, waypoints).
local ns = PlanDeMisiones
local L, D = ns.L, ns.Data

-- Interesting Drop Helper: advice (Need / Greed / Pass) for group loot rolls. It never rolls by itself.

local HELPER_DEFAULTS = { enabled = true, upgrade = true, minPct = 5, party = true }

function ns.HelperSettings()
    local c = ns.char
    if not c then return HELPER_DEFAULTS end
    c.helper = c.helper or {}
    for k, v in pairs(HELPER_DEFAULTS) do
        if c.helper[k] == nil then c.helper[k] = v end
    end
    return c.helper
end

local PRIMARY = { STR = true, AGI = true, INT = true, SPI = true, STA = true }

-- How well an item suits a class, comparable between classes (score / weight of its main stat).
-- role: yours for you (a Shadow priest is not a healer), false (generic) for party members.
local function ClassFit(stats, classFile, role)
    local w
    if role == false or role == nil then w = D.WEIGHTS[classFile] else w = ns.RoleWeights(classFile, role) end
    if not w then return 0 end
    local all, maxW = {}, 0
    for k, v in pairs(w) do
        all[k] = true
        if PRIMARY[k] and v > maxW then maxW = v end
    end
    local score = ns.Score(stats, classFile, all, role or false) or 0
    return score / ((maxW > 0) and maxW or 1)
end

local function GroupClasses()
    local out = {}
    local n = (GetNumSubgroupMembers and GetNumSubgroupMembers()) or 0
    for i = 1, math.min(n, 4) do
        local unit = "party" .. i
        if UnitExists(unit) then
            local _, file = UnitClass(unit)
            local lvl = UnitLevel(unit)
            if file then
                out[#out + 1] = { name = UnitName(unit) or unit, class = file, level = (lvl and lvl > 0) and lvl or UnitLevel("player") }
            end
        end
    end
    return out
end

-- Advice for an item: "NEED" | "GREED" | "PASS" (or nil for things the rules don't cover), reason text.
-- canNeed = false when the roll does not allow Need.
function ns.LootAdvice(itemId, link, canNeed)
    local h = ns.HelperSettings()
    local info = ns.GetItem(itemId)
    if link and not info.link then info.link = link end
    local stats = (link and ns.ReadStats(link)) or info.stats
    if info.equipLoc == "" or not D.INV_SLOTS[info.equipLoc] then return nil end
    if not stats then return nil, L.HELPER_LOADING end

    local _, myClass = UnitClass("player")
    local level = UnitLevel("player")
    if not ns.CanUse(myClass, info, level, "ANY") then
        -- Not for you: leave it to a party member who wears it, otherwise greed it to sell.
        if h.party then
            for _, m in ipairs(GroupClasses()) do
                if ns.CanUse(m.class, info, m.level, "AUTO") and ClassFit(stats, m.class) > 0 then
                    return "PASS", L.HELPER_LEAVE_FOR:format(m.name, ns.ClassName(m.class))
                end
            end
        end
        return "GREED", L.HELPER_CANT_USE
    end
    local mainArmor = ns.CanUse(myClass, info, level, "AUTO")

    local selected = ns.char and ns.char.statsByClass and ns.char.statsByClass[myClass]
    local myRole = ns.RoleFor(myClass) or false
    if type(selected) ~= "table" or not next(selected) then
        selected = (myRole and ns.RoleWeights(myClass, myRole)) or D.WEIGHTS[myClass] or {}
    end
    local score = ns.Score(stats, myClass, selected, myRole) or 0
    if score <= 0 then return "GREED", L.HELPER_NO_STATS end

    local advice, reason
    if h.upgrade and ns.EquippedScore then -- comparar con lo puesto es de Plan de Equipo
        local equipped = ns.EquippedScore(info.equipLoc, myClass, selected, myRole) or 0
        if equipped <= 0 then
            advice, reason = "NEED", L.HELPER_EMPTY_SLOT
        else
            local pct = (score - equipped) / equipped * 100
            if pct >= (h.minPct or 0) then
                advice, reason = "NEED", L.HELPER_UPGRADE:format(pct)
            elseif pct >= 0 then
                advice, reason = "GREED", L.HELPER_SMALL:format(pct, h.minPct or 0)
            else
                advice, reason = "GREED", L.HELPER_WORSE:format(-pct)
            end
        end
    else
        advice, reason = "NEED", L.HELPER_USABLE
    end
    if advice == "NEED" and not mainArmor then
        advice, reason = "GREED", L.HELPER_NOT_MAIN_ARMOR
    end
    if info.reqLevel and info.reqLevel > level and advice == "NEED" then
        reason = reason .. " " .. L.HELPER_LATER:format(info.reqLevel)
    end

    -- Respect the group: someone whose class it clearly suits better gets it.
    if advice == "NEED" and h.party then
        local mine = ClassFit(stats, myClass, myRole)
        local best, bestFit
        for _, m in ipairs(GroupClasses()) do
            if m.class ~= myClass and ns.CanUse(m.class, info, m.level, "AUTO") then
                local fit = ClassFit(stats, m.class, false)
                if fit > mine * 1.3 and (not bestFit or fit > bestFit) then best, bestFit = m, fit end
            end
        end
        if best then
            advice = "GREED"
            reason = L.HELPER_BETTER_FOR:format(best.name, ns.ClassName(best.class))
        end
    end

    if advice == "NEED" and canNeed == false then advice = "GREED" end
    return advice, reason
end

local COLORS = { NEED = "ff40ff40", GREED = "ffffd100", PASS = "ffff6060" }
function ns.AdviceText(advice)
    if not advice then return "" end
    return "|c" .. COLORS[advice] .. L["HELPER_" .. advice] .. "|r"
end

---------------------------------------------------------------------------
-- Label on the game's roll window
---------------------------------------------------------------------------
local overlays = {}

local function RollFrame(rollID)
    for i = 1, (NUM_GROUP_LOOT_FRAMES or 4) do
        local f = _G["GroupLootFrame" .. i]
        if f and f:IsShown() and f.rollID == rollID then return f end
    end
    local container = rawget(_G, "GroupLootContainer")
    if container and type(container.rollFrames) == "table" then
        for _, f in pairs(container.rollFrames) do
            if type(f) == "table" and f.rollID == rollID and f.IsShown and f:IsShown() then return f end
        end
    end
    return nil
end

local function RollButton(frame, advice)
    local name = frame.GetName and frame:GetName()
    if advice == "NEED" then return frame.NeedButton or (name and _G[name .. "RollButton"]) end
    if advice == "GREED" then return frame.GreedButton or (name and _G[name .. "GreedButton"]) end
    return frame.PassButton or (name and _G[name .. "PassButton"])
end

local function GetOverlay()
    for _, o in ipairs(overlays) do
        if not o:IsShown() then return o end
    end
    local o = CreateFrame("Frame", nil, UIParent)
    o:SetSize(260, 34)
    o:SetFrameStrata("DIALOG")
    local bg = o:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(0, 0, 0, 0.75)
    o.title = o:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    o.title:SetPoint("TOPLEFT", 6, -4)
    o.reason = o:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    o.reason:SetPoint("TOPLEFT", o.title, "BOTTOMLEFT", 0, -2)
    o.reason:SetPoint("RIGHT", -6, 0)
    o.reason:SetJustifyH("LEFT")
    o.reason:SetWordWrap(false)
    o.glow = CreateFrame("Frame", nil, UIParent)
    o.glow:SetFrameStrata("DIALOG")
    local g = o.glow:CreateTexture(nil, "OVERLAY")
    g:SetTexture("Interface\\Buttons\\CheckButtonHilight")
    g:SetBlendMode("ADD")
    g:SetAllPoints()
    o.glow:Hide()
    o:SetScript("OnUpdate", function(self)
        local a = self.anchor
        if not a or not a:IsShown() or a.rollID ~= self.rollID then
            self:Hide()
            self.glow:Hide()
        end
    end)
    o:Hide()
    overlays[#overlays + 1] = o
    return o
end

local function ShowAdvice(rollID, tries)
    local h = ns.HelperSettings()
    if not h.enabled then return end
    local link = GetLootRollItemLink and GetLootRollItemLink(rollID)
    if not link then return end
    local itemId = tonumber(link:match("item:(%d+)"))
    if not itemId then return end
    local canNeed = true
    if GetLootRollItemInfo then
        local info = { GetLootRollItemInfo(rollID) }
        if info[6] == false then canNeed = false end
    end
    local advice, reason = ns.LootAdvice(itemId, link, canNeed)
    if not advice then return end

    local frame = RollFrame(rollID)
    if not frame then
        if (tries or 0) < 5 then
            C_Timer.After(0.2, function() ShowAdvice(rollID, (tries or 0) + 1) end)
        else
            ns.Print(("%s %s: %s"):format(link, ns.AdviceText(advice), reason or ""))
        end
        return
    end
    local o = GetOverlay()
    o.anchor, o.rollID = frame, rollID
    o:ClearAllPoints()
    o:SetPoint("BOTTOMLEFT", frame, "TOPLEFT", 0, 2)
    o:SetWidth(math.max(220, frame:GetWidth() or 0))
    o.title:SetText("|cff33ccff" .. L.HELPER_TITLE .. ":|r " .. ns.AdviceText(advice))
    o.reason:SetText(reason or "")
    o:Show()
    local button = RollButton(frame, advice)
    if button and button.IsShown and button:IsShown() then
        o.glow:ClearAllPoints()
        o.glow:SetPoint("TOPLEFT", button, "TOPLEFT", -4, 4)
        o.glow:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", 4, -4)
        o.glow:Show()
    else
        o.glow:Hide()
    end
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("START_LOOT_ROLL")
ev:SetScript("OnEvent", function(_, _, rollID)
    if rollID then C_Timer.After(0.05, function() ShowAdvice(rollID, 0) end) end
end)
ns.ShowLootAdvice = ShowAdvice

---------------------------------------------------------------------------
-- Settings panel ("Interesting Drop Helper"), opened from the Dungeon Plan
---------------------------------------------------------------------------
local P
local ptexts = {}
local function PT(fn) ptexts[#ptexts + 1] = fn; fn() end

local function PanelCheck(parent, y, textFn, key)
    local cb = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
    cb:SetSize(22, 22)
    cb:SetPoint("TOPLEFT", 12, y)
    if type(cb.Text) == "table" then cb.Text:SetText("") end
    if type(cb.text) == "table" then cb.text:SetText("") end
    local fs = cb:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    fs:SetPoint("LEFT", cb, "RIGHT", 2, 1)
    fs:SetWidth(240)
    fs:SetJustifyH("LEFT")
    PT(function() fs:SetText(textFn()) end)
    cb:SetScript("OnClick", function(self)
        ns.HelperSettings()[key] = self:GetChecked() and true or false
        P:Sync()
        if ns.UpdateHelperButton then ns.UpdateHelperButton() end
    end)
    cb.key = key
    return cb
end

function ns.ToggleHelperPanel(anchor)
    if not P then
        P = CreateFrame("Frame", "PlanDeMisionesHelperFrame", UIParent, "BasicFrameTemplateWithInset")
        P:SetSize(300, 218)
        ns.Skin(P)
        P:SetFrameStrata("HIGH")
        P:SetToplevel(true)
        P:SetClampedToScreen(true)
        P:EnableMouse(true)
        tinsert(UISpecialFrames, "PlanDeMisionesHelperFrame")
        local K = rawget(_G, "Kaballaddon")
        local look = type(K) == "table" and K.Kit
        if look then
            -- same look as the other plans: icon + gold title, gold line below
            local head = look.Header(P, L.HELPER_TITLE, { setIcon = ns.SetDungeonTexture, size = 18, rule = -27, textSize = 13 })
            PT(function() head.title:SetText(L.HELPER_TITLE) end)
        else
            local title = (type(P.TitleText) == "table") and P.TitleText
            if not title then
                title = P:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
                title:SetPoint("TOP", 0, -5)
            end
            PT(function() title:SetText("|cffffd100" .. L.HELPER_TITLE .. "|r") end)
        end

        P.checks = {
            PanelCheck(P, -30, function() return L.HELPER_OPT_ENABLED end, "enabled"),
            PanelCheck(P, -56, function() return L.HELPER_OPT_UPGRADE end, "upgrade"),
            PanelCheck(P, -112, function() return L.HELPER_OPT_PARTY end, "party"),
        }

        P.pctText = P:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        P.pctText:SetPoint("TOPLEFT", 40, -82)
        local s = CreateFrame("Slider", nil, P)
        P.pct = s
        s:SetOrientation("HORIZONTAL")
        s:SetSize(120, 14)
        s:SetPoint("LEFT", P.pctText, "RIGHT", 10, 0)
        s:SetMinMaxValues(0, 50)
        s:SetValueStep(1)
        if s.SetObeyStepOnDrag then s:SetObeyStepOnDrag(true) end
        local track = s:CreateTexture(nil, "BACKGROUND")
        track:SetPoint("LEFT", 6, 0)
        track:SetPoint("RIGHT", -6, 0)
        track:SetHeight(5)
        track:SetColorTexture(0.25, 0.25, 0.25, 0.9)
        s:SetThumbTexture("Interface\\Buttons\\UI-SliderBar-Button-Horizontal")
        s:SetScript("OnValueChanged", function(_, v)
            ns.HelperSettings().minPct = math.floor(v + 0.5)
            P.pctText:SetText(L.HELPER_OPT_MINPCT:format(ns.HelperSettings().minPct))
        end)

        P.note = P:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        P.note:SetPoint("TOPLEFT", 14, -142)
        P.note:SetPoint("RIGHT", -12, 0)
        P.note:SetJustifyH("LEFT")
        PT(function() P.note:SetText(L.HELPER_NOTE) end)

        function P:Sync()
            local h = ns.HelperSettings()
            for _, cb in ipairs(self.checks) do cb:SetChecked(h[cb.key] and true or false) end
            self.pct:SetValue(h.minPct or 0)
            self.pctText:SetText(L.HELPER_OPT_MINPCT:format(h.minPct or 0))
            local on = h.enabled and h.upgrade and ns.EquippedScore and true or false
            if not ns.EquippedScore then self.checks[2]:Hide(); self.pct:Hide(); self.pctText:Hide() end -- sin Plan de Equipo no se compara con lo puesto
            self.pct:SetAlpha(on and 1 or 0.4)
            self.pctText:SetAlpha(on and 1 or 0.4)
            if ns.DungeonUI and ns.DungeonUI:IsShown() then ns.DungeonUI:RenderDetail() end
        end
        function P:ApplyLanguage()
            for _, fn in ipairs(ptexts) do fn() end
            self:Sync()
        end
        P:SetScript("OnShow", function(self) self:Sync() end)
        P:Hide()
    end
    if P:IsShown() then
        P:Hide()
        return
    end
    P:ClearAllPoints()
    if anchor then P:SetPoint("TOPLEFT", anchor, "TOPRIGHT", 2, 0) else P:SetPoint("CENTER") end
    P:Show()
end

function ns.HelperPanel() return P end
