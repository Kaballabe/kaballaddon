local ADDON = ...
local ns = PlanDeMisiones
local E = ns.Equipo
local T = E.T

local W, H = 920, 578
-- La ventana se puede estirar: el mínimo es el tamaño de siempre a lo alto y lo justo para la fila de arriba a lo ancho
local MIN_W, MIN_H = 840, 578
local MAX_W, MAX_H = 1800, 1200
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

-- Lo que llevas en un hueco: como pieza de tu ficha (SetInventoryItem), no como enlace, para que el juego
-- no añada al lado la ventanita «Equipado» con esa misma pieza.
local function HideCompare()
    for _, name in ipairs({ "ShoppingTooltip1", "ShoppingTooltip2", "ShoppingTooltip3" }) do
        local tt = rawget(_G, name)
        if tt and tt.Hide then tt:Hide() end
    end
end
local function ShowEquipped(inv, link)
    local ok = GameTooltip.SetInventoryItem and pcall(GameTooltip.SetInventoryItem, GameTooltip, "player", inv)
    if not ok then GameTooltip:SetHyperlink(link) end
    HideCompare()
end

local function ReasonText(e)
    if not e or not e.marked then return nil end
    if e.reason == "EMPTY" then return T("casilla vacía: cualquier cosa es mejor", "empty slot: anything is better") end
    if e.reason == "BELOW" then
        return T("bastante más floja que el resto de tu equipo", "clearly weaker than the rest of your gear")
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
local TRINKET_ES = "Ctrl+clic: abalorios que puedes conseguir (Plan de Equipo)"
local TRINKET_EN = "Ctrl+click: trinkets you can get (Gear Plan)"
local SLOT_BY_BUTTON = {}
local function HasOurLines()
    local n = GameTooltip.NumLines and GameTooltip:NumLines() or 0
    for i = n, 1, -1 do
        local fs = _G["GameTooltipTextLeft" .. i]
        local t = fs and fs.GetText and fs:GetText()
        if t == MARK_ES or t == MARK_EN or t == TRINKET_ES or t == TRINKET_EN then return true end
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
    if s.noScore then GameTooltip:AddLine(T(TRINKET_ES, TRINKET_EN), 0.7, 0.5, 1)
    else GameTooltip:AddLine(T(MARK_ES, MARK_EN), 0.7, 0.5, 1) end
    GameTooltip:Show()
end
E.AddSlotLines = AddSlotLines

local function HookSlots()
    if hooked then return end
    hooked = true
    if type(rawget(_G, "PaperDollItemSlotButton_OnEnter")) == "function" then
        hooksecurefunc("PaperDollItemSlotButton_OnEnter", function(self) AddSlotLines(self) end)
    end
    for _, s in pairs(E.BY_INV) do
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
-- Window: your character in the middle with every piece around it (its % next to it), the bar with how
-- good your gear is for your level, and on the right the upgrades for the chosen piece in folding sections.
---------------------------------------------------------------------------
local function SavePosition(frame)
    local point, _, relPoint, x, y = frame:GetPoint()
    PlanDeMisionesDB.equipoPos = { point, relPoint, x, y }
end

local function Clamp(v, lo, hi) return math.max(lo, math.min(hi, v)) end

-- Saved size (new field; missing = default size)
local function SavedSize()
    local s = PlanDeMisionesDB.equipoSize
    if type(s) == "table" and tonumber(s[1]) and tonumber(s[2]) then
        return Clamp(s[1], MIN_W, MAX_W), Clamp(s[2], MIN_H, MAX_H)
    end
    return W, H
end

local function SaveSize(frame)
    local w, h = frame:GetWidth(), frame:GetHeight()
    if w and h and w > 0 and h > 0 then
        PlanDeMisionesDB.equipoSize = { math.floor(w + 0.5), math.floor(h + 0.5) }
    end
end

-- Grab at the bottom right corner to resize the window (double click = default size)
local function AddResizeGrip(frame)
    if not frame.SetResizable then return end
    frame:SetResizable(true)
    if frame.SetResizeBounds then
        frame:SetResizeBounds(MIN_W, MIN_H, MAX_W, MAX_H)
    else
        if frame.SetMinResize then frame:SetMinResize(MIN_W, MIN_H) end
        if frame.SetMaxResize then frame:SetMaxResize(MAX_W, MAX_H) end
    end
    local grip = CreateFrame("Button", nil, frame)
    frame.resizeGrip = grip
    grip:SetSize(16, 16)
    grip:SetPoint("BOTTOMRIGHT", -3, 3)
    grip:SetFrameLevel(frame:GetFrameLevel() + 20)
    grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
    grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
    grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
    grip:RegisterForClicks("LeftButtonUp")
    grip:SetScript("OnMouseDown", function(_, button)
        if button == "LeftButton" then frame:StartSizing("BOTTOMRIGHT") end
    end)
    grip:SetScript("OnMouseUp", function()
        frame:StopMovingOrSizing()
        SaveSize(frame)
        SavePosition(frame)
    end)
    grip:SetScript("OnDoubleClick", function()
        frame:SetSize(W, H)
        PlanDeMisionesDB.equipoSize = nil
    end)
    grip:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOPLEFT")
        GameTooltip:AddLine(T("Arrastra para cambiar el tamaño.", "Drag to resize."), 1, 1, 1)
        GameTooltip:AddLine(T("Doble clic: tamaño normal.", "Double click: normal size."), 0.7, 0.7, 0.7)
        GameTooltip:Show()
    end)
    grip:SetScript("OnLeave", GameTooltip_Hide)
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

-- % colour: the same 4 parts as the bar (Flojo, Bien, Muy bien, Dios). The purple dot marks what to improve.
local function PctColor(pct)
    local t = E.Tier(pct)
    return ("|cff%02x%02x%02x"):format(t.r * 255, t.g * 255, t.b * 255)
end

-- Where each piece goes around the model (left column, right column, weapons below)
local PANEL_W = 430
local SLOT, STEP = 36, 44
-- Height of the doll block: 8 rows of pieces, the weapons below with their %, 10 px of margin top and bottom
local PANEL_H = 10 + 8 * STEP + 4 + SLOT + 19 + 10
local LEFT_COL = { 1, 2, 3, 15, 5, 4, 19, 9 }      -- 4 = shirt, 19 = tabard: only shown
local RIGHT_COL = { 10, 6, 7, 8, 11, 12, 13, 14 }
local BOTTOM_ROW = { 16, 17, 18 }
local SHOW_ONLY = {
    [4] = { g = "SHIRTSLOT", es = "Camisa", en = "Shirt" },
    [19] = { g = "TABARDSLOT", es = "Tabardo", en = "Tabard" },
}

local function EmptyTexture(g)
    if GetInventorySlotInfo and g then
        local ok, _, tex = pcall(GetInventorySlotInfo, g)
        if ok and tex then return tex end
    end
    return "Interface\\PaperDoll\\UI-Backpack-EmptySlot"
end

