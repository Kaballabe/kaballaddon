local ADDON = ...
local ns = PlanDeMisiones
local E = ns.Equipo
local T = E.T

local W, H = 820, 540
local LEFT_W = 360
local ROW_H = 24
local DROW_H = 22
local DOT = { 0.72, 0.3, 1 }   -- purple

local F
local texts = {}
local function TX(fn) texts[#texts + 1] = fn; fn() end
local function Kit() return ns.UIKit or {} end

local function QualityHex(q)
    local c = ITEM_QUALITY_COLORS and q and ITEM_QUALITY_COLORS[q]
    if c then return ("%02x%02x%02x"):format(c.r * 255, c.g * 255, c.b * 255) end
    return "ffffff"
end

-- A round purple dot with a dark rim (circle mask over plain color, works on any client)
local CIRCLE = "Interface\\CharacterFrame\\TempPortraitAlphaMask"
local function MakeDot(parent, size)
    local holder = CreateFrame("Frame", nil, parent)
    holder:SetSize(size, size)
    holder:SetFrameLevel(parent:GetFrameLevel() + 5)
    local rim = holder:CreateTexture(nil, "OVERLAY", nil, 6)
    rim:SetAllPoints()
    rim:SetColorTexture(0, 0, 0, 0.9)
    local dot = holder:CreateTexture(nil, "OVERLAY", nil, 7)
    dot:SetPoint("TOPLEFT", 2, -2)
    dot:SetPoint("BOTTOMRIGHT", -2, 2)
    dot:SetColorTexture(DOT[1], DOT[2], DOT[3], 1)
    if holder.CreateMaskTexture then
        local m1 = holder:CreateMaskTexture()
        m1:SetAllPoints(rim)
        m1:SetTexture(CIRCLE, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        rim:AddMaskTexture(m1)
        local m2 = holder:CreateMaskTexture()
        m2:SetAllPoints(dot)
        m2:SetTexture(CIRCLE, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        dot:AddMaskTexture(m2)
    end
    holder:Hide()
    return holder
end

local function ReasonText(e)
    if not e or not e.marked then return nil end
    if e.reason == "EMPTY" then return T("casilla vacía: cualquier cosa es mejor", "empty slot: anything is better") end
    if e.reason == "BELOW" then
        return (T("por debajo de la media de tu equipo (%d%%)", "below your gear's average (%d%%)")):format(E.Percent(e) or 0)
    end
    return T("la pieza más floja de tu equipo", "the weakest piece you wear")
end
E.ReasonText = ReasonText

---------------------------------------------------------------------------
-- Character sheet: purple dot on the pieces to improve, Ctrl+click = where to find upgrades
---------------------------------------------------------------------------
local hooked = false
local dressShown

function E.RefreshDots()
    local list = E.Evaluate()
    local show = E.Settings().dots
    for _, e in ipairs(list) do
        local b = _G[e.slot.button]
        if b then
            if not b.kbEquipoDot then
                b.kbEquipoDot = MakeDot(b, 14)
                b.kbEquipoDot:SetPoint("TOPRIGHT", 3, 3)
            end
            b.kbEquipoDot:SetShown(show and e.marked or false)
        end
    end
    if F and F:IsShown() then F:Render() end
end

-- Our lines on the slot tooltip. The game redraws that tooltip all the time while the mouse is on the
-- slot (PaperDollItemSlotButton_OnUpdate -> _OnEnter), which wiped our lines right after showing them:
-- they are added again after every redraw, never twice.
local MARK_ES = "Ctrl+clic: dónde conseguir una mejora (Plan de Equipo)"
local MARK_EN = "Ctrl+click: where to get an upgrade (Gear Plan)"
local SLOT_BY_BUTTON = {}
local function HasOurLines()
    local n = GameTooltip.NumLines and GameTooltip:NumLines() or 0
    for i = n, 1, -1 do
        local fs = _G["GameTooltipTextLeft" .. i]
        local t = fs and fs.GetText and fs:GetText()
        if t == MARK_ES or t == MARK_EN then return true end
    end
    return false
end

local function AddSlotLines(b)
    local s = b and SLOT_BY_BUTTON[b]
    if not s or not GameTooltip:IsOwned(b) or HasOurLines() then return end
    local e = E.byInv and E.byInv[s.inv]
    GameTooltip:AddLine(" ")
    if e and e.marked then
        GameTooltip:AddLine("|cffb84dff" .. T("Plan de Equipo", "Gear Plan") .. ":|r " .. ReasonText(e), 1, 1, 1, true)
    elseif e and e.empty and e.skipWhy == "TWOHAND" then
        GameTooltip:AddLine("|cffb84dff" .. T("Plan de Equipo", "Gear Plan") .. ":|r "
            .. T("llevas un arma a dos manos", "you wield a two-handed weapon"), 0.8, 0.8, 0.8, true)
    end
    GameTooltip:AddLine(T(MARK_ES, MARK_EN), 0.7, 0.5, 1)
    GameTooltip:Show()
end
E.AddSlotLines = AddSlotLines

local function HookSlots()
    if hooked then return end
    hooked = true
    if type(rawget(_G, "PaperDollItemSlotButton_OnEnter")) == "function" then
        hooksecurefunc("PaperDollItemSlotButton_OnEnter", function(self) AddSlotLines(self) end)
    end
    for _, s in ipairs(E.SLOTS) do
        local b = _G[s.button]
        if b then SLOT_BY_BUTTON[b] = s end
        if b and b.HookScript then
            b:HookScript("PreClick", function()
                dressShown = DressUpFrame and DressUpFrame:IsShown()
            end)
            b:HookScript("OnClick", function(self)
                if IsControlKeyDown() and not IsShiftKeyDown() and not IsAltKeyDown() then
                    -- Ctrl+click is the game's "try on": we use it for Plan de Equipo, so close the try-on it opened
                    if DressUpFrame and DressUpFrame:IsShown() and not dressShown then
                        if HideUIPanel then pcall(HideUIPanel, DressUpFrame) else DressUpFrame:Hide() end
                    end
                    E.Open(s.inv)
                end
            end)
            b:HookScript("OnEnter", function(self) AddSlotLines(self) end)
        end
    end
    -- a small button on the character sheet
    local parent = rawget(_G, "PaperDollFrame") or rawget(_G, "CharacterFrame")
    local head = rawget(_G, "CharacterHeadSlot")
    if parent and head then
        local btn = CreateFrame("Button", "PlanDeEquipoCharButton", parent)
        btn:SetSize(22, 22)
        btn:SetPoint("TOPLEFT", head, "TOPRIGHT", 8, 0)
        btn:SetNormalTexture(ns.EQUIPO_ICON)
        btn:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
        btn:SetScript("OnClick", function() E.Toggle() end)
        btn:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:AddLine(T("Plan de Equipo", "Gear Plan"), 1, 0.82, 0)
            GameTooltip:AddLine(T("Qué pieza mejorar y dónde conseguirla. Ctrl+clic en una pieza: sus mejoras.",
                "Which piece to improve and where to get it. Ctrl+click a piece: its upgrades."), 1, 1, 1, true)
            GameTooltip:Show()
        end)
        btn:SetScript("OnLeave", GameTooltip_Hide)
    end
    if CharacterFrame and CharacterFrame.HookScript then
        CharacterFrame:HookScript("OnShow", function() E.RefreshDots() end)
    end
end

---------------------------------------------------------------------------
-- Window
---------------------------------------------------------------------------
local function SavePosition(frame)
    local point, _, relPoint, x, y = frame:GetPoint()
    PlanDeMisionesDB.equipoPos = { point, relPoint, x, y }
end

local function Radio(parent, textFn, value)
    local cb = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
    cb:SetSize(22, 22)
    cb.text = cb:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    cb.text:SetPoint("LEFT", cb, "RIGHT", 2, 1)
    TX(function() cb.text:SetText(textFn()) end)
    cb.value = value
    cb:SetScript("OnClick", function()
        E.Settings().mode = value
        E.RefreshDots()
    end)
    return cb
end

local function CreateSlotRow(parent, i)
    local row = CreateFrame("Button", nil, parent)
    row:SetSize(LEFT_W - 8, ROW_H)
    row:SetPoint("TOPLEFT", 4, -(i - 1) * ROW_H)
    row.bg = row:CreateTexture(nil, "BACKGROUND")
    row.bg:SetAllPoints()
    row.sel = row:CreateTexture(nil, "BORDER")
    row.sel:SetAllPoints()
    row.sel:SetColorTexture(0.72, 0.3, 1, 0.18)
    row.sel:Hide()
    local hl = row:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(1, 1, 1, 0.08)
    row.dot = MakeDot(row, 12)
    row.dot:SetPoint("LEFT", 2, 0)
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(20, 20)
    row.icon:SetPoint("LEFT", 16, 0)
    row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    row.slotText = row:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    row.slotText:SetPoint("LEFT", 40, 0)
    row.slotText:SetWidth(82)
    row.slotText:SetJustifyH("LEFT")
    row.slotText:SetWordWrap(false)
    row.name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.name:SetPoint("LEFT", 124, 0)
    row.name:SetWidth(170)
    row.name:SetJustifyH("LEFT")
    row.name:SetWordWrap(false)
    row.right = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.right:SetPoint("RIGHT", -4, 0)
    row.right:SetWidth(56)
    row.right:SetJustifyH("RIGHT")
    row:SetScript("OnClick", function(self)
        if self.entry then F:Select(self.entry.slot.inv) end
    end)
    row:SetScript("OnEnter", function(self)
        local e = self.entry
        if not e then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        if e.link then GameTooltip:SetHyperlink(e.link) else GameTooltip:AddLine(E.SlotName(e.slot), 1, 0.82, 0) end
        GameTooltip:AddLine(" ")
        if e.empty then
            GameTooltip:AddLine(e.skipWhy == "TWOHAND" and T("Vacía: llevas un arma a dos manos.", "Empty: you wield a two-handed weapon.")
                or e.skip and T("Vacía (a tu nivel aún no suele haber nada para aquí).", "Empty (nothing usual for it at your level yet).")
                or T("Vacía.", "Empty."), 0.8, 0.8, 0.8, true)
        elseif e.value then
            GameTooltip:AddLine((T("Nivel de objeto %d · %d%% de la media de tu equipo", "Item level %d · %d%% of your gear's average")):format(e.ilvl or 0, E.Percent(e) or 0), 0.8, 0.8, 0.8)
            if e.fit then
                GameTooltip:AddLine((T("Stats que le van a tu clase: %d%%", "Stats that suit your class: %d%%")):format(math.floor(e.fit * 100 + 0.5)), 0.8, 0.8, 0.8)
            end
        end
        if e.marked then GameTooltip:AddLine("|cffb84dff" .. ReasonText(e) .. "|r", 1, 1, 1, true) end
        GameTooltip:AddLine(T("Clic: dónde conseguir una mejora.", "Click: where to get an upgrade."), 0.7, 0.7, 0.7)
        GameTooltip:Show()
    end)
    row:SetScript("OnLeave", GameTooltip_Hide)
    return row
end

local function CreateDetailRow(parent, i)
    local row = CreateFrame("Button", nil, parent)
    row:SetHeight(DROW_H)
    row:SetPoint("TOPLEFT", 0, -(i - 1) * DROW_H)
    row:SetPoint("RIGHT", parent, "RIGHT")
    row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    row.bg = row:CreateTexture(nil, "BACKGROUND")
    row.bg:SetAllPoints()
    local hl = row:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(1, 1, 1, 0.08)
    local ib = CreateFrame("Button", nil, row)
    ib:SetSize(18, 18)
    ib:SetPoint("LEFT", 15, 0)
    ib.border = ib:CreateTexture(nil, "BACKGROUND")
    ib.border:SetPoint("TOPLEFT", -1, 1)
    ib.border:SetPoint("BOTTOMRIGHT", 1, -1)
    ib.tex = ib:CreateTexture(nil, "ARTWORK")
    ib.tex:SetAllPoints()
    ib.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    ib:SetScript("OnEnter", function(self)
        if self.data and Kit().ShowItemTooltip then Kit().ShowItemTooltip(self) end
    end)
    ib:SetScript("OnLeave", GameTooltip_Hide)
    ib:SetScript("OnClick", function(self)
        local info = self.data and self.data.info
        if info and IsModifiedClick("CHATLINK") and info.link then ChatEdit_InsertLink(info.link)
        elseif info and IsModifiedClick("DRESSUP") and DressUpItemLink and info.link then DressUpItemLink(info.link)
        else row:Click() end
    end)
    row.icon = ib
    -- ^ - v: si la pieza mejora, deja igual o empeora el % de ese hueco
    local tr = CreateFrame("Frame", nil, row)
    tr:SetSize(12, DROW_H)
    tr:SetPoint("LEFT", 1, 0)
    tr:EnableMouse(true)
    tr.text = tr:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    tr.text:SetPoint("CENTER")
    tr:SetScript("OnEnter", function(self)
        if not self.kind then return end
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        local head = (self.kind == "up" and T("Mejora este hueco", "Improves this slot"))
            or (self.kind == "same" and T("Más o menos igual que lo que llevas", "About the same as what you wear"))
            or T("Empeora este hueco", "Makes this slot worse")
        GameTooltip:AddLine(head, 1, 0.82, 0)
        if self.newPct then
            GameTooltip:AddLine(self.nowPct and (T("Con esta pieza: %d%% (ahora %d%%)", "With this piece: %d%% (now %d%%)")):format(self.newPct, self.nowPct)
                or (T("Con esta pieza: %d%% (ahora vacío)", "With this piece: %d%% (now empty)")):format(self.newPct), 1, 1, 1)
        end
        GameTooltip:AddLine(T("El % es el de la izquierda: nivel de objeto, calidad y stats de tu clase.",
            "The % is the one on the left: item level, quality and stats for your class."), 0.7, 0.7, 0.7, true)
        GameTooltip:Show()
    end)
    tr:SetScript("OnLeave", GameTooltip_Hide)
    row.trend = tr
    row.skull = row:CreateTexture(nil, "ARTWORK")
    row.skull:SetSize(14, 14)
    row.skull:SetPoint("LEFT", 37, 0)
    if ns.SetDungeonTexture then ns.SetDungeonTexture(row.skull)
    else
        row.skull:SetTexture(ns.DUNGEON_ICON or "Interface\\Icons\\INV_Misc_Bone_HumanSkull_01")
        row.skull:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    end
    row.skull:Hide()
    row.text = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.text:SetPoint("LEFT", 38, 0)
    row.text:SetWidth(232)
    row.text:SetJustifyH("LEFT")
    row.text:SetWordWrap(false)
    row.right = row:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    row.right:SetPoint("RIGHT", -4, 0)
    row.right:SetWidth(150)
    row.right:SetJustifyH("RIGHT")
    row.right:SetWordWrap(false)
    row.header = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    row.header:SetPoint("LEFT", 4, 0)
    row.header:SetPoint("RIGHT", -4, 0)
    row.header:SetJustifyH("LEFT")
    row.header:SetWordWrap(false)
    row:SetScript("OnClick", function(self, button)
        if self.craft then
            local c = self.craft
            if c.known then
                local K = rawget(_G, "Kaballaddon")
                local o = K and K.Module and K.Module("oficios")
                if o and o.open then o.open() end
            elseif c.nobody then
                E.AskBoard(c)
            elseif c.guild and c.guild[1] and not (button == "RightButton" and c.go) then
                E.AskGuildCraft(c, IsShiftKeyDown and IsShiftKeyDown())
            elseif c.go then
                c.go()
            end
        elseif self.quest then
            ns.GoTo(self.quest.qid, button == "RightButton" and "end" or "start")
        elseif self.dungeon and ns.OpenDungeonPlan then
            ns.OpenDungeonPlan(self.dungeon)
        end
    end)
    row:SetScript("OnEnter", function(self)
        if self.craft then
            local c = self.craft
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:AddLine(c.name or "?", 1, 0.82, 0)
            GameTooltip:AddLine(c.prof or "", 0.8, 0.8, 0.8)
            if c.nobody then
                GameTooltip:AddLine(T("Ni tú ni nadie de la hermandad sabe hacerla todavía.", "Neither you nor anyone in your guild can make it yet."), 1, 0.6, 0.25, true)
                GameTooltip:AddLine(c.priceText and (T("En la subasta: %s", "At the auction house: %s")):format(c.priceText)
                    or T("Sin precio de la subasta (no se ha visto).", "No auction price (not seen yet)."), 1, 1, 1)
                if (c.skill or 0) > 1 then GameTooltip:AddLine((T("Pide %d en %s.", "Needs %d in %s.")):format(c.skill, c.prof or ""), 0.8, 0.8, 0.8) end
            elseif c.known then
                GameTooltip:AddLine(T("Ya sabes hacerla.", "You already know how to make it."), 0.25, 1, 0.25)
                if c.missing and #c.missing > 0 then
                    local parts = {}
                    for _, m in ipairs(c.missing) do parts[#parts + 1] = m.n .. " " .. (m.name or "?") end
                    GameTooltip:AddLine(T("Te falta: ", "You're missing: ") .. table.concat(parts, ", "), 1, 0.6, 0.25, true)
                elseif (c.canMake or 0) > 0 then
                    GameTooltip:AddLine((T("Con lo que llevas puedes hacer %d.", "You can make %d with what you carry.")):format(c.canMake), 1, 1, 1)
                end
            else
                if c.guild and c.guild[1] then
                    GameTooltip:AddLine(T("Te lo puede hacer alguien de la hermandad:", "A guildmate can make it for you:"), 0.4, 0.8, 1)
                    for i, g in ipairs(c.guild) do
                        if i > 6 then
                            GameTooltip:AddLine((T("y %d más", "and %d more")):format(#c.guild - 6), 0.7, 0.7, 0.7)
                            break
                        end
                        GameTooltip:AddLine("  " .. E.CrafterText(g), 1, 1, 1)
                    end
                    if c.source then GameTooltip:AddLine(T("O apréndela tú:", "Or learn it yourself:"), 1, 0.69, 0.25) end
                end
                if c.source and c.source.text then GameTooltip:AddLine(c.source.text, 1, 1, 1, true) end
                if c.source and (c.skill or 0) > (c.rank or 0) then
                    GameTooltip:AddLine((T("Pide %d en %s (tienes %d).", "Needs %d in %s (you have %d).")):format(c.skill, c.prof or "", c.rank or 0), 1, 0.6, 0.25)
                end
            end
            if c.costText then GameTooltip:AddLine((T("Materiales: unos %s.", "Materials: about %s.")):format(c.costText), 0.8, 0.8, 0.8) end
            if c.nobody then
                GameTooltip:AddLine(T("Clic: pedirlo en el Tablón (Plan de Encargos), por si alguien la aprende.", "Click: ask on the board (Request Plan), in case someone learns it."), 0.7, 0.7, 0.7, true)
            elseif c.known then
                GameTooltip:AddLine(T("Clic: abre Plan de Oficios.", "Click: open Profession Plan."), 0.7, 0.7, 0.7)
            elseif c.guild and c.guild[1] then
                GameTooltip:AddLine(T("Clic: pedirlo en Plan de Encargos.", "Click: request it in Request Plan."), 0.7, 0.7, 0.7)
                GameTooltip:AddLine((T("Mayús+clic: susurrar a %s.", "Shift+click: whisper %s.")):format(c.guild[1].name), 0.7, 0.7, 0.7)
                if c.go then GameTooltip:AddLine(T("Clic derecho: flecha a donde se aprende.", "Right-click: waypoint to where it's learnt."), 0.7, 0.7, 0.7) end
            elseif c.go then
                GameTooltip:AddLine(T("Clic: flecha a donde se aprende.", "Click: waypoint to where it's learnt."), 0.7, 0.7, 0.7)
            end
            GameTooltip:Show()
        elseif self.quest and Kit().ShowQuestTooltip then
            self.result = self.quest
            Kit().ShowQuestTooltip(self)
            GameTooltip:AddLine(T("Clic: flecha al siguiente paso (coger, hacer o entregar). Clic derecho: dónde se entrega.", "Click: waypoint to the next step (pick up, do or turn in). Right-click: where it's turned in."), 0.7, 0.7, 0.7)
            GameTooltip:Show()
        elseif self.dungeon then
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:AddLine(ns.DungeonName(self.dungeon), 1, 0.82, 0)
            local src = self.loot and self.loot.sources and self.loot.sources[1]
            if src and ns.LootSourceText then GameTooltip:AddLine(ns.LootSourceText(src, true), 1, 1, 1) end
            GameTooltip:AddLine(T("Clic: abre la mazmorra en Plan de Mazmorra.", "Click: open the dungeon in Dungeon Plan."), 0.7, 0.7, 0.7)
            GameTooltip:Show()
        end
    end)
    row:SetScript("OnLeave", GameTooltip_Hide)
    return row
end

local function CreateWindow()
    F = CreateFrame("Frame", "PlanDeEquipoFrame", UIParent, "BasicFrameTemplateWithInset")
    E.UI = F
    F:SetSize(W, H)
    ns.Skin(F)
    F:SetFrameStrata("HIGH")
    F:SetToplevel(true)
    F:SetClampedToScreen(true)
    F:SetMovable(true)
    F:EnableMouse(true)
    F:RegisterForDrag("LeftButton")
    F:SetScript("OnDragStart", F.StartMoving)
    F:SetScript("OnDragStop", function(self) self:StopMovingOrSizing(); SavePosition(self) end)
    local pos = PlanDeMisionesDB.equipoPos
    if pos then F:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4]) else F:SetPoint("CENTER", 60, 0) end
    tinsert(UISpecialFrames, "PlanDeEquipoFrame")
    F:Hide()

    local title = (type(F.TitleText) == "table") and F.TitleText
    if not title then
        title = F:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        title:SetPoint("TOP", 0, -5)
    end
    TX(function() title:SetText("|T" .. ns.EQUIPO_ICON .. ":14|t |cffffd100" .. T("Plan de Equipo", "Gear Plan") .. "|r") end)

    -- Role of the build (shared with Plan de Misiones): title bar, top left. Click = choose it.
    local role = CreateFrame("Button", nil, F, "UIPanelButtonTemplate")
    F.role = role
    role:SetSize(190, 18)
    role:SetPoint("TOPLEFT", 8, -3)
    local function RoleText()
        local me = select(2, UnitClass("player"))
        role:SetText(T("Rol: ", "Role: ") .. ns.RoleName(ns.ChosenRole(me), me))
    end
    F.RoleText = RoleText
    TX(RoleText)
    role:SetScript("OnClick", function(self)
        local me = select(2, UnitClass("player"))
        local items = {}
        for _, r in ipairs(ns.RolesFor(me)) do
            items[#items + 1] = { text = ns.RoleName(r, me), value = r, selected = ns.ChosenRole(me) == r }
        end
        if Kit().OpenMenu then
            Kit().OpenMenu(self, items, function(v)
                ns.SetRole(me, v)
                ns.Print(ns.L.ROLE_SET:format(ns.ClassName(me), ns.RoleName(v, me)))
            end)
        end
    end)
    role:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:AddLine(ns.L.ROLE, 1, 0.82, 0)
        GameTooltip:AddLine(ns.L.ROLE_TT, 1, 1, 1, true)
        GameTooltip:Show()
    end)
    role:SetScript("OnLeave", GameTooltip_Hide)

    -- Mode and dots
    local modeLabel = F:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    modeLabel:SetPoint("TOPLEFT", 16, -32)
    TX(function() modeLabel:SetText(T("Marcar:", "Mark:")) end)
    F.worst = Radio(F, function() return T("Solo la peor pieza", "Only the worst piece") end, "WORST")
    F.worst:SetPoint("LEFT", modeLabel, "RIGHT", 6, 0)
    F.below = Radio(F, function() return T("Las que debería mejorar (por debajo de la media)", "The ones to improve (below my average)") end, "BELOW")
    F.below:SetPoint("LEFT", F.worst.text, "RIGHT", 12, -1)
    F.dots = CreateFrame("CheckButton", nil, F, "UICheckButtonTemplate")
    F.dots:SetSize(22, 22)
    F.dots:SetPoint("TOPRIGHT", -200, -28)
    F.dots.text = F.dots:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    F.dots.text:SetPoint("LEFT", F.dots, "RIGHT", 2, 1)
    TX(function() F.dots.text:SetText(T("Punto lila en la ficha de personaje", "Purple dot on the character sheet")) end)
    F.dots:SetScript("OnClick", function(self)
        E.Settings().dots = self:GetChecked() and true or false
        E.RefreshDots()
    end)

    -- Left: your pieces, worst first
    local left = CreateFrame("Frame", nil, F)
    left:SetPoint("TOPLEFT", 12, -60)
    left:SetSize(LEFT_W, H - 100)
    local lbg = left:CreateTexture(nil, "BACKGROUND")
    lbg:SetAllPoints()
    lbg:SetColorTexture(0, 0, 0, 0.3)
    F.leftHead = left:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    F.leftHead:SetPoint("TOPLEFT", 6, -6)
    F.leftHead:SetPoint("RIGHT", -6, 0)
    F.leftHead:SetJustifyH("LEFT")
    F.rowsHolder = CreateFrame("Frame", nil, left)
    F.rowsHolder:SetPoint("TOPLEFT", 0, -26)
    F.rowsHolder:SetSize(LEFT_W, #E.SLOTS * ROW_H)
    F.slotRows = {}

    -- Right: upgrades for the selected slot
    local detail = CreateFrame("Frame", nil, F)
    detail:SetPoint("TOPLEFT", left, "TOPRIGHT", 10, 0)
    detail:SetPoint("BOTTOMRIGHT", -12, 40)
    local dbg = detail:CreateTexture(nil, "BACKGROUND")
    dbg:SetAllPoints()
    dbg:SetColorTexture(0, 0, 0, 0.3)
    F.dTitle = detail:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    F.dTitle:SetPoint("TOPLEFT", 8, -8)
    F.dTitle:SetPoint("RIGHT", -8, 0)
    F.dTitle:SetJustifyH("LEFT")
    F.dTitle:SetWordWrap(false)
    F.dInfo = detail:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    F.dInfo:SetPoint("TOPLEFT", F.dTitle, "BOTTOMLEFT", 0, -4)
    F.dInfo:SetPoint("RIGHT", -8, 0)
    F.dInfo:SetJustifyH("LEFT")
    -- Mano derecha: filtro de armas (todas, una mano, dos manos), justo debajo del título
    F.weaponBar = CreateFrame("Frame", nil, detail)
    F.weaponBar:SetPoint("TOPLEFT", F.dTitle, "BOTTOMLEFT", 0, -3)
    F.weaponBar:SetSize(260, 18)
    F.weaponBar:Hide()
    F.weaponButtons = {}
    local prev
    for _, w in ipairs({ { "ALL", "Todas", "All", 62 }, { "1H", "Una mano", "One-hand", 80 }, { "2H", "Dos manos", "Two-hand", 80 } }) do
        local b = CreateFrame("Button", nil, F.weaponBar, "UIPanelButtonTemplate")
        b:SetSize(w[4], 18)
        if prev then b:SetPoint("LEFT", prev, "RIGHT", 2, 0) else b:SetPoint("LEFT") end
        b.key = w[1]
        TX(function() b:SetText(T(w[2], w[3])) end)
        if b.GetFontString and b:GetFontString() then b:GetFontString():SetFontObject("GameFontHighlightSmall") end
        b:SetScript("OnClick", function(self)
            if E.Settings().weapon == self.key then return end
            E.Settings().weapon = self.key
            F:LoadUpgrades()
        end)
        b:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:AddLine(T("Qué armas buscar para la mano derecha.", "Which weapons to look for in the main hand."), 1, 1, 1, true)
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", GameTooltip_Hide)
        F.weaponButtons[#F.weaponButtons + 1] = b
        prev = b
    end
    local scroll = CreateFrame("ScrollFrame", "PlanDeEquipoScroll", detail, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 4, -48)
    scroll:SetPoint("BOTTOMRIGHT", -26, 4)
    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(W - LEFT_W - 12 - 10 - 12 - 30, 1)
    scroll:SetScrollChild(content)
    F.scroll, F.content, F.detailRows = scroll, content, {}

    F.status = F:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    F.status:SetPoint("BOTTOMLEFT", 16, 14)
    F.status:SetPoint("RIGHT", -16, 0)
    F.status:SetJustifyH("LEFT")
    TX(function() F.status:SetText(T("Ctrl+clic en una pieza de tu ficha (C) también abre aquí sus mejoras: misiones, mazmorras y lo que puedes fabricar, con tus stats.",
        "Ctrl+click a piece on your character sheet (C) also opens its upgrades here: quests, dungeons and what you can craft, with your stats.")) end)

    function F:Select(inv)
        self.selected = inv
        self:Render()
        self:LoadUpgrades()
    end

    function F:Render()
        local s = E.Settings()
        self.worst:SetChecked(s.mode ~= "BELOW")
        self.below:SetChecked(s.mode == "BELOW")
        self.dots:SetChecked(s.dots)
        local list = E.ordered or {}
        local marked = 0
        for _, e in ipairs(list) do if e.marked then marked = marked + 1 end end
        self.leftHead:SetText((T("Tu equipo, de peor a mejor (%d por mejorar)", "Your gear, worst first (%d to improve)")):format(marked))
        for i, e in ipairs(list) do
            local row = self.slotRows[i] or CreateSlotRow(self.rowsHolder, i)
            self.slotRows[i] = row
            row.entry = e
            row.bg:SetColorTexture(1, 1, 1, (i % 2 == 0) and 0.03 or 0)
            row.sel:SetShown(self.selected == e.slot.inv)
            row.dot:SetShown(e.marked or false)
            row.slotText:SetText(E.SlotName(e.slot))
            if e.empty then
                row.icon:SetTexture("Interface\\PaperDoll\\UI-Backpack-EmptySlot")
                row.name:SetText(e.skip and ("|cff808080" .. T("(vacía)", "(empty)") .. "|r") or ("|cffff8040" .. T("(vacía)", "(empty)") .. "|r"))
                row.right:SetText("")
            elseif e.pending then
                row.icon:SetTexture(GetInventoryItemTexture("player", e.slot.inv) or 134400)
                row.name:SetText("|cff808080...|r")
                row.right:SetText("")
            else
                row.icon:SetTexture(e.icon or GetInventoryItemTexture("player", e.slot.inv) or 134400)
                row.name:SetText("|cff" .. QualityHex(e.quality) .. (e.name or "?") .. "|r")
                local pct = E.Percent(e) or 0
                local color = e.marked and "|cffb84dff" or (pct >= 100 and "|cff40ff40" or "|cffffd100")
                row.right:SetText(("|cffb0b0b0%d|r %s%d%%|r"):format(e.ilvl or 0, color, pct))
            end
            row:Show()
        end
        for i = #list + 1, #self.slotRows do self.slotRows[i]:Hide() end
        self:RenderDetail()
    end

    function F:LoadUpgrades()
        local inv = self.selected
        local s = inv and E.BY_INV[inv]
        if not s then return end
        self.upgrades, self.loading = nil, true
        self:RenderDetail()
        local token = {}
        self.token = token
        E.FindUpgrades(s, function(res)
            if F.token ~= token then return end
            F.upgrades, F.loading = res, false
            if F:IsShown() then F:RenderDetail() end
        end)
    end

    function F:RenderDetail()
        local inv = self.selected
        local s = inv and E.BY_INV[inv]
        local e = s and E.byInv and E.byInv[inv]
        local entries = {}
        if not s then
            self.dTitle:SetText(T("Elige una pieza a la izquierda", "Pick a piece on the left"))
            self.weaponBar:Hide()
            self.dInfo:SetText("")
        else
            self.dTitle:SetText((T("Mejoras para: %s", "Upgrades for: %s")):format(E.SlotName(s)))
            -- filtro de armas, solo en la mano derecha: el resto baja para dejarle sitio
            local weapon = s.key == "MAINHAND"
            self.weaponBar:SetShown(weapon)
            self.dInfo:ClearAllPoints()
            self.dInfo:SetPoint("TOPLEFT", weapon and self.weaponBar or self.dTitle, "BOTTOMLEFT", 0, -4)
            self.dInfo:SetPoint("RIGHT", self.dTitle, "RIGHT", 0, 0)
            self.scroll:ClearAllPoints()
            self.scroll:SetPoint("TOPLEFT", 4, weapon and -70 or -48)
            self.scroll:SetPoint("BOTTOMRIGHT", -26, 4)
            if weapon then
                local cur = E.Settings().weapon or "ALL"
                for _, b in ipairs(self.weaponButtons) do
                    if b.key == cur then b:LockHighlight() else b:UnlockHighlight() end
                    if b.GetFontString and b:GetFontString() then
                        local fs = b:GetFontString()
                        if b.key == cur then fs:SetTextColor(1, 0.82, 0) else fs:SetTextColor(0.75, 0.75, 0.75) end
                    end
                end
            end
            local now
            if e and e.empty then now = T("ahora: vacía", "now: empty")
            elseif e and e.name then now = (T("ahora: %s (nivel de objeto %d)", "now: %s (item level %d)")):format("|cff" .. QualityHex(e.quality) .. e.name .. "|r", e.ilvl or 0) end
            local why = ReasonText(e)
            self.dInfo:SetText((now or "") .. (why and ("  |cffb84dff" .. why .. "|r") or ""))
            if self.loading then
                entries[#entries + 1] = { note = T("Buscando mejoras...", "Looking for upgrades...") }
            elseif self.upgrades then
                local u = self.upgrades
                entries[#entries + 1] = { header = (T("Misiones (%d)", "Quests (%d)")):format(#u.quests) }
                if #u.quests == 0 then
                    entries[#entries + 1] = { note = T("Ninguna misión de tu nivel da algo mejor para aquí.", "No quest at your level gives something better for this slot.") }
                end
                for _, q in ipairs(u.quests) do entries[#entries + 1] = { quest = q } end
                local n = 0
                for _, x in ipairs(u.dungeons) do n = n + #x.items end
                entries[#entries + 1] = { header = (T("Mazmorras de tu nivel (%d)", "Dungeons for your level (%d)")):format(n) }
                if u.noDungeons then
                    entries[#entries + 1] = { note = T("Plan de Mazmorra no está cargado.", "Dungeon Plan is not loaded.") }
                elseif n == 0 then
                    entries[#entries + 1] = { note = T("Ninguna mazmorra de tu nivel suelta algo mejor para aquí.", "No dungeon at your level drops something better for this slot.") }
                end
                for _, x in ipairs(u.dungeons) do
                    for _, it in ipairs(x.items) do entries[#entries + 1] = { dungeon = x.d, loot = it } end
                end
                local crafts = u.crafts or {}
                entries[#entries + 1] = { header = (T("Fabricado (%d)", "Crafted (%d)")):format(#crafts) }
                if u.noOficios then
                    entries[#entries + 1] = { note = T("Plan de Oficios no está cargado.", "Profession Plan is not loaded.") }
                elseif #crafts == 0 then
                    entries[#entries + 1] = { note = u.craftPending and T("Cargando objetos...", "Loading items...")
                        or T("Nada que sepas hacer, puedas aprender o te haga la hermandad mejora esto.", "Nothing you can make, learn or get from your guild improves this.") }
                end
                for _, it in ipairs(crafts) do entries[#entries + 1] = { crafted = it } end
            end
        end
        local kit = Kit()
        for i, en in ipairs(entries) do
            local row = self.detailRows[i] or CreateDetailRow(self.content, i)
            self.detailRows[i] = row
            row.quest, row.dungeon, row.loot, row.result, row.craft = nil, nil, nil, nil, nil
            row.icon:Hide()
            row.icon.data = nil
            row.trend.text:SetText("")
            row.trend.kind = nil
            row.skull:Hide()
            row.bg:SetColorTexture(1, 1, 1, (i % 2 == 0) and 0.03 or 0)
            row.header:SetText("")
            row.text:SetText("")
            row.right:SetText("")
            row.text:ClearAllPoints()
            row.text:SetPoint("LEFT", 38, 0)
            if en.header then
                row.header:SetText(en.header)
                row.bg:SetColorTexture(0.72, 0.3, 1, 0.14)
            elseif en.note then
                row.header:SetText("|cff9d9d9d" .. en.note .. "|r")
            elseif en.quest then
                local q = en.quest
                row.quest = q
                local it = q.items and q.items[1]
                if it then
                    row.icon.data = it
                    row.icon.tex:SetTexture(it.info.icon)
                    if kit.QualityColor then row.icon.border:SetColorTexture(kit.QualityColor(it.info.quality)) end
                    row.icon:Show()
                end
                local d = ns.QuestDungeon and ns.QuestDungeon(q.qid, q.rec)
                if d then
                    row.skull:Show()
                    row.text:ClearAllPoints()
                    row.text:SetPoint("LEFT", 54, 0)
                end
                local hex = kit.DifficultyHex and kit.DifficultyHex(q.questLevel) or "ffd100"
                local chain = (not q.ready) and (" |cffff8800(" .. T("cadena", "chain") .. ")|r") or ""
                row.text:SetText(("|cff%s[%d]|r %s%s"):format(hex, q.questLevel, q.rec.name, chain))
                local zone = ns.QuestZoneName and ns.QuestZoneName(q.rec) or ""
                local item = it and ns.ItemLinkOrName(it.info) or ""
                row.right:SetText(item .. (zone ~= "" and (" |cff808080" .. zone .. "|r") or ""))
            elseif en.dungeon then
                local it = en.loot
                row.dungeon, row.loot = en.dungeon, it
                row.icon.data = it
                row.icon.tex:SetTexture(it.info.icon)
                if kit.QualityColor then row.icon.border:SetColorTexture(kit.QualityColor(it.info.quality)) end
                row.icon:Show()
                row.text:SetText(ns.ItemLinkOrName(it.info))
                local src = it.sources and it.sources[1]
                local kind = ""
                if src then kind = (src.kind == "BOSS" and T("jefe", "boss")) or (src.kind == "QUEST" and T("misión", "quest")) or T("bicho", "mob") end
                row.right:SetText((ns.DungeonIconText and ns.DungeonIconText(12) or ("|T" .. (ns.DUNGEON_ICON or "") .. ":12|t")) .. " " .. ns.DungeonName(en.dungeon) .. (kind ~= "" and (" |cff808080(" .. kind .. ")|r") or ""))
            elseif en.crafted then
                local it, c = en.crafted, en.crafted.craft
                row.craft = c
                row.icon.data = it
                row.icon.tex:SetTexture(it.info.icon)
                if kit.QualityColor then row.icon.border:SetColorTexture(kit.QualityColor(it.info.quality)) end
                row.icon:Show()
                local lvl = UnitLevel("player") or 1
                local need = (it.info.reqLevel or 1) > lvl and (" |cffff8800(" .. (T("nivel %d", "level %d")):format(it.info.reqLevel) .. ")|r") or ""
                row.text:SetText(ns.ItemLinkOrName(it.info) .. need)
                if c.known then
                    local miss = c.missing and #c.missing or 0
                    row.right:SetText("|cff40ff40" .. T("Lo sabes hacer", "You can make it") .. "|r"
                        .. (miss > 0 and (" |cff808080· " .. (T("faltan %d", "%d missing")):format(miss) .. "|r") or ""))
                elseif c.nobody then
                    row.right:SetText("|cff9d9d9d" .. T("Nadie aún", "Nobody yet") .. "|r"
                        .. (c.priceText and (" |cff808080·|r " .. c.priceText) or "")
                        .. " |cffffd100[" .. T("Tablón", "Board") .. "]|r")
                elseif c.guild and c.guild[1] then
                    local g = c.guild[1]
                    local more = #c.guild > 1 and (" |cff808080+" .. (#c.guild - 1) .. "|r") or ""
                    row.right:SetText("|cff66ccff" .. T("Hermandad", "Guild") .. ":|r " .. (g.online and "|cff40ff40" or "|cffb0b0b0")
                        .. g.name .. "|r" .. more)
                else
                    local what = c.source and c.source.short or ""
                    local skill = (c.skill or 0) > (c.rank or 0) and (" · " .. (T("pide %d", "needs %d")):format(c.skill)) or ""
                    row.right:SetText("|cffffb040" .. T("Aprender", "Learn") .. "|r |cff808080" .. what .. skill .. "|r")
                end
            end
            local cand = row.icon.data and row.icon.data.info
            if cand and e then
                local kind, newPct, nowPct = E.Trend(cand, e)
                row.trend.kind, row.trend.newPct, row.trend.nowPct = kind, newPct, nowPct
                row.trend.text:SetText((kind == "up" and "|cff40ff40^|r") or (kind == "same" and "|cffff9933-|r")
                    or (kind == "down" and "|cff9d9d9dv|r") or "")
            end
            row:Show()
        end
        for i = #entries + 1, #self.detailRows do self.detailRows[i]:Hide() end
        self.content:SetHeight(math.max(1, #entries * DROW_H))
    end

    function F:ApplyLanguage()
        for _, fn in ipairs(texts) do fn() end
        if self:IsShown() then self:Render() end
    end

    F:SetScript("OnShow", function(self)
        E.Evaluate()
        if not self.selected then
            local first = E.ordered and E.ordered[1]
            for _, e in ipairs(E.ordered or {}) do if e.marked then first = e break end end
            if first then self.selected = first.slot.inv end
            self:Render()
            self:LoadUpgrades()
        else
            self:Render()
        end
    end)
    return F
end

function E.Open(inv)
    if not F then CreateWindow() end
    E.Evaluate()
    if inv then
        F.selected = inv
        if F:IsShown() then F:Render(); F:LoadUpgrades() else F:Show(); F:LoadUpgrades() end
    else
        F:Show()
    end
    F:Raise()
end

function E.Toggle()
    if F and F:IsShown() then F:Hide() else E.Open() end
end

ns.ToggleGearPlan = E.Toggle
ns.OpenGearPlan = E.Open

-- Botón en el minimapa: clic abre o cierra Plan de Equipo (con la pieza que peor va ya elegida);
-- clic derecho, la página de Plan de Equipo en Kaballaddon. Arrastrarlo lo mueve.
local function MiniSettings()
    PlanDeMisionesDB.minimapEquipo = PlanDeMisionesDB.minimapEquipo or { angle = 250, hide = false }
    return PlanDeMisionesDB.minimapEquipo
end
E.MinimapSettings = MiniSettings

local function OpenWorst()
    if F and F:IsShown() then F:Hide() return end
    local list = E.Evaluate() or {}
    local worst
    for _, e in ipairs(E.ordered or list) do
        if e.marked then worst = e break end
    end
    E.Open(worst and worst.slot and worst.slot.inv or nil)
end
E.OpenWorst = OpenWorst

function E.CreateMinimapButton()
    if E.minimapButton or not Minimap or not ns.MakeMinimapButton then return end
    MiniSettings()
    E.minimapButton = ns.MakeMinimapButton("PlanDeEquipoMinimapButton", ns.EQUIPO_ICON or "Interface\\Icons\\INV_Chest_Plate06",
        MiniSettings,
        function() return "|cffb84dff" .. T("Plan de Equipo", "Gear Plan") .. "|r" end,
        function()
            return T("|cffffd100Clic|r: abre Plan de Equipo con la pieza que más conviene mejorar.\n|cffffd100Clic derecho|r: su página en Kaballaddon.\n|cffffd100Arrastrar|r: moverlo.",
                "|cffffd100Click|r: opens Gear Plan on the piece most worth improving.\n|cffffd100Right-click|r: its Kaballaddon page.\n|cffffd100Drag|r: move it.")
        end,
        OpenWorst,
        function()
            local K = rawget(_G, "Kaballaddon")
            if K and K.ShowMain then K.ShowMain("equipo") else E.Toggle() end
        end)
    if MiniSettings().hide then E.minimapButton:Hide() end
end

function E.SetMinimapShown(show)
    MiniSettings().hide = not show
    if show and not E.minimapButton then E.CreateMinimapButton() end
    if E.minimapButton then E.minimapButton:SetShown(show) end
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------
local ev = CreateFrame("Frame")
local pending
local function Later()
    if pending then return end
    pending = true
    C_Timer.After(0.5, function()
        pending = false
        E.RefreshDots()
    end)
end
for _, name in ipairs({ "PLAYER_LOGIN", "PLAYER_EQUIPMENT_CHANGED", "PLAYER_LEVEL_UP", "GET_ITEM_INFO_RECEIVED" }) do
    pcall(ev.RegisterEvent, ev, name)
end
ev:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_LOGIN" then
        HookSlots()
        pcall(E.CreateMinimapButton)
        C_Timer.After(2, E.RefreshDots)
    elseif event == "GET_ITEM_INFO_RECEIVED" then
        if (CharacterFrame and CharacterFrame:IsShown()) or (F and F:IsShown()) then Later() end
        -- piezas fabricadas cuyos datos aún no habían llegado: se vuelven a mirar (solo ese apartado)
        if F and F:IsShown() and F.upgrades and F.upgrades.craftPending and not F.craftRetry then
            F.craftRetry = true
            C_Timer.After(1, function()
                F.craftRetry = false
                local s = F.selected and E.BY_INV[F.selected]
                if not (s and F.upgrades and F:IsShown()) then return end
                local ok, crafts, pendingMore, noOficios = pcall(E.CraftedUpgrades, s)
                if ok then
                    F.upgrades.crafts, F.upgrades.craftPending, F.upgrades.noOficios = crafts, pendingMore, noOficios
                    F:RenderDetail()
                end
            end)
        end
    else
        Later()
    end
end)

SLASH_PLANDEEQUIPO1 = "/equipo"
SLASH_PLANDEEQUIPO2 = "/gearplan"
SlashCmdList.PLANDEEQUIPO = function(msg)
    msg = (msg or ""):lower()
    if msg == "peor" or msg == "worst" then
        E.Settings().mode = "WORST"; E.RefreshDots()
    elseif msg == "media" or msg == "below" then
        E.Settings().mode = "BELOW"; E.RefreshDots()
    else
        E.Toggle()
    end
end

-- Role changed (here or in Plan de Misiones): pieces and upgrades are judged again for the new role
if ns.Listen then
    ns.Listen("role", function()
        if F and F.RoleText then F.RoleText() end
        if E.Settings().dots or (F and F:IsShown()) then E.RefreshDots() end
        if F and F:IsShown() and F.selected and F.LoadUpgrades then F:LoadUpgrades() end
    end)
end
