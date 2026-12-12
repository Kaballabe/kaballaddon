-- Kaballaddon · piezas visuales comunes de los planes (K.Kit)
-- Solo el aspecto: título con icono y línea dorada, pestañas doradas, recuadros con borde dorado,
-- casillas con el mismo texto y selectores de iconos. Es el aspecto de Plan de Oficios, para que todos
-- los planes (Misiones, Mazmorra, Equipo...) parezcan un mismo addon. La funcionalidad es de cada plan.
-- Los planes lo usan si está (K.Kit); sin Kaballaddon se quedan con el aspecto del juego.
local ADDON, K = ...

local Kit = {}
K.Kit = Kit

local GOLD = { 0.83, 0.63, 0.09 }

-- Texto con el tamaño de letra de los planes
function Kit.Text(parent, size, r, g, b)
    return K.Text(parent, size, r, g, b)
end

-- Cambia el tamaño de letra de un texto que ya existe (deja la fuente del juego)
function Kit.Font(fs, size)
    if not (fs and fs.GetFont) then return end
    local font, _, flags = fs:GetFont()
    if font then fs:SetFont(font, size or 12, flags or "") end
end

-- Recuadro oscuro con un borde dorado suave: el fondo de cada zona de contenido.
-- Kit.InsetOn(frame) se lo pone a un marco que ya existe; Kit.Inset(parent) crea uno nuevo.
function Kit.InsetOn(f)
    if not f or f.kbInset then return f end
    f.kbInset = true
    local bg = f:CreateTexture(nil, "BACKGROUND", nil, -7)
    bg:SetAllPoints()
    bg:SetColorTexture(0, 0, 0, 0.28)
    local function Edge(a, b, horizontal)
        local e = f:CreateTexture(nil, "BORDER")
        e:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 0.3)
        e:SetPoint(a, f, a, 0, 0)
        e:SetPoint(b, f, b, 0, 0)
        if horizontal then e:SetHeight(1) else e:SetWidth(1) end
    end
    Edge("TOPLEFT", "TOPRIGHT", true)
    Edge("BOTTOMLEFT", "BOTTOMRIGHT", true)
    Edge("TOPLEFT", "BOTTOMLEFT")
    Edge("TOPRIGHT", "BOTTOMRIGHT")
    return f
end

function Kit.Inset(parent)
    return Kit.InsetOn(CreateFrame("Frame", nil, parent))
end

-- Cabecera de la ventana: icono y título dorado a la izquierda, línea dorada debajo.
-- opts: icon (ruta), atlas, setIcon (función que pinta la textura), size (icono), rule (alto de la línea)
-- Quita el título pequeño y centrado de las plantillas del juego. Devuelve { icon, title, rule }.
function Kit.Header(f, text, opts)
    opts = opts or {}
    local h = {}
    local old = type(f.TitleText) == "table" and f.TitleText
    if old then old:SetText(""); old:Hide() end
    local size = opts.size or 22
    h.icon = f:CreateTexture(nil, "ARTWORK")
    h.icon:SetSize(size, size)
    h.icon:SetPoint("TOPLEFT", 10, opts.iconY or -4)
    if opts.setIcon then
        opts.setIcon(h.icon)
    elseif opts.atlas and h.icon.SetAtlas then
        h.icon:SetAtlas(opts.atlas)
    else
        h.icon:SetTexture(opts.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
        h.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    end
    h.title = K.Text(f, opts.textSize or 15, 1, 0.82, 0)
    h.title:SetPoint("LEFT", h.icon, "RIGHT", 6, 0)
    h.title:SetJustifyV("MIDDLE")
    h.title:SetText(text or "")
    h.rule = f:CreateTexture(nil, "ARTWORK")
    h.rule:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 0.45)
    h.rule:SetHeight(1)
    h.rule:SetPoint("TOPLEFT", 10, opts.rule or -29)
    h.rule:SetPoint("TOPRIGHT", -10, opts.rule or -29)
    f.kbHeader = h
    return h
end