local function CreateSlotButton(parent, inv, side)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(SLOT, SLOT)
    b.inv = inv
    b.border = b:CreateTexture(nil, "BACKGROUND")
    b.border:SetPoint("TOPLEFT", -2, 2)
    b.border:SetPoint("BOTTOMRIGHT", 2, -2)
    b.border:SetColorTexture(0.25, 0.25, 0.25, 1)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetAllPoints()
    b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    b.sel = b:CreateTexture(nil, "OVERLAY")
    b.sel:SetPoint("TOPLEFT", -4, 4)
    b.sel:SetPoint("BOTTOMRIGHT", 4, -4)
    b.sel:SetTexture("Interface\\Buttons\\CheckButtonHilight")
    b.sel:SetBlendMode("ADD")
    b.sel:Hide()
    b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    b.dot = MakeDot(b, 12)
    b.dot:SetPoint("TOPRIGHT", 4, 4)
    b.pctBg = parent:CreateTexture(nil, "ARTWORK")
    b.pctBg:SetColorTexture(0, 0, 0, 0.65)
    b.pctBg:SetSize(40, 16)
    if side == "L" then b.pctBg:SetPoint("RIGHT", b, "LEFT", -4, 0)
    elseif side == "R" then b.pctBg:SetPoint("LEFT", b, "RIGHT", 4, 0)
    else b.pctBg:SetPoint("TOP", b, "BOTTOM", 0, -3) end
    b.pct = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    b.pct:SetPoint("CENTER", b.pctBg, "CENTER", 0, 0)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b:SetScript("OnClick", function(self)
        local link = GetInventoryItemLink("player", self.inv)
        if link and IsModifiedClick and IsModifiedClick("CHATLINK") then ChatEdit_InsertLink(link) return end
        if SHOW_ONLY[self.inv] then return end
        F:Select(self.inv)
    end)
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        local link = GetInventoryItemLink("player", self.inv)
        local only = SHOW_ONLY[self.inv]
        if only then
            if link then ShowEquipped(self.inv, link) else GameTooltip:AddLine(T(only.es, only.en), 1, 0.82, 0) end
            GameTooltip:Show()
            return
        end
        -- abalorios: no se miden, pero el clic enseña los que puedes conseguir
        local s = E.BY_INV[self.inv]
        if s and s.noScore then
            if link then ShowEquipped(self.inv, link) else GameTooltip:AddLine(E.SlotName(s), 1, 0.82, 0) end
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine(T("Sin %: lo que vale un abalorio está en su efecto, no en las stats.", "No %: a trinket's worth is in its effect, not in stats."), 0.8, 0.8, 0.8, true)
            GameTooltip:AddLine(T("Clic: abalorios que puedes conseguir.", "Click: trinkets you can get."), 0.7, 0.7, 0.7)
            GameTooltip:Show()
            HideCompare()
            return
        end
        local e = E.byInv and E.byInv[self.inv]
        if not e then return end
        if link then ShowEquipped(self.inv, link) else GameTooltip:AddLine(E.SlotName(e.slot), 1, 0.82, 0) end
        GameTooltip:AddLine(" ")
        if e.empty then
            GameTooltip:AddLine(e.skipWhy == "TWOHAND" and T("Vacía: llevas un arma a dos manos.", "Empty: you wield a two-handed weapon.")
                or e.skip and T("Vacía (a tu nivel aún no suele haber nada para aquí).", "Empty (nothing usual for it at your level yet).")
                or T("Vacía.", "Empty."), 0.8, 0.8, 0.8, true)
        elseif e.value then
            if e.score and e.expected then
                GameTooltip:AddLine((T("Puntos %d (lo normal a tu nivel: %d) · %d%%", "Score %d (normal for your level: %d) · %d%%")):format(math.floor(e.score + 0.5), math.floor(e.expected + 0.5), E.Percent(e) or 0), 0.8, 0.8, 0.8)
                GameTooltip:AddLine(T("Puntos: las stats que tienes marcadas, por lo que valen para tu clase y rol.", "Score: the stats you have ticked, by what they are worth for your class and role."), 0.6, 0.6, 0.6, true)
            else
                GameTooltip:AddLine((T("Nivel de objeto %d · %d%% de lo normal a tu nivel", "Item level %d · %d%% of normal for your level")):format(e.ilvl or 0, E.Percent(e) or 0), 0.8, 0.8, 0.8)
            end
            if e.fit then
                GameTooltip:AddLine((T("Stats que le van a tu clase: %d%%", "Stats that suit your class: %d%%")):format(math.floor(e.fit * 100 + 0.5)), 0.8, 0.8, 0.8)
            end
        end
        if e.marked then GameTooltip:AddLine("|cffb84dff" .. ReasonText(e) .. "|r", 1, 1, 1, true) end
        GameTooltip:AddLine(T("Clic: dónde conseguir una mejora.", "Click: where to get an upgrade."), 0.7, 0.7, 0.7)
        GameTooltip:Show()
        HideCompare()
    end)
    b:SetScript("OnLeave", GameTooltip_Hide)
    return b
end

---------------------------------------------------------------------------
-- Rows of the upgrade list: section headers (fold / unfold), notes and two-line upgrades
---------------------------------------------------------------------------
local HEAD_H, NOTE_H, ITEM_H = 22, 18, 36
local STAR = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_1"
local GUILD_ICON = "Interface\\GossipFrame\\TabardGossipIcon" -- te la hace alguien de la hermandad
local PLUS, MINUS = "Interface\\Buttons\\UI-PlusButton-Up", "Interface\\Buttons\\UI-MinusButton-Up"

local function TrendText(kind, d)
    if not (kind and d) then return "" end
    if kind == "up" then return (" |cff40ff40+%d%%|r"):format(math.max(1, d)) end
    if kind == "same" then return (" |cffff9933%+d%%|r"):format(d) end
    return (" |cffff4040%d%%|r"):format(math.min(-1, d))
end

local function AddTrendLines(self)
    if not self.trendKind then return end
    local head = (self.trendKind == "up" and T("Mejora este hueco", "Improves this slot"))
        or (self.trendKind == "same" and T("Más o menos igual que lo que llevas", "About the same as what you wear"))
        or T("Empeora este hueco", "Makes this slot worse")
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine(head, 1, 0.82, 0)
    if self.trendDiff then
        GameTooltip:AddLine(self.trendEmpty and T("Ahora no llevas nada en este hueco.", "You wear nothing in this slot now.")
            or (T("%+d%% respecto a lo que llevas (según las stats que cuentan para tu clase y rol).", "%+d%% compared to what you wear (by the stats that count for your class and role).")):format(self.trendDiff),
            1, 1, 1, true)
    end
end

