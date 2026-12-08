-- Plan de Encargos: el tablón, el formulario de nuevo encargo, la ventana emergente y la propina.
-- Todas las ventanas grandes se registran en el núcleo: nunca se pisan.
local ADDON, ns = ...
local K = Kaballaddon
local L = function(s) return ns.L(s) end

local GOLD = 10000
local function Gold(c)
    if GetCoinTextureString then return GetCoinTextureString(c) end
    return (math.floor(c / GOLD)) .. " oro"
end

local STATUS_TEXT = {
    abierto = { "Abierto", "Open", "40ff40" }, cogido = { "Cogido", "Taken", "ffd100" },
    entregado = { "Entregado", "Delivered", "66ccff" }, recibido = { "Recibido", "Received", "aaaaaa" },
    cancelado = { "Cancelado", "Cancelled", "888888" }, caducado = { "Caducado", "Expired", "888888" },
}
function ns.StatusText(r)
    local st = ns.Status(r)
    local t = STATUS_TEXT[st]
    local text = K.Color(t[3], ns.Pick(t))
    local got = ns.Takers(r)
    if (st == "cogido" or st == "entregado" or (st == "abierto" and #got > 0)) and got[1] then
        local names = {}
        for _, v in ipairs(got) do names[#names + 1] = ns.First(v.name) end
        text = text .. " · " .. table.concat(names, ", ")
    end
    return text, st
end

---------------------------------------------------------------------------
-- Detalle (tooltip)
---------------------------------------------------------------------------
function ns.Tooltip(owner, r)
    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    GameTooltip:AddLine(ns.Label(r), 1, 0.82, 0)
    GameTooltip:AddLine(ns.Pick(ns.TYPE[r.type].name) .. " · " .. (L("pide %s")):format(ns.First(r.creator) or "?"), 0.8, 0.8, 0.8)
    if r.prof then GameTooltip:AddLine(L("Profesión: ") .. ns.ProfName(r.prof), 1, 1, 1) end
    if r.mats and ns.MAT[r.mats] then GameTooltip:AddLine(L("Materiales: ") .. ns.Pick(ns.MAT[r.mats].name), 1, 1, 1) end
    if ns.TYPE[r.type].group then
        GameTooltip:AddLine((L("Plazas: %s · %s")):format(ns.SlotsText(r.slots), r.date and date("%d/%m %H:%M", r.date) or "?"), 1, 1, 1)
        if r.lv then GameTooltip:AddLine((L("Nivel mínimo: %d")):format(r.lv), 1, 1, 1) end
    elseif r.date then
        GameTooltip:AddLine((L("Caduca: %s")):format(date("%d/%m", r.date)), 1, 1, 1)
    end
    if r.target then GameTooltip:AddLine((L("Solo para %s")):format(ns.First(r.target)), 1, 0.6, 0.2) end
    if r.note then GameTooltip:AddLine(r.note, 0.9, 0.9, 0.9, true) end
    local text = ns.StatusText(r)
    GameTooltip:AddLine(L("Estado: ") .. text, 1, 1, 1)
    local _, wait = ns.Takers(r)
    if #wait > 0 then
        local names = {}
        for _, v in ipairs(wait) do names[#names + 1] = ns.First(v.name) end
        GameTooltip:AddLine(L("En espera: ") .. table.concat(names, ", "), 0.7, 0.7, 0.7, true)
    end
    if #(r.drop or {}) > 0 then GameTooltip:AddLine(L("Lo soltaron: ") .. table.concat(r.drop, ", "), 0.7, 0.7, 0.7, true) end
    if r.net then GameTooltip:AddLine(L("No está en el calendario: solo lo ven los que tienen el addon."), 1, 0.5, 0.3, true) end
    if r.gone then GameTooltip:AddLine(L("Ya no está en el calendario (lo han borrado a mano)."), 1, 0.5, 0.3, true) end
    GameTooltip:Show()
end

---------------------------------------------------------------------------
-- Botones de cada encargo según quién eres
---------------------------------------------------------------------------
-- Devuelve hasta dos { text, func, tip }
function ns.Actions(r)
    local st = ns.Status(r)
    local out = {}
    if r.state ~= "ab" or st == "caducado" then return out end
    if ns.IsMine(r) then
        if r.want then
            out[#out + 1] = { L("Terminar"), function() if r.want == "re" then ns.Received(r) else ns.Cancel(r) end end,
                L("El juego pidió otro clic para guardar el cambio en el calendario.") }
        else
            local got = ns.Takers(r)
            if #got > 0 then out[#out + 1] = { L("Recibido"), function() ns.Received(r) end, L("Ya te ha llegado: lo cierra y te deja dar propina.") } end
            out[#out + 1] = { L("Cancelar"), function() ns.Cancel(r) end, L("Ya no lo necesitas: queda marcado como cancelado.") }
            if r.dirty and #out < 2 then out[#out + 1] = { L("Guardar"), function() ns.SaveChanges(r) end, L("Guarda en el calendario quién lo ha soltado.") } end
        end
        return out
    end
    local mine = ns.HasTaken(r, ns.Me())
    if mine == "got" then
        if not r.done[ns.Me()] then out[#out + 1] = { L("Hecho"), function() ns.Done(r) end, L("Ya lo tienes: avisa a quien lo pidió.") } end
        out[#out + 1] = { L("Soltar"), function() ns.ConfirmDrop(r) end, L("No puedes hacerlo: pasa al siguiente.") }
    elseif mine == "wait" then
        out[#out + 1] = { L("Soltar"), function() ns.ConfirmDrop(r) end, L("Sales de la lista de espera.") }
    elseif not ns.IsDropped(r, ns.Me()) and st ~= "cogido" and st ~= "entregado" then
        if not r.target or ns.Same(r.target, ns.Me()) then
            out[#out + 1] = { L("Coger"), function() ns.TakeClicked(r) end, L("Te apuntas al evento: si eres el primero, es tuyo.") }
        end
    end
    return out
end

function ns.ConfirmDrop(r)
    K.Notice((L("¿Soltar %s?\n\nPasará al siguiente de la lista y tú no podrás volver a cogerlo.")):format(ns.Label(r)),
        L("Soltar"), function() ns.Drop(r) end)
end

-- Coger: en mazmorras y ayudas se elige rol
function ns.TakeClicked(r)
    if ns.TYPE[r.type].group and ns.ParseSlots(r.slots).t then
        ns.AskRole(r)
    else
        ns.Take(r)
    end
end

local roleFrame
function ns.AskRole(r)
    if not roleFrame then
        roleFrame = K.Panel("KbEncargosRole", 260, 96)
        roleFrame:SetFrameStrata("DIALOG")
        roleFrame:SetPoint("CENTER", 0, 120)
        roleFrame:EnableMouse(true)
        roleFrame.text = K.Text(roleFrame, 12)
        roleFrame.text:SetPoint("TOPLEFT", 12, -12)
        roleFrame.text:SetWidth(236)
        roleFrame.btn = {}
        for i, k in ipairs({ "t", "s", "d" }) do
            local b = K.Button(roleFrame, ns.Pick(ns.ROLES[k]), 76, 24)
            b:SetPoint("BOTTOMLEFT", 10 + (i - 1) * 80, 12)
            roleFrame.btn[k] = b
        end
        tinsert(UISpecialFrames, "KbEncargosRole")
    end
    roleFrame.text:SetText((L("¿Con qué rol vas a %s?")):format(ns.Label(r)))
    -- el rol de tu build (Plan de Misiones) va marcado; los que ya están llenos, apagados
    local mine = ns.MyRole()
    for k, b in pairs(roleFrame.btn) do
        b:SetScript("OnClick", function() roleFrame:Hide(); ns.Take(r, k) end)
        local name = ns.Pick(ns.ROLES[k])
        b:SetText(k == mine and ("|cff40ff40" .. name .. "|r") or name)
        b:SetEnabled(ns.RoleFree(r, k))
    end
    roleFrame:Show()
end

---------------------------------------------------------------------------
-- El tablón
---------------------------------------------------------------------------
local board
local ROWS = 12
local TABS = {
    { key = "open", name = { "Abiertos", "Open" } },
    { key = "mine", name = { "Mis encargos", "My requests" } },
    { key = "taken", name = { "Los que he cogido", "Taken by me" } },
    { key = "history", name = { "Historial", "History" } },
}

local function ListFor(tab)
    local out = {}
    for _, r in pairs(ns.db.reqs) do
        local st = ns.Status(r)
        local active = r.state == "ab" and st ~= "caducado" and not r.gone
        local ok = false
        if tab == "open" then ok = active and not ns.IsMine(r) and (not r.target or ns.Same(r.target, ns.Me()))
        elseif tab == "mine" then ok = active and ns.IsMine(r)
        elseif tab == "taken" then ok = active and ns.HasTaken(r, ns.Me()) ~= nil
        elseif tab == "history" then ok = not active end
        if ok then out[#out + 1] = r end
    end
    table.sort(out, function(a, b)
        if tab == "history" then return (a.date or 0) > (b.date or 0) end
        local fa, fb = ns.ForMe(a) and 0 or 1, ns.ForMe(b) and 0 or 1
        if fa ~= fb then return fa < fb end
        return (a.date or 0) < (b.date or 0)
    end)
    return out
end

local function PaintBoard()
    if not (board and board:IsShown()) then return end
    for i, t in ipairs(TABS) do
        local n = #ListFor(t.key)
        board.tabs[i]:SetText(ns.Pick(t.name) .. (n > 0 and (" (" .. n .. ")") or ""))
        board.tabs[i]:SetEnabled(board.tab ~= t.key)
    end
    local list = ListFor(board.tab)
    local maxOff = math.max(0, #list - ROWS)
    board.offset = math.min(board.offset or 0, maxOff)
    for i, row in ipairs(board.rows) do
        local r = list[i + board.offset]
        row.rec = r or false
        if r then
            row.icon:SetTexture(ns.ItemIcon(r.item) or ns.TYPE[r.type].icon)
            local forMe = board.tab == "open" and ns.ForMe(r)
            row.name:SetText((forMe and "|cff40ff40" or "|cffffffff") .. ns.Label(r) .. "|r")
            row.who:SetText(ns.First(r.creator) or "?")
            row.state:SetText((ns.StatusText(r)))
            row.when:SetText(ns.Deadline(r))
            local acts = ns.Actions(r)
            for j, b in ipairs(row.btn) do
                local a = acts[j]
                if a then
                    b:SetText(a[1])
                    b:SetScript("OnClick", function() K.Safe("encargos botón", a[2]) ; PaintBoard() end)
                    b:SetScript("OnEnter", function(self)
                        GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:AddLine(a[3], 1, 1, 1, true); GameTooltip:Show()
                    end)
                    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
                    b:Show()
                else
                    b:Hide()
                end
            end
            row.sel:SetShown(board.selected == r.code)
            row:Show()
        else
            row:Hide()
        end
    end
    local empty = {
        open = L("No hay encargos abiertos. Pide tú algo con «Nuevo encargo»."),
        mine = L("No tienes encargos abiertos."),
        taken = L("No has cogido ningún encargo."),
        history = L("Aquí salen los encargos cerrados, cancelados o caducados."),
    }
    board.empty:SetText(#list == 0 and empty[board.tab] or "")
    board.foot:SetText((L("Último repaso del calendario: %s. Los que puedes hacer tú salen en verde.")):format(
        ns.db.lastSync and K.Ago(ns.db.lastSync) or L("nunca")))
    board.more:SetText(#list > ROWS and (("%d-%d / %d"):format(board.offset + 1, math.min(#list, board.offset + ROWS), #list)) or "")
end
ns.PaintBoard = PaintBoard
table.insert(ns.listeners, PaintBoard)

local function BuildBoard()
    board = K.Panel("KbEncargosBoard", 640, 430)
    board:SetFrameStrata("HIGH")
    board:SetPoint("CENTER", 0, 30)
    board:EnableMouse(true)
    board:SetMovable(true)
    board:RegisterForDrag("LeftButton")
    board:SetScript("OnDragStart", board.StartMoving)
    board:SetScript("OnDragStop", board.StopMovingOrSizing)
    board:Hide()
    tinsert(UISpecialFrames, "KbEncargosBoard")
    local logo = board:CreateTexture(nil, "ARTWORK")
    logo:SetSize(20, 20)
    logo:SetPoint("TOPLEFT", 12, -10)
    logo:SetTexture("Interface\\Icons\\INV_Letter_15")
    local title = K.Text(board, 15, 0.83, 0.63, 0.09)
    title:SetPoint("LEFT", logo, "RIGHT", 6, 0)
    title:SetText(L("Plan de Encargos · tablón de la hermandad"))
    local close = CreateFrame("Button", nil, board, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", -2, -2)
    local new = K.Button(board, L("Nuevo encargo"), 120, 22)
    new:SetPoint("TOPRIGHT", -34, -10)
    new:SetScript("OnClick", function() ns.ShowForm() end)
    local sync = K.Button(board, L("Actualizar"), 90, 22)
    sync:SetPoint("RIGHT", new, "LEFT", -6, 0)
    sync:SetScript("OnClick", function()
        ns.Print(L("repasando el calendario..."))
        ns.Sync(function(n) if n then ns.Print((L("calendario repasado: %d encargos.")):format(n)) end end)
    end)
    board.tabs = {}
    for i, t in ipairs(TABS) do
        local b = K.Button(board, ns.Pick(t.name), 150, 22)
        b:SetPoint("TOPLEFT", 12 + (i - 1) * 154, -40)
        b:SetScript("OnClick", function() board.tab = t.key; board.offset = 0; PaintBoard() end)
        board.tabs[i] = b
    end
    for _, c in ipairs({ { L("Encargo"), 34 }, { L("Pide"), 262 }, { L("Estado"), 352 }, { L("Plazo"), 466 } }) do
        local h = K.Text(board, 11, 1, 0.82, 0)
        h:SetPoint("TOPLEFT", c[2], -70)
        h:SetText(c[1])
    end
    board.rows = {}
    for i = 1, ROWS do
        local row = CreateFrame("Button", nil, board)
        row:SetSize(616, 24)
        row:SetPoint("TOPLEFT", 12, -86 - (i - 1) * 25)
        row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
        row.sel = row:CreateTexture(nil, "BACKGROUND")
        row.sel:SetAllPoints()
        row.sel:SetColorTexture(0.83, 0.63, 0.09, 0.15)
        row.icon = row:CreateTexture(nil, "ARTWORK")
        row.icon:SetSize(20, 20)
        row.icon:SetPoint("LEFT", 0, 0)
        row.name = K.Text(row, 12); row.name:SetPoint("LEFT", 24, 0); row.name:SetWidth(222)
        if row.name.SetWordWrap then row.name:SetWordWrap(false) end
        row.who = K.Text(row, 11, 0.8, 0.8, 0.8); row.who:SetPoint("LEFT", 250, 0); row.who:SetWidth(86)
        row.state = K.Text(row, 11); row.state:SetPoint("LEFT", 340, 0); row.state:SetWidth(120)
        if row.state.SetWordWrap then row.state:SetWordWrap(false) end
        row.when = K.Text(row, 11, 0.8, 0.8, 0.8); row.when:SetPoint("LEFT", 454, 0); row.when:SetWidth(60)
        row.btn = {}
        for j = 1, 2 do
            local b = K.Button(row, "", 66, 20)
            b:SetPoint("RIGHT", -(2 - j) * 68, 0)
            row.btn[j] = b
        end
        row:SetScript("OnEnter", function(self) if self.rec then ns.Tooltip(self, self.rec) end end)
        row:SetScript("OnLeave", function() GameTooltip:Hide() end)
        row:SetScript("OnClick", function(self)
            if not self.rec then return end
            board.selected = self.rec.code
            -- se abre su evento por detrás: así el botón funciona a la primera
            ns.Preopen(self.rec)
            PaintBoard()
        end)
        board.rows[i] = row
    end
    board.empty = K.Text(board, 12, 0.7, 0.7, 0.7)
    board.empty:SetPoint("TOPLEFT", 40, -100)
    board.empty:SetWidth(560)
    board.foot = K.Text(board, 11, 0.7, 0.7, 0.7)
    board.foot:SetPoint("BOTTOMLEFT", 12, 12)
    board.foot:SetWidth(480)
    board.more = K.Text(board, 11, 0.7, 0.7, 0.7)
    board.more:SetPoint("BOTTOMRIGHT", -14, 12)
    board:EnableMouseWheel(true)
    board:SetScript("OnMouseWheel", function(_, delta)
        board.offset = math.max(0, (board.offset or 0) - delta * 3)
        PaintBoard()
    end)
    board.tab = "open"
    board.offset = 0
    board.selected = false
    for _, row in ipairs(board.rows) do row.rec = false end
    board:SetScript("OnShow", function()
        PaintBoard()
        if not ns.db.lastSync or time() - ns.db.lastSync > 120 then ns.Sync() end
    end)
    K.RegisterWindow(board)
end

function ns.ShowBoard(tab)
    if not board then BuildBoard() end
    if tab then board.tab = tab end
    board:Show()
    PaintBoard()
end
function ns.ToggleBoard()
    if board and board:IsShown() then board:Hide() else ns.ShowBoard() end
end

---------------------------------------------------------------------------
-- Nuevo encargo
---------------------------------------------------------------------------
local form

local function Edit(parent, w, numeric, max)
    local e = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
    e:SetSize(w, 20)
    e:SetAutoFocus(false)
    if numeric then e:SetNumeric(true) end
    if max then e:SetMaxLetters(max) end
    e:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    e:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    return e
end

local function Label(parent, text, x, y)
    local t = K.Text(parent, 12, 1, 0.82, 0)
    t:SetPoint("TOPLEFT", x, y)
    t:SetText(text)
    return t
end

local function Cycle(parent, w, values, get, set)
    local b = K.Button(parent, "", w, 22)
    local function Paint() b:SetText(get()) end
    b:SetScript("OnClick", function(_, button)
        set(button == "RightButton" and -1 or 1)
        Paint()
        if form and form.Layout then form.Layout() end
    end)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b.Paint = Paint
    return b
end

local function BuildForm()
    form = K.Panel("KbEncargosForm", 420, 400)
    form:SetFrameStrata("HIGH")
    form:SetPoint("CENTER", 0, 30)
    form:EnableMouse(true)
    form:SetMovable(true)
    form:RegisterForDrag("LeftButton")
    form:SetScript("OnDragStart", form.StartMoving)
    form:SetScript("OnDragStop", form.StopMovingOrSizing)
    form:Hide()
    tinsert(UISpecialFrames, "KbEncargosForm")
    local title = K.Text(form, 15, 0.83, 0.63, 0.09)
    title:SetPoint("TOPLEFT", 14, -12)
    title:SetText(L("Nuevo encargo"))
    local close = CreateFrame("Button", nil, form, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", -2, -2)
    form.s = { type = 1, prof = 0, mats = 1 }
    local X = 130

    Label(form, L("Tipo"), 16, -46)
    form.typeB = Cycle(form, 180, nil, function() return ns.Pick(ns.TYPES[form.s.type].name) end,
        function(d) form.s.type = (form.s.type - 1 + d) % #ns.TYPES + 1 end)
    form.typeB:SetPoint("TOPLEFT", X, -42)

    form.whatL = Label(form, L("Qué"), 16, -76)
    form.what = Edit(form, 260, false, 60)
    form.what:SetPoint("TOPLEFT", X + 6, -72)
    form.what:SetScript("OnTextChanged", function(self, user) if user then form.s.item = nil end end)
    form.whatHint = K.Text(form, 10, 0.6, 0.6, 0.6)
    form.whatHint:SetPoint("TOPLEFT", X, -94)
    form.whatHint:SetWidth(270)

    form.qtyL = Label(form, L("Cantidad"), 16, -116)
    form.qty = Edit(form, 50, true, 4)
    form.qty:SetPoint("TOPLEFT", X + 6, -112)

    form.profL = Label(form, L("Profesión"), 16, -146)
    form.profB = Cycle(form, 180, nil,
        function() return form.s.prof == 0 and L("Cualquiera") or ns.ProfName(ns.PROF_ORDER[form.s.prof]) end,
        function(d) form.s.prof = (form.s.prof + d) % (#ns.PROF_ORDER + 1) end)
    form.profB:SetPoint("TOPLEFT", X, -142)

    form.matsL = Label(form, L("Materiales"), 16, -176)
    form.matsB = Cycle(form, 180, nil, function() return ns.Pick(ns.MATS[form.s.mats].name) end,
        function(d) form.s.mats = (form.s.mats - 1 + d) % #ns.MATS + 1 end)
    form.matsB:SetPoint("TOPLEFT", X, -172)

    -- grupo: plazas por rol, nivel, día y hora
    form.slotsL = Label(form, L("Plazas"), 16, -116)
    form.tank = Edit(form, 30, true, 2); form.tank:SetPoint("TOPLEFT", X + 6, -112)
    form.heal = Edit(form, 30, true, 2); form.heal:SetPoint("TOPLEFT", X + 76, -112)
    form.dps = Edit(form, 30, true, 2); form.dps:SetPoint("TOPLEFT", X + 146, -112)
    form.slotsHint = K.Text(form, 10, 0.7, 0.7, 0.7)
    form.slotsHint:SetPoint("TOPLEFT", X + 6, -134)
    form.slotsHint:SetText(L("tanque          sanador          daño"))
    form.lvL = Label(form, L("Nivel mínimo"), 16, -156)
    form.lv = Edit(form, 40, true, 2); form.lv:SetPoint("TOPLEFT", X + 6, -152)
    form.whenL = Label(form, L("Cuándo"), 16, -186)
    form.dayOff = Edit(form, 30, true, 2); form.dayOff:SetPoint("TOPLEFT", X + 6, -182)
    form.dayHint = K.Text(form, 11, 0.8, 0.8, 0.8); form.dayHint:SetPoint("LEFT", form.dayOff, "RIGHT", 6, 0)
    form.dayHint:SetText(L("días desde hoy, a las"))
    form.hour = Edit(form, 50, false, 5); form.hour:SetPoint("LEFT", form.dayHint, "RIGHT", 10, 0)

    form.daysL = Label(form, L("Caduca en"), 16, -206)
    form.days = Edit(form, 30, true, 2); form.days:SetPoint("TOPLEFT", X + 6, -202)
    form.daysHint = K.Text(form, 11, 0.8, 0.8, 0.8); form.daysHint:SetPoint("LEFT", form.days, "RIGHT", 6, 0)
    form.daysHint:SetText(L("días"))

    Label(form, L("Para"), 16, -236)
    form.target = Edit(form, 140, false, 24); form.target:SetPoint("TOPLEFT", X + 6, -232)
    form.targetHint = K.Text(form, 10, 0.6, 0.6, 0.6); form.targetHint:SetPoint("LEFT", form.target, "RIGHT", 6, 0)
    form.targetHint:SetText(L("vacío: toda la hermandad"))

    Label(form, L("Nota"), 16, -266)
    form.note = Edit(form, 260, false, 80); form.note:SetPoint("TOPLEFT", X + 6, -262)

    form.info = K.Text(form, 11, 0.75, 0.75, 0.75)
    form.info:SetPoint("TOPLEFT", 16, -296)
    form.info:SetWidth(388)
    form.info:SetText(L("Se guarda como evento en el calendario de la hermandad (lo ve todo el mundo, también sin el addon). Le sale a quien pueda hacerlo y el primero que se apunta se lo queda."))

    form.publish = K.Button(form, L("Publicar"), 130, 26)
    form.publish:SetPoint("BOTTOMRIGHT", -16, 14)
    form.cancel = K.Button(form, L("Cancelar"), 100, 26)
    form.cancel:SetPoint("RIGHT", form.publish, "LEFT", -8, 0)
    form.cancel:SetScript("OnClick", function() form:Hide() end)
    form.publish:SetScript("OnClick", function()
        -- el clic de verdad: crear el evento lo pide
        local spec = ns.FormSpec()
        local ok, rec = ns.Publish(spec)
        if ok then form:Hide(); ns.ShowBoard("mine") else ns.Print(rec) end
    end)

    function form.Layout()
        local t = ns.TYPES[form.s.type]
        local group = t.group
        for _, w in ipairs({ form.qtyL, form.qty, form.profL, form.profB, form.matsL, form.matsB, form.daysL, form.days, form.daysHint }) do
            w:SetShown(not group)
        end
        for _, w in ipairs({ form.slotsL, form.tank, form.heal, form.dps, form.slotsHint, form.lvL, form.lv, form.whenL, form.dayOff, form.dayHint, form.hour }) do
            w:SetShown(group)
        end
        local craft = t.key == "fab"
        form.matsL:SetShown(craft); form.matsB:SetShown(craft)
        form.whatL:SetText(group and (t.key == "maz" and L("Mazmorra") or L("Qué")) or L("Objeto"))
        form.whatHint:SetText(group and L("Por ejemplo: Minas de la Muerte, o «Matar al élite de Desolace».")
            or L("Escribe el nombre o haz Mayús+clic en un objeto."))
        form.typeB.Paint(); form.profB.Paint(); form.matsB.Paint()
    end

    -- Mayús+clic en un objeto con el cuadro "Qué" activo: mete su enlace
    if hooksecurefunc then
        pcall(hooksecurefunc, "ChatEdit_InsertLink", function(link)
            if form and form:IsShown() and form.what.HasFocus and form.what:HasFocus() and type(link) == "string" then
                local id = ns.ItemIDFromLink(link)
                if id then
                    form.s.item = id
                    form.what:SetText(link:match("%[(.-)%]") or ns.ItemName(id) or "")
                end
            end
        end)
    end
    K.RegisterWindow(form)
end

function ns.FormSpec()
    local t = ns.TYPES[form.s.type]
    local label = form.what:GetText() or ""
    local item = form.s.item
    if not item and not t.group then
        local id, name = ns.ItemFromText(label)
        item = id
        label = name or label
    end
    local spec = { type = t.key, item = item, label = label, note = form.note:GetText(), target = form.target:GetText() }
    if spec.target == "" then spec.target = nil end
    if t.group then
        local tk, hl, dp = tonumber(form.tank:GetText() or ""), tonumber(form.heal:GetText() or ""), tonumber(form.dps:GetText() or "")
        if tk or hl or dp then spec.slots = ("t%ds%dd%d"):format(tk or 0, hl or 0, dp or 0) else spec.slots = "4" end
        spec.lv = tonumber(form.lv:GetText() or "")
        spec.dayOffset = tonumber(form.dayOff:GetText() or "") or 0
        local h, m = (form.hour:GetText() or ""):match("^(%d+)[:%.h]?(%d*)$")
        spec.hour, spec.minute = tonumber(h or "") or 21, tonumber(m or "") or 0
        if spec.hour > 23 then spec.hour = 21 end
        if spec.minute > 59 then spec.minute = 0 end
    else
        spec.qty = math.max(1, tonumber(form.qty:GetText() or "") or 1)
        spec.prof = form.s.prof > 0 and ns.PROF_ORDER[form.s.prof] or nil
        spec.mats = t.key == "fab" and ns.MATS[form.s.mats].key or nil
        spec.days = math.max(1, math.min(30, tonumber(form.days:GetText() or "") or 7))
    end
    return spec
end

-- pre (opcional, desde otros módulos): { item = id, label, prof = línea, target = nombre, note }
function ns.ShowForm(typeKey, pre)
    if not form then BuildForm() end
    form.s = { type = 1, prof = 0, mats = 1 }
    if typeKey then for i, t in ipairs(ns.TYPES) do if t.key == typeKey then form.s.type = i end end end
    for _, e in ipairs({ form.what, form.note, form.target, form.tank, form.heal, form.dps, form.lv }) do e:SetText("") end
    form.qty:SetText("1"); form.days:SetText("7"); form.dayOff:SetText("1"); form.hour:SetText("21:00")
    form.tank:SetText("1"); form.heal:SetText("1"); form.dps:SetText("3")
    if type(pre) == "table" then
        if pre.prof then for i, line in ipairs(ns.PROF_ORDER) do if line == pre.prof then form.s.prof = i end end end
        local label = pre.label or (pre.item and ns.ItemName(pre.item)) or ""
        form.what:SetText(label)
        form.s.item = pre.item -- después del texto: cambiarlo a mano lo borra
        if pre.target then form.target:SetText(pre.target) end
        if pre.note then form.note:SetText(pre.note) end
        -- grupos (Plan de Mazmorra): plazas por rol y nivel mínimo
        if type(pre.slots) == "table" then
            form.tank:SetText(tostring(pre.slots.t or 0))
            form.heal:SetText(tostring(pre.slots.s or 0))
            form.dps:SetText(tostring(pre.slots.d or 0))
        end
        if pre.lv then form.lv:SetText(tostring(pre.lv)) end
    end
    form.Layout()
    form:Show()
end

---------------------------------------------------------------------------
-- Ventana emergente: encargos que puedes hacer tú
---------------------------------------------------------------------------
local pop
local POPROWS = 5

local function BuildPopup()
    pop = K.Panel("KbEncargosPopup", 460, 90)
    pop:SetFrameStrata("HIGH")
    pop:SetPoint("TOP", 0, -140)
    pop:EnableMouse(true)
    pop:Hide()
    tinsert(UISpecialFrames, "KbEncargosPopup")
    pop.title = K.Text(pop, 14, 0.83, 0.63, 0.09)
    pop.title:SetPoint("TOPLEFT", 14, -12)
    local close = CreateFrame("Button", nil, pop, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", -2, -2)
    pop.rows = {}
    for i = 1, POPROWS do
        local row = CreateFrame("Frame", nil, pop)
        row:SetSize(436, 26)
        row:SetPoint("TOPLEFT", 12, -36 - (i - 1) * 28)
        row:EnableMouse(true)
        row.icon = row:CreateTexture(nil, "ARTWORK")
        row.icon:SetSize(22, 22); row.icon:SetPoint("LEFT")
        row.text = K.Text(row, 12); row.text:SetPoint("LEFT", 26, 0); row.text:SetWidth(220)
        if row.text.SetWordWrap then row.text:SetWordWrap(false) end
        row.take = K.Button(row, L("Coger"), 60, 22); row.take:SetPoint("RIGHT", -132, 0)
        row.view = K.Button(row, L("Ver"), 50, 22); row.view:SetPoint("RIGHT", -78, 0)
        row.no = K.Button(row, L("No me interesa"), 76, 22); row.no:SetPoint("RIGHT", 0, 0)
        row:SetScript("OnEnter", function(self) if self.rec then ns.Tooltip(self, self.rec) end end)
        row:SetScript("OnLeave", function() GameTooltip:Hide() end)
        pop.rows[i] = row
    end
    pop.list = {}
    for _, row in ipairs(pop.rows) do row.rec = false end
    pop.foot = K.Text(pop, 11, 0.7, 0.7, 0.7)
    pop.foot:SetWidth(436)
    pop:SetScript("OnHide", function() if pop.list then for _, r in ipairs(pop.list) do ns.db.popped[r.code] = true end end end)
    K.RegisterWindow(pop)
end

local function PaintPopup()
    if not (pop and pop:IsShown()) then return end
    local list = {}
    for _, r in ipairs(pop.list or {}) do if ns.ForMe(r) and not ns.db.dismissed[r.code] then list[#list + 1] = r end end
    if #list == 0 then pop:Hide() return end
    pop.title:SetText(#list == 1 and L("Hay un encargo que puedes hacer tú") or (L("Hay %d encargos que puedes hacer tú")):format(#list))
    for i, row in ipairs(pop.rows) do
        local r = list[i]
        row.rec = r or false
        if r then
            row.icon:SetTexture(ns.ItemIcon(r.item) or ns.TYPE[r.type].icon)
            row.text:SetText(ns.Label(r) .. " |cffaaaaaa· " .. (ns.First(r.creator) or "?") .. "|r")
            row.take:SetScript("OnClick", function() ns.TakeClicked(r); K.After(3, PaintPopup) end)
            row.view:SetScript("OnClick", function() pop:Hide(); ns.ShowBoard("open") end)
            row.no:SetScript("OnClick", function() ns.db.dismissed[r.code] = true; PaintPopup(); ns.Changed() end)
            row:Show()
        else
            row:Hide()
        end
    end
    local shown = math.min(#list, POPROWS)
    pop.foot:ClearAllPoints()
    pop.foot:SetPoint("TOPLEFT", 14, -40 - shown * 28)
    pop.foot:SetText(#list > POPROWS and (L("Y %d más en el tablón (/kb encargos).")):format(#list - POPROWS)
        or L("El primero que lo coge se lo queda. «No me interesa» no lo vuelve a enseñar."))
    pop:SetHeight(40 + shown * 28 + 30)
end
table.insert(ns.listeners, PaintPopup)

-- ¿Se puede sacar una ventana ahora? (sin combate, sin mazmorra y sin otra ventana abierta)
local function QuietMoment()
    if InCombatLockdown and InCombatLockdown() then return false end
    if IsInInstance then
        local ok, inside = pcall(IsInInstance)
        if ok and inside then return false end
    end
    if K.introHold or K.AnyWindowShown() then return false end
    return true
end

local waitingPopup = false
function ns.ShowPopupSoon(tries)
    if not ns.db.opts.popup then return end
    tries = tries or 0
    local list = {}
    for _, r in pairs(ns.db.reqs) do
        if ns.ForMe(r) and not ns.db.dismissed[r.code] and not ns.db.popped[r.code] then list[#list + 1] = r end
    end
    if #list == 0 then waitingPopup = false return end
    if not QuietMoment() then
        if tries < 120 then
            waitingPopup = true
            K.After(5, function() ns.ShowPopupSoon(tries + 1) end)
        end
        return
    end
    waitingPopup = false
    table.sort(list, function(a, b) return (a.date or 0) < (b.date or 0) end)
    if not pop then BuildPopup() end
    pop.list = list
    pop:Show()
    PaintPopup()
    -- el primero se abre por detrás: «Coger» funciona a la primera
    ns.Preopen(list[1])
end

function ns.OnNewRequest(rec)
    if ns.IsMine(rec) then return end
    if ns.ForMe(rec) then
        ns.Print((L("nuevo encargo que puedes hacer: %s (pide %s). /kb encargos")):format(ns.Label(rec), ns.First(rec.creator) or "?"))
        if not waitingPopup then K.After(1, function() ns.ShowPopupSoon() end) end
    end
end

---------------------------------------------------------------------------
-- ¿Lo has recibido? y la propina
---------------------------------------------------------------------------
local ask
function ns.AskReceived(rec, who)
    if not ask then
        ask = K.Panel("KbEncargosAsk", 340, 110)
        ask:SetFrameStrata("DIALOG")
        ask:SetPoint("TOP", 0, -180)
        ask:EnableMouse(true)
        ask:Hide()
        tinsert(UISpecialFrames, "KbEncargosAsk")
        ask.text = K.Text(ask, 12)
        ask.text:SetPoint("TOPLEFT", 14, -14)
        ask.text:SetWidth(312)
        ask.yes = K.Button(ask, L("Recibido"), 120, 24)
        ask.yes:SetPoint("BOTTOMRIGHT", ask, "BOTTOM", -4, 12)
        ask.no = K.Button(ask, L("Todavía no"), 120, 24)
        ask.no:SetPoint("BOTTOMLEFT", ask, "BOTTOM", 4, 12)
        ask.no:SetScript("OnClick", function() ask:Hide() end)
    end
    ask.text:SetText((L("%s dice que ya tiene tu encargo: %s.\n¿Te ha llegado?")):format(ns.First(who) or "?", ns.Label(rec)))
    ask.yes:SetScript("OnClick", function() ask:Hide(); ns.Received(rec) end)
    -- se abre su evento ya: así «Recibido» lo guarda a la primera
    ns.Preopen(rec)
    ask:Show()
end

local tip
local function MailOpen()
    local f = rawget(_G, "SendMailFrame") or rawget(_G, "MailFrame")
    return ns.mailOpen or (f and f.IsShown and f:IsShown()) or false
end
local function TradingWith(who)
    local f = rawget(_G, "TradeFrame")
    if not (f and f.IsShown and f:IsShown()) then return false end
    local name = UnitName and UnitName("NPC")
    return name and ns.Same(name, who)
end

-- Da la propina ahora si se puede (comercio o buzón); si no, la deja para el próximo buzón
function ns.GiveTip(rec, who, copper)
    if not copper or copper <= 0 then return end
    local money = GetMoney and GetMoney() or 0
    if money < copper + 30 then ns.Print(L("no llevas oro suficiente para esa propina.")) return end
    local target = ns.First(who)
    if TradingWith(who) and SetTradeMoney then
        local ok = pcall(SetTradeMoney, copper)
        if ok then
            ns.Print((L("he puesto %s en el comercio: pulsa «Comerciar».")):format(Gold(copper)))
            ns.Send("P", rec, copper)
            return
        end
    end
    if MailOpen() and SendMail and SetSendMailMoney then
        local subject = (L("Propina: encargo %s")):format(rec.code)
        local body = (L("Gracias por %s.")):format(ns.Label(rec))
        local ok1 = pcall(SetSendMailMoney, copper)
        local ok2 = ok1 and pcall(SendMail, target, subject, body)
        if ok2 then
            ns.Print((L("propina mandada por correo a %s: %s.")):format(target, Gold(copper)))
            ns.Send("P", rec, copper)
            return
        end
    end
    ns.db.tips[#ns.db.tips + 1] = { code = rec.code, to = target, amount = copper, t = time() }
    ns.Print((L("te recordaré la propina para %s (%s) la próxima vez que abras un buzón.")):format(target, Gold(copper)))
end

function ns.ShowTip(rec, who)
    if not tip then
        tip = K.Panel("KbEncargosTip", 380, 128)
        tip:SetFrameStrata("DIALOG")
        tip:SetPoint("TOP", 0, -180)
        tip:EnableMouse(true)
        tip:Hide()
        tinsert(UISpecialFrames, "KbEncargosTip")
        tip.text = K.Text(tip, 12)
        tip.text:SetPoint("TOPLEFT", 14, -14)
        tip.text:SetWidth(352)
        tip.b = {}
        for i, g in ipairs({ 1, 5, 10 }) do
            local b = K.Button(tip, g .. " " .. L("oro"), 60, 24)
            b:SetPoint("BOTTOMLEFT", 12 + (i - 1) * 64, 44)
            b.gold = g
            tip.b[i] = b
        end
        tip.other = Edit(tip, 40, true, 4)
        tip.other:SetPoint("BOTTOMLEFT", 212, 46)
        tip.otherB = K.Button(tip, L("Dar"), 50, 24)
        tip.otherB:SetPoint("LEFT", tip.other, "RIGHT", 6, 0)
        tip.no = K.Button(tip, L("No, gracias"), 110, 24)
        tip.no:SetPoint("BOTTOMRIGHT", -12, 12)
        tip.no:SetScript("OnClick", function() tip:Hide() end)
        tip.hint = K.Text(tip, 10, 0.6, 0.6, 0.6)
        tip.hint:SetPoint("BOTTOMLEFT", 14, 18)
        tip.hint:SetWidth(240)
    end
    tip.text:SetText((L("%s te ha hecho %s. ¿Le das propina?")):format(ns.First(who) or "?", ns.Label(rec)))
    for _, b in ipairs(tip.b) do
        b:SetScript("OnClick", function() tip:Hide(); ns.GiveTip(rec, who, b.gold * GOLD) end)
    end
    tip.otherB:SetScript("OnClick", function()
        local g = tonumber(tip.other:GetText() or "")
        if g and g > 0 then tip:Hide(); ns.GiveTip(rec, who, g * GOLD) end
    end)
    tip.other:SetText("")
    tip.hint:SetText(TradingWith(who) and L("Estás comerciando con él: se pone en el comercio.")
        or MailOpen() and L("Tienes el buzón abierto: se manda por correo (30 de cobre de franqueo).")
        or L("Si no estás en el buzón, te lo recuerdo en el próximo."))
    tip:Show()
end

-- En el buzón: propinas pendientes (un botón, un clic)
local mailTip
local function ShowMailTips()
    local t = ns.db.tips[1]
    if not t then if mailTip then mailTip:Hide() end return end
    if not mailTip then
        mailTip = K.Panel("KbEncargosMailTip", 300, 86)
        mailTip:SetFrameStrata("DIALOG")
        mailTip:EnableMouse(true)
        mailTip.text = K.Text(mailTip, 12)
        mailTip.text:SetPoint("TOPLEFT", 12, -12)
        mailTip.text:SetWidth(276)
        mailTip.send = K.Button(mailTip, L("Mandar"), 110, 24)
        mailTip.send:SetPoint("BOTTOMRIGHT", mailTip, "BOTTOM", -4, 10)
        mailTip.skip = K.Button(mailTip, L("Olvidarla"), 110, 24)
        mailTip.skip:SetPoint("BOTTOMLEFT", mailTip, "BOTTOM", 4, 10)
    end
    local anchor = rawget(_G, "MailFrame") or UIParent
    mailTip:ClearAllPoints()
    mailTip:SetPoint("TOPLEFT", anchor, "TOPRIGHT", 8, 0)
    local rec = ns.Get(t.code)
    mailTip.text:SetText((L("Propina pendiente: %s para %s por %s.")):format(Gold(t.amount), t.to, rec and ns.Label(rec) or t.code))
    mailTip.send:SetScript("OnClick", function()
        table.remove(ns.db.tips, 1)
        if rec then ns.GiveTip(rec, t.to, t.amount) end
        ShowMailTips()
    end)
    mailTip.skip:SetScript("OnClick", function() table.remove(ns.db.tips, 1); ShowMailTips() end)
    mailTip:Show()
end

---------------------------------------------------------------------------
-- Entregas: comercio y correo de quien tiene tu encargo
---------------------------------------------------------------------------
local tradeWith
local function MyTakenBy(name)
    for _, r in pairs(ns.db.reqs) do
        if ns.IsMine(r) and r.state == "ab" and ns.HasTaken(r, name) == "got" then return r end
    end
end
local asked = {}

function ns.InitEvents()
    K.On("MAIL_SHOW", function()
        ns.mailOpen = true
        K.After(0.5, ShowMailTips)
        K.After(1.5, function()
            if not GetInboxNumItems then return end
            local ok, n = pcall(GetInboxNumItems)
            for i = 1, (ok and n or 0) do
                local okH, _, _, sender = pcall(GetInboxHeaderInfo, i)
                if okH and type(sender) == "string" then
                    local r = MyTakenBy(sender)
                    if r and not asked[r.code] then asked[r.code] = true; ns.AskReceived(r, sender) end
                end
            end
        end)
    end)
    K.On("MAIL_CLOSED", function() ns.mailOpen = false; if mailTip then mailTip:Hide() end end)
    K.On("TRADE_SHOW", function()
        tradeWith = UnitName and UnitName("NPC") or nil
    end)
    K.On("TRADE_ACCEPT_UPDATE", function(me, them)
        if me == 1 and them == 1 and tradeWith then
            local r = MyTakenBy(tradeWith)
            if r and not asked[r.code] then
                local who = tradeWith
                K.After(1.5, function() asked[r.code] = true; ns.AskReceived(r, who) end)
            end
        end
    end)
    K.On("TRADE_CLOSED", function() K.After(2, function() tradeWith = nil end) end)
end

---------------------------------------------------------------------------
-- Tutorial (se abre desde el de Kaballaddon y desde la página del módulo)
---------------------------------------------------------------------------
local tut
local PAGES = {
    { { "Plan de Encargos", "Request Plan" },
      { "Un tablón de la hermandad para pedir lo que haga falta: que te fabriquen algo, conseguir materiales, o gente para una mazmorra o una misión.\n\nCada encargo se guarda como evento en el calendario de la hermandad, así lo ve todo el mundo aunque quien lo pidió no esté conectado (también quien no tiene el addon).",
        "A guild board to ask for whatever you need: crafting something, getting materials, or people for a dungeon or a quest.\n\nEach request is stored as an event in the guild calendar, so everyone sees it even when whoever asked is offline (also people without the addon)." }, img = "board" },
    { { "Pedir", "Asking" },
      { "Abre el tablón con /kb encargos (o desde la caballa) y pulsa «Nuevo encargo». Elige el tipo, escribe qué necesitas (Mayús+clic en un objeto también vale), la profesión y los materiales, o las plazas y la hora si es de grupo, y pulsa «Publicar».\n\nPara publicar, tu rango tiene que poder crear eventos de hermandad. Si no puede, lo verán los que estén conectados y el addon te lo dirá.",
        "Open the board with /kb encargos (or from the mackerel) and press «New request». Pick the type, write what you need (Shift+click an item works too), the profession and materials, or the slots and time for group ones, and press «Publish».\n\nTo publish, your rank must be able to create guild events. If it can't, people online will still see it and the addon will tell you." }, img = "ask" },
    { { "Coger un encargo", "Taking a request" },
      { "Si puedes hacerlo (tienes la profesión, el nivel, o va a tu nombre), te sale una ventana al entrar o cuando se publica. «Coger» te apunta al evento: el primero que se apunta se lo queda y los demás quedan en espera.\n\nNo te quites del evento a mano en el calendario: el juego no deja volver a apuntarse. Si no puedes hacerlo, pulsa «Soltar» en el tablón y pasa al siguiente.",
        "If you can do it (you have the profession, the level, or it's addressed to you), a window pops up when you log in or when it's posted. «Take» signs you up to the event: the first to sign up gets it and the rest wait in line.\n\nDon't remove yourself from the event by hand in the calendar: the game won't let you sign up again. If you can't do it, press «Drop» on the board and it moves to the next person." }, img = "take" },
    { { "Entregar y propina", "Delivering and tipping" },
      { "Cuando lo tengas, dáselo en mano o por correo y pulsa «Hecho»: a quien lo pidió le llega el aviso.\n\nQuien lo pidió pulsa «Recibido» (el addon se lo recuerda si ve el comercio o el correo). Le sale la propina: 1, 5 o 10 de oro u otra cantidad. En el comercio se pone en la ventana, en el buzón se manda con un clic, y si no, se recuerda en el próximo buzón.",
        "When you have it, hand it over (trade) or mail it and press «Done»: whoever asked gets notified.\n\nThey press «Received» (the addon reminds them if it sees the trade or the mail) and get the tip window: 1, 5 or 10 gold or another amount. In a trade it goes into the window, at a mailbox it's sent with one click, and otherwise you're reminded at the next mailbox." }, img = "deliver" },
}

local function PaintTut()
    local pg = PAGES[tut.page]
    tut.title:SetText(ns.Pick(pg[1]))
    tut.body:SetText(ns.Pick(pg[2]))
    tut.count:SetText(("%d / %d"):format(tut.page, #PAGES))
    if pg.img then
        tut.img:SetTexture("Interface\\AddOns\\Kaballaddon_Encargos\\Media\\tut_enc_" .. pg.img .. "_" .. (K.lang == "es" and "es" or "en"))
    end
    tut.img:SetShown(pg.img and true or false)
    tut.title:ClearAllPoints()
    tut.title:SetPoint("TOPLEFT", 16, pg.img and -274 or -48)
    tut.prev:SetEnabled(tut.page > 1)
    tut.next:SetText(tut.page < #PAGES and L("Siguiente") or L("Abrir el tablón"))
end

function ns.ShowTutorial()
    if not tut then
        tut = K.Panel("KbEncargosTutorial", 544, 470)
        tut:SetFrameStrata("HIGH")
        tut:SetPoint("CENTER", 0, 30)
        tut:EnableMouse(true)
        tut:Hide()
        tinsert(UISpecialFrames, "KbEncargosTutorial")
        local head = K.Text(tut, 13, 0.83, 0.63, 0.09)
        head:SetPoint("TOPLEFT", 16, -14)
        head:SetText(L("Plan de Encargos · Tutorial"))
        local close = CreateFrame("Button", nil, tut, "UIPanelCloseButton")
        close:SetPoint("TOPRIGHT", -2, -2)
        tut.img = tut:CreateTexture(nil, "ARTWORK")
        tut.img:SetSize(512, 256)
        tut.img:SetPoint("TOP", 0, -36)
        tut.title = K.Text(tut, 16, 1, 0.82, 0)
        tut.body = K.Text(tut, 12, 0.92, 0.92, 0.92)
        tut.body:SetPoint("TOPLEFT", tut.title, "BOTTOMLEFT", 0, -8)
        tut.body:SetWidth(512)
        tut.body:SetSpacing(2)
        tut.count = K.Text(tut, 11, 0.6, 0.6, 0.6)
        tut.count:SetPoint("BOTTOM", 0, 18)
        tut.prev = K.Button(tut, L("Anterior"), 110, 24)
        tut.prev:SetPoint("BOTTOMLEFT", 14, 12)
        tut.prev:SetScript("OnClick", function() tut.page = math.max(1, tut.page - 1); PaintTut() end)
        tut.next = K.Button(tut, "", 130, 24)
        tut.next:SetPoint("BOTTOMRIGHT", -14, 12)
        tut.next:SetScript("OnClick", function()
            if tut.page < #PAGES then tut.page = tut.page + 1; PaintTut()
            else tut:Hide(); K.After(0.4, function() ns.ShowBoard() end) end
        end)
        K.RegisterWindow(tut)
    end
    tut.page = 1
    PaintTut()
    tut:Show()
    return tut
end