-- Pestaña (o botón con aspecto de pestaña): la elegida, con borde dorado y texto blanco
local TAB_BACKDROP = {
    bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = true, tileSize = 16, edgeSize = 10,
    insets = { left = 2, right = 2, top = 2, bottom = 2 },
}
function Kit.TabButton(parent, h)
    local b = CreateFrame("Button", nil, parent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    b:SetSize(90, h or 22)
    if b.SetBackdrop then b:SetBackdrop(TAB_BACKDROP) end
    b.label = K.Text(b, 12)
    b.label:SetPoint("CENTER", b, "CENTER", 0, 0)
    b.label:SetJustifyH("CENTER")
    b.label:SetJustifyV("MIDDLE")
    local hl = b:CreateTexture(nil, "HIGHLIGHT")
    hl:SetPoint("TOPLEFT", 3, -3)
    hl:SetPoint("BOTTOMRIGHT", -3, 3)
    hl:SetColorTexture(1, 1, 1, 0.08)
    -- con icono (opcional): a la izquierda del texto
    function b:SetIcon(tex, coords)
        if not self.icon then
            self.icon = self:CreateTexture(nil, "ARTWORK")
            self.icon:SetSize(16, 16)
        end
        self.icon:SetTexture(tex)
        if coords ~= false then self.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93) end
        self:Relayout()
    end
    function b:Relayout()
        local tw = self.label:GetStringWidth() or 0
        if self.icon then
            self.icon:ClearAllPoints()
            local total = 16 + (tw > 0 and (4 + tw) or 0)
            self.icon:SetPoint("LEFT", self, "CENTER", -total / 2, 0)
            self.label:ClearAllPoints()
            self.label:SetPoint("LEFT", self.icon, "RIGHT", 4, 0)
        end
    end
    function b:SetLabel(text, fixedWidth)
        self.label:SetText(text)
        local extra = self.icon and 20 or 0
        if not fixedWidth then self:SetWidth(math.max(70, (self.label:GetStringWidth() or 60) + 26 + extra)) end
        self:Relayout()
    end
    function b:SetSelected(on)
        self.selected = on
        if self.SetBackdropColor then
            if on then
                self:SetBackdropColor(0.22, 0.17, 0.05, 0.95)
                self:SetBackdropBorderColor(GOLD[1], GOLD[2], GOLD[3], 1)
            else
                self:SetBackdropColor(0.08, 0.08, 0.1, 0.9)
                self:SetBackdropBorderColor(0.4, 0.35, 0.25, 0.8)
            end
        end
        if on then self.label:SetTextColor(1, 1, 1) else self.label:SetTextColor(0.75, 0.7, 0.55) end
        if self.icon then self.icon:SetDesaturated(not on) end
    end
    b:SetSelected(false)
    return b
end

-- Fila de pestañas arriba a la derecha (de derecha a izquierda, como en Plan de Oficios).
-- specs: { { key, label = función }, ... } en orden de izquierda a derecha; onClick(key).
-- Devuelve { buttons = {key = botón}, Select(key), Relabel() }.
function Kit.Tabs(f, specs, onClick, opts)
    opts = opts or {}
    local t = { buttons = {} }
    local prev
    for i = #specs, 1, -1 do
        local sp = specs[i]
        local b = Kit.TabButton(f, opts.height)
        if prev then b:SetPoint("RIGHT", prev, "LEFT", -4, 0)
        else b:SetPoint("TOPRIGHT", opts.x or -34, opts.y or -4) end
        b:SetScript("OnClick", function() onClick(sp.key) end)
        t.buttons[sp.key] = b
        prev = b
    end
    function t.Relabel()
        for _, sp in ipairs(specs) do t.buttons[sp.key]:SetLabel(sp.label()) end
    end
    function t.Select(key)
        for k, b in pairs(t.buttons) do b:SetSelected(k == key) end
    end
    t.Relabel()
    return t
end

-- Selector con botones de icono, uno al lado de otro, del mismo ancho (p. ej. «Equipo | Reputación | Raras»).
-- opts: { { value, icon, label = función, tip = función }, ... }; get() = valor elegido; set(valor).
function Kit.IconSeg(parent, width, options, get, set, h)
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(width, h or 24)
    f.btns = {}
    local bw = math.floor((width - (#options - 1) * 4) / #options)
    for i, o in ipairs(options) do
        local b = Kit.TabButton(f, h or 24)
        b:SetWidth(bw)
        b:SetPoint("LEFT", (i - 1) * (bw + 4), 0)
        if o.icon then b:SetIcon(o.icon) end
        b:SetScript("OnClick", function() if get() ~= o.value then set(o.value) end; f:Update() end)
        if o.tip then
            b:SetScript("OnEnter", function(self)
                GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
                GameTooltip:AddLine(o.tip(), 1, 1, 1, true)
                GameTooltip:Show()
            end)
            b:SetScript("OnLeave", GameTooltip_Hide)
        end
        b.opt = o
        f.btns[i] = b
    end
    function f:Update()
        local cur = get()
        for _, b in ipairs(self.btns) do
            b:SetLabel(b.opt.label and b.opt.label() or "", true)
            b:SetSelected(b.opt.value == cur)
        end
    end
    f:Update()
    return f
end

-- Botón pequeño de ayuda «(?)» con su texto en la ficha (como el de Oficio en Zona)
function Kit.HelpButton(parent, title, body, onClick)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(20, 16)
    b.text = K.Text(b, 12, 0.5, 0.75, 1)
    b.text:SetPoint("CENTER")
    b.text:SetText("(?)")
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:AddLine(type(title) == "function" and title() or title, 1, 0.82, 0)
        local text = type(body) == "function" and body() or body
        if text and text ~= "" then GameTooltip:AddLine(text, 1, 1, 1, true) end
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", GameTooltip_Hide)
    if onClick then b:SetScript("OnClick", onClick) end
    return b
end