local function CraftTooltip(c)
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
        local guild = c.guild and c.guild[1]
        if guild then
            GameTooltip:AddLine(T("Te lo puede hacer alguien de la hermandad:", "A guildmate can make it for you:"), 0.4, 0.8, 1)
            for i, g in ipairs(c.guild) do
                if i > 6 then
                    GameTooltip:AddLine((T("y %d más", "and %d more")):format(#c.guild - 6), 0.7, 0.7, 0.7)
                    break
                end
                GameTooltip:AddLine("  " .. E.CrafterText(g), 1, 1, 1)
            end
            if c.source then GameTooltip:AddLine(T("O apréndela tú:", "Or learn it yourself:"), 1, 0.69, 0.25) end
        else
            GameTooltip:AddLine((T("Puedes aprender la receta (tienes %s).", "You can learn the recipe (you have %s).")):format(c.prof or "?"), 1, 0.69, 0.25, true)
        end
        -- de dónde sale la receta: solo si es de tu profesión (si solo te la hace otro, no hace falta)
        if c.source and c.source.text then GameTooltip:AddLine(c.source.text, 1, 1, 1, true)
        elseif not c.source and not guild then GameTooltip:AddLine(T("No se sabe dónde se consigue la receta: mira en la subasta o pregunta en la hermandad.", "Where to get the recipe is unknown: check the auction house or ask your guild."), 0.8, 0.8, 0.8, true) end
        if (c.skill or 0) > (c.rank or 0) then
            GameTooltip:AddLine((T("Pide %d en %s (tienes %d).", "Needs %d in %s (you have %d).")):format(c.skill, c.prof or "", c.rank or 0), 1, 0.6, 0.25)
        end
    end
    if c.costText then GameTooltip:AddLine((T("Materiales: unos %s.", "Materials: about %s.")):format(c.costText), 0.8, 0.8, 0.8) end
    if c.nobody then
        GameTooltip:AddLine(T("Clic: pedirlo en el Tablón (Plan de Encargos), por si alguien la aprende.", "Click: ask on the board (Request Plan), in case someone learns it."), 0.7, 0.7, 0.7, true)
    elseif c.known then
        GameTooltip:AddLine(T("Clic: abre Plan de Oficios.", "Click: open Profession Plan."), 0.7, 0.7, 0.7)
    elseif c.guild and c.guild[1] then
        GameTooltip:AddLine(T("Clic: elige a quién pedírsela (encargo en Plan de Encargos o susurro).", "Click: choose who to ask (a request in Request Plan or a whisper)."), 0.7, 0.7, 0.7, true)
        GameTooltip:AddLine((T("Mayús+clic: susurrar a %s.", "Shift+click: whisper %s.")):format(c.guild[1].name or "?"), 0.7, 0.7, 0.7)
        if c.go then GameTooltip:AddLine(T("Clic derecho: flecha a donde se aprende.", "Right-click: waypoint to where it's learnt."), 0.7, 0.7, 0.7) end
    elseif c.go then
        GameTooltip:AddLine(T("Clic: flecha a donde se aprende.", "Click: waypoint to where it's learnt."), 0.7, 0.7, 0.7)
    else
        GameTooltip:AddLine(T("Clic: abre Plan de Oficios.", "Click: open Profession Plan."), 0.7, 0.7, 0.7)
    end
end

local function NpcRankText(npc)
    if not npc then return "" end
    if npc.rank == 2 or npc.rank == 4 then return " |cffc0c0ff(" .. T("raro", "rare") .. ")|r" end
    if npc.rank == 1 then return " |cffffd100(" .. T("élite", "elite") .. ")|r" end
    return ""
end

local function NpcLevelText(npc)
    if not npc then return "" end
    if npc.min and npc.max and npc.min > 0 and npc.min ~= npc.max then return ("[%d-%d]"):format(npc.min, npc.max) end
    return ("[%d]"):format(npc.max or npc.min or 0)
end

local function OpenOficios()
    local K = rawget(_G, "Kaballaddon")
    local o = K and K.Module and K.Module("oficios")
    if o and o.open then o.open() end
end

-- Menú pequeño junto al ratón: { title, text } | { divider } | { text, func }. El moderno del juego si
-- existe; si no, el clásico.
local classicMenu
local function ShowMenu(owner, items)
    if #items == 0 then return end
    if MenuUtil and MenuUtil.CreateContextMenu then
        MenuUtil.CreateContextMenu(owner, function(_, root)
            for _, it in ipairs(items) do
                if it.divider then root:CreateDivider()
                elseif it.title then root:CreateTitle(it.text)
                else root:CreateButton(it.text, function() it.func() end) end
            end
        end)
        return
    end
    if not (UIDropDownMenu_Initialize and ToggleDropDownMenu and UIDropDownMenu_CreateInfo) then return end
    classicMenu = classicMenu or CreateFrame("Frame", "PlanDeEquipoMenu", UIParent, "UIDropDownMenuTemplate")
    UIDropDownMenu_Initialize(classicMenu, function(_, level)
        for _, it in ipairs(items) do
            local info = UIDropDownMenu_CreateInfo()
            info.notCheckable = true
            if it.divider then
                info.text, info.disabled = "", true
            else
                info.text, info.isTitle = it.text, it.title
                if it.func then info.func = function() it.func() end end
            end
            UIDropDownMenu_AddButton(info, level)
        end
    end, "MENU")
    ToggleDropDownMenu(1, nil, classicMenu, "cursor", 0, 0)
end

-- What a row does when clicked (also for followed upgrades)
local function RowAction(row, button)
    local en = row.entry
    if not en then return end
    if en.craft then
        local c = en.craft
        if c.known then OpenOficios()
        elseif c.nobody then E.AskBoard(c)
        elseif c.guild and c.guild[1] and not (button == "RightButton" and c.go) then
            if IsShiftKeyDown and IsShiftKeyDown() then E.WhisperCrafter(c, c.guild[1])
            else ShowMenu(row, E.GuildCraftMenu(c)) end
        elseif c.go then c.go()
        else OpenOficios() end
    elseif en.qid then
        ns.GoTo(en.qid, button == "RightButton" and "end" or "start")
    elseif en.npc then
        E.GoToNpc(en.npc)
    elseif en.dungeon and ns.OpenDungeonPlan then
        ns.OpenDungeonPlan(en.dungeon)
    elseif en.craftLine then
        OpenOficios()
    end
end

local function CreateListRow(parent)
    local row = CreateFrame("Button", nil, parent)
    row:SetPoint("RIGHT", parent, "RIGHT")
    row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    row.bg = row:CreateTexture(nil, "BACKGROUND")
    row.bg:SetAllPoints()
    local hl = row:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(1, 1, 1, 0.08)
    -- header: + / - and its text
    row.fold = row:CreateTexture(nil, "ARTWORK")
    row.fold:SetSize(14, 14)
    row.fold:SetPoint("LEFT", 4, 0)
    row.header = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    row.header:SetPoint("LEFT", 22, 0)
    row.header:SetPoint("RIGHT", -4, 0)
    row.header:SetJustifyH("LEFT")
    row.header:SetWordWrap(false)
    -- item: icon, two lines, buttons on the right
    local ib = CreateFrame("Button", nil, row)
    ib:SetSize(30, 30)
    ib:SetPoint("LEFT", 4, 0)
    ib.border = ib:CreateTexture(nil, "BACKGROUND")
    ib.border:SetPoint("TOPLEFT", -1, 1)
    ib.border:SetPoint("BOTTOMRIGHT", 1, -1)
    ib.tex = ib:CreateTexture(nil, "ARTWORK")
    ib.tex:SetAllPoints()
    ib.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    -- te la hace alguien de la hermandad: el icono del tabardo en la esquina
    ib.guild = ib:CreateTexture(nil, "OVERLAY")
    ib.guild:SetSize(16, 16)
    ib.guild:SetPoint("BOTTOMRIGHT", 5, -5)
    ib.guild:SetTexture(GUILD_ICON)
    ib.guild:Hide()
    ib:SetScript("OnEnter", function(self)
        if self.data and Kit().ShowItemTooltip then Kit().ShowItemTooltip(self) end
    end)
    ib:SetScript("OnLeave", GameTooltip_Hide)
    ib:SetScript("OnClick", function(self)
        local info = self.data and self.data.info
        if info and IsModifiedClick("CHATLINK") and info.link then ChatEdit_InsertLink(info.link)
        elseif info and IsModifiedClick("DRESSUP") and DressUpItemLink and info.link then DressUpItemLink(info.link)
        else RowAction(row, "LeftButton") end
    end)
    row.icon = ib
    row.line1 = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.line1:SetPoint("TOPLEFT", 40, -4)
    row.line1:SetPoint("RIGHT", -50, 0)
    row.line1:SetJustifyH("LEFT")
    row.line1:SetWordWrap(false)
    row.line2 = row:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    row.line2:SetPoint("BOTTOMLEFT", 40, 5)
    row.line2:SetPoint("RIGHT", -50, 0)
    row.line2:SetJustifyH("LEFT")
    row.line2:SetWordWrap(false)
    -- follow (star)
    local star = CreateFrame("Button", nil, row)
    star:SetSize(18, 18)
    star:SetPoint("RIGHT", -6, 0)
    star.tex = star:CreateTexture(nil, "ARTWORK")
    star.tex:SetAllPoints()
    star.tex:SetTexture(STAR)
    star:SetScript("OnClick", function()
        local en = row.entry
        if not (en and en.id) then return end
        E.ToggleTrack(en.id, en.trackRec or { inv = en.inv, kind = "other" })
        F:RenderDetail()
    end)
    star:SetScript("OnEnter", function(self)
        local en = row.entry
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        if en and E.IsTracked(en.id) then
            GameTooltip:AddLine(T("Siguiendo", "Following"), 1, 0.82, 0)
            GameTooltip:AddLine(T("Clic: dejar de seguirla.", "Click: stop following it."), 1, 1, 1)
        else
            GameTooltip:AddLine(T("Seguir esta mejora", "Follow this upgrade"), 1, 0.82, 0)
            GameTooltip:AddLine(T("Sale arriba, en «Siguiendo», aunque mires otra pieza. Se quita sola cuando te la pones.",
                "It shows at the top, under «Following», even while you look at another piece. It goes away by itself once you wear it."), 1, 1, 1, true)
        end
        GameTooltip:Show()
    end)
    star:SetScript("OnLeave", GameTooltip_Hide)
    row.star = star
    -- open in Plan de Mazmorra
    local dp = CreateFrame("Button", nil, row)
    dp:SetSize(18, 18)
    dp:SetPoint("RIGHT", star, "LEFT", -4, 0)
    dp.tex = dp:CreateTexture(nil, "ARTWORK")
    dp.tex:SetAllPoints()
    if ns.SetDungeonTexture then ns.SetDungeonTexture(dp.tex)
    else
        dp.tex:SetTexture(ns.DUNGEON_ICON or "Interface\\Icons\\INV_Misc_Bone_HumanSkull_01")
        dp.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    end
    dp:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    dp:SetScript("OnClick", function()
        local en = row.entry
        if en and en.dungeon and ns.OpenDungeonPlan then ns.OpenDungeonPlan(en.dungeon) end
    end)
    dp:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:AddLine(T("Abrir en Plan de Mazmorra", "Open in Dungeon Plan"), 1, 0.82, 0)
        GameTooltip:Show()
    end)
    dp:SetScript("OnLeave", GameTooltip_Hide)
    row.dp = dp
    -- bell (elite and rare mobs): same place, a row never has both
    row.bell = E.Bell.CreateButton(row, function() F:RenderDetail() end)
    row.bell:SetPoint("RIGHT", star, "LEFT", -4, 0)

    row:SetScript("OnClick", function(self, button)
        local en = self.entry
        if not en then return end
        if en.section then
            local c = E.Settings().collapsed
            c[en.section] = not c[en.section] or nil
            F:RenderDetail()
            return
        end
        RowAction(self, button)
    end)
    row:SetScript("OnEnter", function(self)
        local en = self.entry
        if not en or en.note then return end
        if en.section then
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:AddLine(E.Settings().collapsed[en.section] and T("Clic: desplegar", "Click: expand") or T("Clic: plegar", "Click: collapse"), 1, 1, 1)
            GameTooltip:Show()
            return
        end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        -- abalorios: primero el objeto, con su efecto, que es lo que hay que mirar
        if en.trinket and en.id then
            if GameTooltip.SetItemByID then GameTooltip:SetItemByID(en.id) else GameTooltip:SetHyperlink("item:" .. en.id) end
            GameTooltip:AddLine(" ")
        end
        if en.craft then
            CraftTooltip(en.craft)
        elseif en.quest and not en.trinket and Kit().ShowQuestTooltip then
            self.result = en.quest
            Kit().ShowQuestTooltip(self)
            GameTooltip:AddLine(T("Clic: flecha al siguiente paso (coger, hacer o entregar). Clic derecho: dónde se entrega.", "Click: waypoint to the next step (pick up, do or turn in). Right-click: where it's turned in."), 0.7, 0.7, 0.7, true)
        elseif en.qid then
            local rec = ns.Quest(en.qid)
            GameTooltip:AddLine(rec and rec.name or "?", 1, 0.82, 0)
            GameTooltip:AddLine(T("Clic: flecha al siguiente paso. Clic derecho: dónde se entrega.", "Click: waypoint to the next step. Right-click: where it's turned in."), 0.7, 0.7, 0.7, true)
        elseif en.npc then
            local npc = en.npc
            GameTooltip:AddLine((npc.name or "?") .. NpcRankText(npc), 1, 0.82, 0)
            GameTooltip:AddLine((T("Nivel %s · %s", "Level %s · %s")):format(NpcLevelText(npc):gsub("[%[%]]", ""), E.NpcZoneName(npc)), 1, 1, 1)
            if npc.chance then GameTooltip:AddLine((T("Probabilidad: %s%%", "Drop chance: %s%%")):format(npc.chance), 1, 1, 1) end
            if en.many then GameTooltip:AddLine((T("Lo sueltan muchos bichos (%d de tu nivel); este es el que mejor te viene.", "Many mobs drop it (%d around your level); this one suits you best.")):format(en.droppers or 0), 0.8, 0.8, 0.8, true) end
            GameTooltip:AddLine(T("Clic: flecha al bicho.", "Click: waypoint to the mob."), 0.7, 0.7, 0.7)
        elseif en.dungeon then
            GameTooltip:AddLine(ns.DungeonName(en.dungeon), 1, 0.82, 0)
            local src = en.loot and en.loot.sources and en.loot.sources[1]
            if src and ns.LootSourceText then GameTooltip:AddLine(ns.LootSourceText(src, true), 1, 1, 1) end
            GameTooltip:AddLine(T("Clic: abre la mazmorra en Plan de Mazmorra.", "Click: open the dungeon in Dungeon Plan."), 0.7, 0.7, 0.7)
        elseif en.craftLine then
            GameTooltip:AddLine(en.craftLine, 1, 0.82, 0)
            GameTooltip:AddLine(T("Clic: abre Plan de Oficios.", "Click: open Profession Plan."), 0.7, 0.7, 0.7)
        end
        AddTrendLines(self)
        GameTooltip:Show()
    end)
    row:SetScript("OnLeave", GameTooltip_Hide)
    return row
end

---------------------------------------------------------------------------
-- The bar: 4 equal parts (Under, OK, Great, Godlike) and how far your gear gets
---------------------------------------------------------------------------
local BAR_W, BAR_H = 120, 8
local BAR_FROM = 50   -- the bar starts at 50 % (less is just "Under")
local function BarX(pct)
    local lo = BAR_FROM
    local seg = BAR_W / #E.TIERS
    for i, t in ipairs(E.TIERS) do
        if pct < t.max or i == #E.TIERS then
            local f = math.max(0, math.min(1, (pct - lo) / (t.max - lo)))
            return (i - 1) * seg + f * seg
        end
        lo = t.max
    end
    return BAR_W
end

local function CreateBar(parent)
    local bar = CreateFrame("Frame", nil, parent)
    bar:SetSize(BAR_W, BAR_H)
    bar.dim, bar.fill = {}, {}
    local seg = BAR_W / #E.TIERS
    for i, t in ipairs(E.TIERS) do
        local d = bar:CreateTexture(nil, "BORDER")
        d:SetPoint("TOPLEFT", (i - 1) * seg + (i > 1 and 1 or 0), 0)
        d:SetSize(seg - (i > 1 and 1 or 0), BAR_H)
        d:SetColorTexture(t.r, t.g, t.b, 0.22)
        bar.dim[i] = d
        local f = bar:CreateTexture(nil, "ARTWORK")
        f:SetPoint("TOPLEFT", (i - 1) * seg + (i > 1 and 1 or 0), 0)
        f:SetSize(1, BAR_H)
        f:SetColorTexture(t.r, t.g, t.b, 0.95)
        bar.fill[i] = f
    end
    local rim = bar:CreateTexture(nil, "BACKGROUND")
    rim:SetPoint("TOPLEFT", -1, 1)
    rim:SetPoint("BOTTOMRIGHT", 1, -1)
    rim:SetColorTexture(0, 0, 0, 0.9)
    bar.mark = bar:CreateTexture(nil, "OVERLAY")
    bar.mark:SetSize(2, BAR_H + 4)
    bar.mark:SetColorTexture(1, 1, 1, 1)
    -- «Tu equipo: 89% · Bien» a la izquierda de la barra
    bar.text = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    bar.text:SetPoint("RIGHT", bar, "LEFT", -6, 0)
    bar:EnableMouse(true)
    bar:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:AddLine(T("Cómo va tu equipo", "How good your gear is"), 1, 0.82, 0)
        GameTooltip:AddLine((T("Tu equipo comparado con lo normal a nivel %d (100%% = piezas verdes de tu nivel con stats de tu clase). Las casillas vacías cuentan como 0.",
            "Your gear compared with what is normal at level %d (100%% = green pieces of your level with stats for your class). Empty slots count as 0.")):format(UnitLevel("player") or 1), 1, 1, 1, true)
        for _, t in ipairs(E.TIERS) do
            local lo = t == E.TIERS[1] and 0 or nil
            for i, u in ipairs(E.TIERS) do if u == t and i > 1 then lo = E.TIERS[i - 1].max end end
            local range = t == E.TIERS[#E.TIERS] and ("%d%%+"):format(lo) or ("%d-%d%%"):format(lo, t.max)
            GameTooltip:AddDoubleLine(T(t.es, t.en), range, t.r, t.g, t.b, 1, 1, 1)
        end
        GameTooltip:Show()
    end)
    bar:SetScript("OnLeave", GameTooltip_Hide)
    function bar:SetValue(pct, tier)
        local seg = BAR_W / #E.TIERS
        if not pct then
            for i in ipairs(E.TIERS) do self.fill[i]:Hide() end
            self.mark:Hide()
            self.text:SetText(T("Tu equipo:", "Your gear:"))
            return
        end
        local x = BarX(pct)
        for i in ipairs(E.TIERS) do
            local w = math.max(0, math.min(seg - (i > 1 and 1 or 0), x - (i - 1) * seg))
            self.fill[i]:SetWidth(math.max(1, w))
            self.fill[i]:SetShown(w > 0)
        end
        self.mark:ClearAllPoints()
        self.mark:SetPoint("CENTER", self, "LEFT", math.max(1, math.min(BAR_W - 1, x)), 0)
        self.mark:Show()
        self.text:SetText(("|cffb0b0b0%s|r |cff%02x%02x%02x%d%% · %s|r"):format(T("Tu equipo:", "Your gear:"),
            tier.r * 255, tier.g * 255, tier.b * 255, pct, T(tier.es, tier.en)))
    end
    return bar
end

local function CreateWindow()
    F = CreateFrame("Frame", "PlanDeEquipoFrame", UIParent, "BasicFrameTemplateWithInset")
    E.UI = F
    F:SetSize(SavedSize())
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
    AddResizeGrip(F)
    F:Hide()

    -- Shared look of the plans (Kaballaddon's K.Kit): icon + gold title on the left, gold line below
    local K = rawget(_G, "Kaballaddon")
    local look = type(K) == "table" and K.Kit
    F.look = look
    if look then
        local head = look.Header(F, T("Plan de Equipo", "Gear Plan"), { icon = ns.EQUIPO_ICON, size = 20, rule = -27 })
        TX(function() head.title:SetText(T("Plan de Equipo", "Gear Plan")) end)
    else
        local title = (type(F.TitleText) == "table") and F.TitleText
        if not title then
            title = F:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
            title:SetPoint("TOP", 0, -5)
        end
        TX(function() title:SetText("|T" .. ns.EQUIPO_ICON .. ":14|t |cffffd100" .. T("Plan de Equipo", "Gear Plan") .. "|r") end)
    end

    -- Role of the build (shared with Plan de Misiones). Click = choose it.
    local role = CreateFrame("Button", nil, F, "UIPanelButtonTemplate")
    F.role = role
    role:SetSize(200, 20)
    role:SetPoint("TOPLEFT", 14, -30)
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
    modeLabel:SetPoint("LEFT", role, "RIGHT", 14, 0)
    TX(function() modeLabel:SetText(T("Marcar:", "Mark:")) end)
    F.worst = Radio(F, function() return T("Solo la peor pieza", "Only the worst piece") end, "WORST")
    F.worst:SetPoint("LEFT", modeLabel, "RIGHT", 6, 0)
    F.below = Radio(F, function() return T("Las que debería mejorar", "The ones to improve") end, "BELOW")
    F.below:SetPoint("LEFT", F.worst.text, "RIGHT", 12, -1)
    F.dots = CreateFrame("CheckButton", nil, F, "UICheckButtonTemplate")
    F.dots:SetSize(22, 22)
    F.dots:SetPoint("TOPRIGHT", -230, -29)
    F.dots.text = F.dots:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    if look then look.Font(F.dots.text, 11) end
    F.dots.text:SetPoint("LEFT", F.dots, "RIGHT", 2, 1)
    TX(function() F.dots.text:SetText(T("Punto lila en la ficha de personaje", "Purple dot on the character sheet")) end)
    F.dots:SetScript("OnClick", function(self)
        E.Settings().dots = self:GetChecked() and true or false
        E.RefreshDots()
    end)

    -- How good your gear is (4 parts): small, in the title bar, top right
    F.bar = CreateBar(F)
    F.bar:SetPoint("TOPRIGHT", -40, -8)
    F.bar:SetFrameLevel(F:GetFrameLevel() + 10)

    -- Left: your character with its pieces around
    -- The panel grows with the window in height; the doll keeps its size, centred in it
    local panel = CreateFrame("Frame", nil, F)
    panel:SetPoint("TOPLEFT", 12, -60)
    panel:SetPoint("BOTTOMLEFT", 12, 40)
    panel:SetWidth(PANEL_W)
    if look then
        look.InsetOn(panel)
    else
        local lbg = panel:CreateTexture(nil, "BACKGROUND")
        lbg:SetAllPoints()
        lbg:SetColorTexture(0, 0, 0, 0.35)
    end
    F.panel = panel
    local left = CreateFrame("Frame", nil, panel)
    left:SetPoint("CENTER", panel, "CENTER", 0, 10)   -- centred in the space above the line at the bottom
    left:SetSize(PANEL_W, PANEL_H)
    F.left = left
    local okModel, model = pcall(CreateFrame, "PlayerModel", nil, left)
    if okModel and model then
        model:SetPoint("TOPLEFT", 52 + SLOT + 6, -10)
        model:SetPoint("BOTTOMRIGHT", -(52 + SLOT + 6), PANEL_H - 10 - 8 * STEP)
        -- Like the character sheet: left drag turns it, the wheel zooms, right drag moves it.
        -- Double click puts it back.
        model:EnableMouse(true)
        if model.EnableMouseWheel then model:EnableMouseWheel(true) end
        model.facing, model.zoom, model.panX, model.panY = 0, 0, 0, 0
        function model:ApplyView()
            if self.SetPosition then pcall(self.SetPosition, self, self.zoom, self.panX, self.panY) end
        end
        function model:ResetView()
            self.facing, self.zoom, self.panX, self.panY = 0, 0, 0, 0
            if self.SetFacing then pcall(self.SetFacing, self, 0) end
            self:ApplyView()
        end
        local function Cursor(self)
            local x, y = GetCursorPosition()
            local sc = (self.GetEffectiveScale and self:GetEffectiveScale()) or 1
            if not sc or sc <= 0 then sc = 1 end
            return (x or 0) / sc, (y or 0) / sc
        end
        model:SetScript("OnMouseDown", function(self, button)
            local x, y = Cursor(self)
            self.moved = false
            if button == "RightButton" then self.panFrom = { x, y } else self.dragX = x end
        end)
        model:SetScript("OnMouseUp", function(self, button)
            self.dragX, self.panFrom = nil, nil
            if button == "LeftButton" and not self.moved then
                local now = GetTime()
                if self.lastClick and now - self.lastClick < 0.35 then
                    self.lastClick = nil
                    self:ResetView()
                else
                    self.lastClick = now
                end
            end
        end)
        model:SetScript("OnMouseWheel", function(self, delta)
            self.zoom = math.max(0, math.min(2.4, (self.zoom or 0) + (delta or 0) * 0.3))
            self:ApplyView()
        end)
        model:SetScript("OnUpdate", function(self)
            if not self.dragX and not self.panFrom then return end
            local x, y = Cursor(self)
            if self.dragX then
                if x ~= self.dragX then self.moved = true end
                self.facing = (self.facing or 0) + (x - self.dragX) * 0.02
                self.dragX = x
                if self.SetFacing then self:SetFacing(self.facing) end
            end
            if self.panFrom then
                local dx, dy = x - self.panFrom[1], y - self.panFrom[2]
                if dx ~= 0 or dy ~= 0 then self.moved = true end
                -- closer = bigger: the same mouse move should move it less
                local k = 0.0075 * (1 - (self.zoom or 0) * 0.25)
                self.panX = math.max(-1.5, math.min(1.5, (self.panX or 0) + dx * k))
                self.panY = math.max(-1.5, math.min(1.5, (self.panY or 0) + dy * k))
                self.panFrom[1], self.panFrom[2] = x, y
                self:ApplyView()
            end
        end)
        model:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:AddLine(T("Arrastra: girar", "Drag: turn"), 1, 1, 1)
            GameTooltip:AddLine(T("Rueda: zoom", "Wheel: zoom"), 1, 1, 1)
            GameTooltip:AddLine(T("Clic derecho y arrastra: mover", "Right drag: move"), 1, 1, 1)
            GameTooltip:AddLine(T("Doble clic: como estaba", "Double click: reset"), 0.7, 0.7, 0.7)
            GameTooltip:Show()
        end)
        model:SetScript("OnLeave", GameTooltip_Hide)
        F.model = model
    end
    F.slotButtons = {}
    for i, inv in ipairs(LEFT_COL) do
        local b = CreateSlotButton(left, inv, "L")
        b:SetPoint("TOPLEFT", 52, -10 - (i - 1) * STEP)
        F.slotButtons[inv] = b
    end
    for i, inv in ipairs(RIGHT_COL) do
        local b = CreateSlotButton(left, inv, "R")
        b:SetPoint("TOPRIGHT", -52, -10 - (i - 1) * STEP)
        F.slotButtons[inv] = b
    end
    for i, inv in ipairs(BOTTOM_ROW) do
        local b = CreateSlotButton(left, inv, "B")
        b:SetPoint("TOP", left, "TOPLEFT", PANEL_W / 2 + (i - 2) * 52, -10 - 8 * STEP - 4)
        F.slotButtons[inv] = b
    end
    F.leftHead = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    F.leftHead:SetPoint("BOTTOMLEFT", 8, 8)
    F.leftHead:SetPoint("RIGHT", -8, 0)
    F.leftHead:SetJustifyH("CENTER")

    -- Right: upgrades for the chosen piece
    local detail = CreateFrame("Frame", nil, F)
    detail:SetPoint("TOPLEFT", panel, "TOPRIGHT", 10, 0)
    detail:SetPoint("BOTTOMRIGHT", -12, 40)
    if look then
        look.InsetOn(detail)
    else
        local dbg = detail:CreateTexture(nil, "BACKGROUND")
        dbg:SetAllPoints()
        dbg:SetColorTexture(0, 0, 0, 0.3)
    end
    F.dTitle = detail:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    F.dTitle:SetPoint("TOPLEFT", 8, -8)
    F.dTitle:SetPoint("RIGHT", -8, 0)
    F.dTitle:SetJustifyH("LEFT")
    F.dTitle:SetWordWrap(false)
    F.dInfo = detail:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    F.dInfo:SetPoint("TOPLEFT", F.dTitle, "BOTTOMLEFT", 0, -4)
    F.dInfo:SetPoint("RIGHT", -8, 0)
    F.dInfo:SetJustifyH("LEFT")
    F.dInfo:SetWordWrap(false)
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
    content:SetSize(W - PANEL_W - 12 - 10 - 12 - 30, 1)
    scroll:SetScrollChild(content)
    -- The list follows the width of the window
    scroll:SetScript("OnSizeChanged", function(self, w)
        w = w or self:GetWidth()
        if w and w > 1 then content:SetWidth(w) end
    end)
    F.scroll, F.content, F.listRows = scroll, content, {}

    F.status = F:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    F.status:SetPoint("BOTTOMLEFT", 16, 14)
    F.status:SetPoint("RIGHT", -16, 0)
    F.status:SetJustifyH("LEFT")
    TX(function() F.status:SetText(T("Clic en una pieza: sus mejoras. La estrella sigue una mejora. Ctrl+clic en tu ficha (C) también abre aquí.",
        "Click a piece: its upgrades. The star follows an upgrade. Ctrl+click on your character sheet (C) also opens here.")) end)

    function F:Select(inv)
        self.selected = inv
        self:Render()
        self:LoadUpgrades()
    end

    function F:RefreshModel()
        if self.model and self.model.SetUnit then
            pcall(self.model.SetUnit, self.model, "player")
            if self.model.SetFacing then pcall(self.model.SetFacing, self.model, self.model.facing or 0) end
            if self.model.ApplyView then self.model:ApplyView() end
        end
    end

    function F:Render()
        local s = E.Settings()
        self.worst:SetChecked(s.mode ~= "BELOW")
        self.below:SetChecked(s.mode == "BELOW")
        self.dots:SetChecked(s.dots)
        local list = E.ordered or {}
        local marked = 0
        for _, e in ipairs(list) do if e.marked then marked = marked + 1 end end
        self.leftHead:SetText(marked > 0 and (T("|cffb84dff%d|r por mejorar · clic en una pieza para ver sus mejoras", "|cffb84dff%d|r to improve · click a piece for its upgrades")):format(marked)
            or T("Nada por mejorar: vas bien", "Nothing to improve: you're fine"))
        self.bar:SetValue(E.Rating())
        for inv, b in pairs(self.slotButtons) do
            local only = SHOW_ONLY[inv]
            local e = E.byInv and E.byInv[inv]
            local link = GetInventoryItemLink("player", inv)
            local tex = link and GetInventoryItemTexture("player", inv)
            b.icon:SetTexture(tex or EmptyTexture((only or E.BY_INV[inv] or {}).g))
            b.icon:SetDesaturated(not link)
            local q = link and GetInventoryItemQuality and GetInventoryItemQuality("player", inv)
            local c = q and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q]
            if c and q >= 2 then b.border:SetColorTexture(c.r, c.g, c.b, 1) else b.border:SetColorTexture(0.25, 0.25, 0.25, 1) end
            b.sel:SetShown(self.selected == inv)
            if only or not e then
                b.dot:Hide()
                b.pct:SetText("")
                b.pctBg:Hide()
            else
                b.dot:SetShown(e.marked or false)
                if e.empty then
                    b.pct:SetText(e.skip and "" or "|cff808080-|r")
                    b.pctBg:SetShown(not e.skip)
                elseif e.pending then
                    b.pct:SetText("|cff808080...|r")
                    b.pctBg:Show()
                else
                    local pct = E.Percent(e) or 0
                    b.pct:SetText(PctColor(pct) .. pct .. "%|r")
                    b.pctBg:Show()
                end
            end
        end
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

    -- One upgrade as a list entry. src: "quest" | "dungeon" | "drop" | "craft"
    local function ItemEntry(src, inv, info, extra)
        local en = { item = true, inv = inv, info = info, id = info and info.id }
        for k, v in pairs(extra or {}) do en[k] = v end
        en.trinket = E.BY_INV[inv] and E.BY_INV[inv].noScore or nil
        return en
    end

    function F:RenderDetail()
        local inv = self.selected
        local s = inv and E.BY_INV[inv]
        local e = s and E.byInv and E.byInv[inv]
        local collapsed = E.Settings().collapsed
        local entries = {}
        local function Section(key, text)
            entries[#entries + 1] = { section = key, text = text }
            return not collapsed[key]
        end
        local function Note(text) entries[#entries + 1] = { note = text } end

        -- Following: every upgrade you follow, whatever piece it is for
        local tracked = E.TrackedList()
        if #tracked > 0 and Section("TRACK", (T("Siguiendo (%d)", "Following (%d)")):format(#tracked)) then
            for _, t in ipairs(tracked) do
                local r = t.rec
                local okInfo, info = pcall(ns.GetItem, t.id)
                if not okInfo or type(info) ~= "table" then info = { id = t.id, icon = 134400 } end
                local slot = E.BY_INV[r.inv]
                local en = ItemEntry("track", r.inv, info, { trackRec = r, tracked = true })
                local where = slot and E.SlotName(slot) or ""
                if r.kind == "quest" and r.qid then
                    local rec = ns.Quest(r.qid)
                    en.qid = r.qid
                    en.line2 = where .. " · " .. T("misión", "quest") .. ": " .. (rec and rec.name or "?")
                elseif r.kind == "dungeon" and r.dkey then
                    local d = E.DungeonByKey(r.dkey)
                    en.dungeon = d
                    en.line2 = where .. " · " .. (d and ns.DungeonName(d) or r.dkey)
                elseif r.kind == "drop" and r.npc then
                    en.npc = r.npc
                    en.line2 = where .. " · " .. (r.npc.name or "?") .. " " .. NpcLevelText(r.npc) .. " |cff808080" .. E.NpcZoneName(r.npc) .. "|r"
                elseif r.kind == "craft" then
                    en.craftLine = r.prof or T("Fabricado", "Crafted")
                    en.line2 = where .. " · " .. T("fabricado", "crafted") .. (r.prof and (": " .. r.prof) or "")
                    -- si te la hace alguien de la hermandad: quién, y el mismo clic que en «Fabricado»
                    local okG, gc = pcall(E.GuildCraftFor, t.id, r)
                    if okG and gc then
                        en.craft = gc
                        en.line2 = en.line2 .. " · |cff66ccff" .. T("Te la hace", "Made by") .. ":|r " .. E.CrafterNames(gc.guild)
                    end
                else
                    en.line2 = where
                end
                entries[#entries + 1] = en
            end
        end

        if not s then
            self.dTitle:SetText(T("Elige una pieza a la izquierda", "Pick a piece on the left"))
            self.weaponBar:Hide()
            self.dInfo:SetText("")
        else
            local trinket = s.noScore
            self.dTitle:SetText(trinket and T("Abalorios que puedes conseguir", "Trinkets you can get")
                or (T("Mejoras para: %s", "Upgrades for: %s")):format(E.SlotName(s)))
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
            if trinket then
                local link = GetInventoryItemLink("player", inv)
                now = E.SlotName(s) .. " · " .. (link and (T("ahora: %s", "now: %s")):format(link) or T("ahora: vacía", "now: empty"))
            elseif e and e.empty then now = T("ahora: vacía", "now: empty")
            elseif e and e.name and e.score then now = (T("ahora: %s (%d%% de lo normal a tu nivel)", "now: %s (%d%% of normal for your level)")):format("|cff" .. QualityHex(e.quality) .. e.name .. "|r", E.Percent(e) or 0)
            elseif e and e.name then now = (T("ahora: %s (nivel de objeto %d)", "now: %s (item level %d)")):format("|cff" .. QualityHex(e.quality) .. e.name .. "|r", e.ilvl or 0) end
            local why = ReasonText(e)
            self.dInfo:SetText((now or "") .. (why and ("  |cffb84dff" .. why .. "|r") or ""))
            if self.loading then
                Note(T("Buscando mejoras...", "Looking for upgrades..."))
            elseif self.upgrades then
                local u = self.upgrades
                if trinket then Note(T("Sin %: pasa el ratón para ver su efecto y decide tú.", "No %: hover to see its effect and decide yourself.")) end
                -- Quests
                if Section("QUEST", (T("Misiones (%d)", "Quests (%d)")):format(#u.quests)) then
                    if #u.quests == 0 then Note(trinket and T("Ninguna misión de tu nivel da un abalorio.", "No quest at your level gives a trinket.") or T("Ninguna misión de tu nivel da algo mejor para aquí.", "No quest at your level gives something better for this slot.")) end
                    for _, q in ipairs(u.quests) do
                        -- la mejor recompensa de cada misión; de abalorios, todas (no se sabe cuál es mejor)
                        for i, it in ipairs(q.items or {}) do
                            if i > 1 and not trinket then break end
                            local hex = Kit().DifficultyHex and Kit().DifficultyHex(q.questLevel) or "ffd100"
                            local chain = (not q.ready) and (" |cffff8800(" .. T("cadena", "chain") .. ")|r") or ""
                            local zone = ns.QuestZoneName and ns.QuestZoneName(q.rec) or ""
                            entries[#entries + 1] = ItemEntry("quest", inv, it.info, {
                                data = it, quest = q, qid = q.qid,
                                line2 = ("|cff%s[%d]|r |cffffffff%s|r%s%s"):format(hex, q.questLevel, q.rec.name, chain, zone ~= "" and (" |cff808080" .. zone .. "|r") or ""),
                                trackRec = { inv = inv, kind = "quest", qid = q.qid } })
                        end
                    end
                end
                -- Dungeons
                local n = 0
                for _, x in ipairs(u.dungeons) do n = n + #x.items end
                if Section("DUNGEON", (T("Mazmorras (%d)", "Dungeons (%d)")):format(n)) then
                    if u.noDungeons then Note(T("Plan de Mazmorra no está cargado.", "Dungeon Plan is not loaded."))
                    elseif n == 0 then Note(trinket and T("Ninguna mazmorra de tu nivel suelta un abalorio.", "No dungeon at your level drops a trinket.") or T("Ninguna mazmorra de tu nivel suelta algo mejor para aquí.", "No dungeon at your level drops something better for this slot.")) end
                    for _, x in ipairs(u.dungeons) do
                        for _, it in ipairs(x.items) do
                            local src = it.sources and it.sources[1]
                            local kind, who = "", ""
                            if src then
                                kind = (src.kind == "BOSS" and T("jefe", "boss")) or (src.kind == "QUEST" and T("misión", "quest")) or T("bicho", "mob")
                                who = (src.npc and src.npc.name) or (src.quest and src.quest.rec and src.quest.rec.name) or ""
                            end
                            entries[#entries + 1] = ItemEntry("dungeon", inv, it.info, {
                                data = it, dungeon = x.d, loot = it,
                                line2 = (ns.DungeonIconText and ns.DungeonIconText(12) or "") .. " |cffffffff" .. ns.DungeonName(x.d) .. "|r"
                                    .. (who ~= "" and (" · " .. who) or "") .. (kind ~= "" and (" |cff808080(" .. kind .. ")|r") or ""),
                                trackRec = { inv = inv, kind = "dungeon", dkey = x.d.key } })
                        end
                    end
                end
                -- Drops (mobs outside dungeons)
                local drops = u.drops or {}
                if Section("DROP", (T("Drops (%d)", "Drops (%d)")):format(#drops)) then
                    if u.noDrops then Note(T("Sin datos de botín (hace falta Questie).", "No loot data (Questie is needed)."))
                    elseif #drops == 0 then Note(u.dropPending and T("Cargando objetos...", "Loading items...")
                        or trinket and T("Ningún bicho de tu nivel suelta un abalorio.", "No mob at your level drops a trinket.")
                        or T("Ningún bicho de tu nivel suelta algo mejor para aquí.", "No mob at your level drops something better for this slot.")) end
                    for _, it in ipairs(drops) do
                        local npc = it.npc
                        local zone = E.NpcZoneName(npc)
                        entries[#entries + 1] = ItemEntry("drop", inv, it.info, {
                            data = it, npc = npc, many = it.many, droppers = it.droppers,
                            line2 = "|cffffffff" .. (npc.name or "?") .. "|r " .. NpcLevelText(npc) .. NpcRankText(npc)
                                .. (zone ~= "" and (" |cff808080" .. zone .. "|r") or "")
                                .. (npc.chance and (" |cffffffff" .. npc.chance .. "%|r") or "")
                                .. (it.many and (" |cff808080(+" .. math.max(0, (it.droppers or 1) - 1) .. ")|r") or ""),
                            trackRec = { inv = inv, kind = "drop", npc = { id = npc.id, name = npc.name, min = npc.min, max = npc.max, rank = npc.rank, chance = npc.chance, zone = npc.zone } } })
                    end
                    if (u.dropTotal or 0) > #drops then
                        Note((trinket and T("Y %d más (solo salen %d).", "And %d more (only %d are shown).")
                            or T("Y %d más (solo salen las %d mejores).", "And %d more (only the best %d are shown).")):format(u.dropTotal - #drops, #drops))
                    end
                end
                -- Crafted
                local crafts = u.crafts or {}
                local fromGuild = 0
                for _, it in ipairs(crafts) do if E.IsGuildCraft(it.craft) then fromGuild = fromGuild + 1 end end
                local craftTitle = fromGuild > 0
                    and (T("Fabricado (%d · %d de la hermandad)", "Crafted (%d · %d from your guild)")):format(#crafts, fromGuild)
                    or (T("Fabricado (%d)", "Crafted (%d)")):format(#crafts)
                if Section("CRAFT", craftTitle) then
                    if u.noOficios then Note(T("Plan de Oficios no está cargado.", "Profession Plan is not loaded."))
                    elseif #crafts == 0 then Note(u.craftPending and T("Cargando objetos...", "Loading items...")
                        or trinket and T("No hay abalorios fabricados para tu nivel.", "No crafted trinkets for your level.")
                        or T("Nada que sepas hacer, puedas aprender o te haga la hermandad mejora esto.", "Nothing you can make, learn or get from your guild improves this.")) end
                    for _, it in ipairs(crafts) do
                        local c = it.craft
                        local status
                        if c.known then
                            local miss = c.missing and #c.missing or 0
                            status = "|cff40ff40" .. T("Lo sabes hacer", "You can make it") .. "|r"
                                .. (miss > 0 and (" |cff808080· " .. (T("faltan %d", "%d missing")):format(miss) .. "|r") or "")
                        elseif c.nobody then
                            status = "|cff9d9d9d" .. T("Nadie aún", "Nobody yet") .. "|r"
                                .. (c.priceText and (" |cff808080·|r " .. c.priceText) or "") .. " |cffffd100[" .. T("Tablón", "Board") .. "]|r"
                        elseif c.guild and c.guild[1] then
                            status = "|cff66ccff" .. T("Te la hace", "Made by") .. ":|r " .. E.CrafterNames(c.guild)
                        else
                            local what = c.source and c.source.short and (" · " .. c.source.short) or ""
                            local skill = (c.skill or 0) > (c.rank or 0)
                                and (" · |cffff8800" .. (T("pide %d (tienes %d)", "needs %d (you have %d)")):format(c.skill, c.rank or 0) .. "|r") or ""
                            status = "|cffffb040" .. T("Puedes aprender la receta", "You can learn the recipe") .. "|r|cff808080" .. what .. "|r" .. skill
                        end
                        entries[#entries + 1] = ItemEntry("craft", inv, it.info, {
                            data = it, craft = c,
                            line2 = "|cffb0b0b0" .. (c.prof or "") .. "|r · " .. status,
                            trackRec = { inv = inv, kind = "craft", prof = c.prof, line = c.line, known = c.known or nil } })
                    end
                end
            end
        end

        local kit = Kit()
        local y, lvl = 0, UnitLevel("player") or 1
        for i, en in ipairs(entries) do
            local row = self.listRows[i] or CreateListRow(self.content)
            self.listRows[i] = row
            row.entry = en
            row.result = nil
            row.trendKind, row.trendDiff, row.trendEmpty = nil, nil, nil
            local h = en.section and HEAD_H or (en.note and NOTE_H or ITEM_H)
            row:SetHeight(h)
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", 0, -y)
            row:SetPoint("RIGHT", self.content, "RIGHT")
            y = y + h
            row.header:SetText("")
            row.line1:SetText("")
            row.line2:SetText("")
            row.fold:Hide()
            row.icon:Hide()
            row.icon.guild:Hide()
            row.icon.data = nil
            row.star:Hide()
            row.dp:Hide()
            row.bell:Hide()
            row.bg:SetColorTexture(1, 1, 1, (i % 2 == 0) and 0.03 or 0)
            if en.section then
                row.fold:SetTexture(collapsed[en.section] and PLUS or MINUS)
                row.fold:Show()
                row.header:SetText(en.text)
                row.bg:SetColorTexture(0.72, 0.3, 1, en.section == "TRACK" and 0.24 or 0.14)
            elseif en.note then
                row.header:SetText("|cff9d9d9d" .. en.note .. "|r")
            else
                local info = en.info
                if info then
                    row.icon.data = en.data or { info = info }
                    row.icon.tex:SetTexture(info.icon or 134400)
                    if kit.QualityColor then row.icon.border:SetColorTexture(kit.QualityColor(info.quality)) end
                    row.icon:Show()
                    if E.IsGuildCraft(en.craft) then row.icon.guild:Show() end
                end
                local slotEntry = E.byInv and E.byInv[en.inv]
                local kind, diff
                if info and slotEntry then kind, diff = E.CompareInfo(info, en.inv) end
                row.trendKind, row.trendDiff, row.trendEmpty = kind, diff, slotEntry and slotEntry.empty or nil
                local need = info and (info.reqLevel or 1) > lvl and (" |cffff8800(" .. (T("nivel %d", "level %d")):format(info.reqLevel) .. ")|r") or ""
                row.line1:SetText((info and ns.ItemLinkOrName(info) or "?") .. TrendText(kind, diff) .. need)
                row.line2:SetText(en.line2 or "")
                if en.id then
                    row.star:Show()
                    local on = E.IsTracked(en.id)
                    row.star.tex:SetDesaturated(not on)
                    row.star.tex:SetAlpha(on and 1 or 0.35)
                end
                if en.dungeon then row.dp:Show() end
                row.bell:Update(en.npc)
                if en.tracked then row.bg:SetColorTexture(1, 0.82, 0, (i % 2 == 0) and 0.07 or 0.04) end
            end
            row:Show()
        end
        for i = #entries + 1, #self.listRows do self.listRows[i]:Hide() end
        self.content:SetHeight(math.max(1, y))
    end

    function F:ApplyLanguage()
        for _, fn in ipairs(texts) do fn() end
        if self:IsShown() then self:Render() end
    end

    F:SetScript("OnShow", function(self)
        E.Evaluate()
        self:RefreshModel()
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
            return T("|cffffd100Clic|r: abre Plan de Equipo con la pieza que más conviene mejorar.\n|cffffd100Clic derecho|r: su página en Kaballaddon.",
                "|cffffd100Click|r: opens Gear Plan on the piece most worth improving.\n|cffffd100Right-click|r: its Kaballaddon page.")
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
-- Lo que faltaba por llegar (piezas fabricadas o drops cuyos datos aún no tenía el juego): se vuelve a mirar
local function RetryPending()
    if not (F and F:IsShown() and F.upgrades) or F.retry then return end
    local u = F.upgrades
    if not (u.craftPending or u.dropPending) then return end
    F.retry = true
    C_Timer.After(1.5, function()
        F.retry = false
        local s = F.selected and E.BY_INV[F.selected]
        if not (s and F.upgrades == u and F:IsShown()) then return end
        if u.craftPending then
            local ok, crafts, pendingMore, noOficios = pcall(E.CraftedUpgrades, s)
            if ok then u.crafts, u.craftPending, u.noOficios = crafts, pendingMore, noOficios end
        end
        if u.dropPending then
            u.dropPending = false
            E.WorldDrops(s, function(list, pendingMore, noData, total)
                if F.upgrades ~= u then return end
                u.drops, u.dropPending, u.noDrops, u.dropTotal = list, pendingMore, noData, total
                if F:IsShown() then F:RenderDetail() end
            end)
        end
        F:RenderDetail()
    end)
end

ev:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_LOGIN" then
        HookSlots()
        pcall(E.CreateMinimapButton)
        C_Timer.After(2, E.RefreshDots)
    elseif event == "GET_ITEM_INFO_RECEIVED" then
        if (CharacterFrame and CharacterFrame:IsShown()) or (F and F:IsShown()) then Later() end
        RetryPending()
    elseif event == "PLAYER_EQUIPMENT_CHANGED" then
        -- lo que sigues y ya llevas puesto deja de seguirse
        pcall(E.PruneTracked)
        if F and F:IsShown() and F.RefreshModel then F:RefreshModel() end
        Later()
    else
        Later()
    end
end)

SLASH_PLANDEEQUIPO1 = "/equipo"
SLASH_PLANDEEQUIPO2 = "/gearplan"
SlashCmdList.PLANDEEQUIPO = function(msg)
    -- el nombre del bicho va tal cual, sin pasar a minúsculas
    local cmd, arg = (msg or ""):match("^%s*(%S*)%s*(.-)$")
    cmd = cmd:lower()
    if cmd == "campana" or cmd == "bell" then E.Bell.Command(arg) return end
    msg = (msg or ""):lower()
    if msg == "peor" or msg == "worst" then
        E.Settings().mode = "WORST"; E.RefreshDots()
    elseif msg == "media" or msg == "below" then
        E.Settings().mode = "BELOW"; E.RefreshDots()
    elseif msg == "info" then
        E.SetTooltipShown(not E.Settings().tooltip)
        print("|cffb84dffPlan de Equipo:|r " .. (E.Settings().tooltip and T("% de mejora al pasar el ratón: sí", "% upgrade on hover: on") or T("% de mejora al pasar el ratón: no", "% upgrade on hover: off")))
    elseif msg == "diag" then
        E.Diag(F and F.selected)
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
