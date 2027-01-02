-- Kaballaddon · Plan de Oficios (módulo): lo que se ve.
--   * Un recuadro pequeño: una línea por profesión y otra de oro. Todo se hace con el ratón:
--       clic          recolección: flecha al siguiente nodo de la ruta
--                     fabricar: abre la ventana de la profesión con la receta ya elegida
--                     oro: ¿vendo o espero?
--       (las opciones van en la tuerca de la cabecera)
--       ratón encima  el detalle (qué hacer, qué te falta, cuánto cuesta)
--   * Botón de layer en la cabecera del recuadro.
--   * /oficios abre la ventana, siempre en la pestaña Plan (una tarjeta por profesión). Las otras pestañas:
--     Oficio en Zona (Zones.lua) y Opciones (también desde el engranaje del recuadro y el botón del minimapa).
--     Las tres comparten tamaño y aspecto: la ventana se estira por la esquina y lo recuerda.
local ADDON, ns = ...

local BACKDROP = {
    bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = true, tileSize = 16, edgeSize = 12,
    insets = { left = 3, right = 3, top = 3, bottom = 3 },
}

local function Panel(name, w, h, parent)
    local f = CreateFrame("Frame", name, parent or UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    f:SetSize(w, h)
    local big = w >= 300
    if f.SetBackdrop then
        f:SetBackdrop(BACKDROP)
        -- las ventanas grandes, con los mismos colores que las de Kaballaddon (K.Panel); el recuadro, más ligero
        if big then
            f:SetBackdropColor(0.04, 0.04, 0.06, 0.92)
            f:SetBackdropBorderColor(0.83, 0.63, 0.09, 0.95)
        else
            f:SetBackdropColor(0.04, 0.04, 0.06, 0.85)
            f:SetBackdropBorderColor(0.75, 0.6, 0.2, 0.9)
        end
    end
    -- fondo casi opaco en las ventanas grandes, para que se lea bien (el recuadro sigue siendo translúcido)
    if big then
        local K = rawget(_G, "Kaballaddon")
        if K and K.PanelBackground then
            K.PanelBackground(f)
        else
            local bg = f:CreateTexture(nil, "BACKGROUND", nil, -8)
            bg:SetPoint("TOPLEFT", 3, -3)
            bg:SetPoint("BOTTOMRIGHT", -3, 3)
            bg:SetColorTexture(0.03, 0.03, 0.05, 0.95)
        end
    end
    f:SetClampedToScreen(true)
    return f
end

local function Text(parent, size, r, g, b)
    local t = parent:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    local font = t:GetFont()
    t:SetFont(font, size or 12, "")
    t:SetTextColor(r or 1, g or 1, b or 1)
    t:SetJustifyH("LEFT")
    t:SetJustifyV("TOP")
    return t
end

local function Button(parent, label, w, h)
    local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    b:SetSize(w or 110, h or 22)
    b:SetText(label)
    return b
end

local function Movable(f, key)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", function(self) if not InCombatLockdown() then self:StartMoving() end end)
    f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local point, _, rel, x, y = self:GetPoint()
        ns.char.pos[key] = { point, rel, x, y }
    end)
end

local function Restore(f, key, default)
    local p = ns.char.pos[key]
    f:ClearAllPoints()
    if p then f:SetPoint(p[1], UIParent, p[2], p[3], p[4]) else f:SetPoint(unpack(default)) end
end

---------------------------------------------------------------------------
-- Menús (el moderno del juego si existe; si no, el clásico)
---------------------------------------------------------------------------
local classicMenu
function ns.ShowMenu(owner, items)
    if MenuUtil and MenuUtil.CreateContextMenu then
        local function Fill(root, list)
            for _, it in ipairs(list) do
                if it.divider then root:CreateDivider()
                elseif it.title then root:CreateTitle(it.text)
                elseif it.sub then Fill(root:CreateButton(it.text), it.sub)
                elseif it.radio then root:CreateRadio(it.text, it.checked, function() it.func(); return MenuResponse and MenuResponse.Refresh end)
                elseif it.checked then root:CreateCheckbox(it.text, it.checked, it.func)
                else
                    local b = root:CreateButton(it.text, it.func)
                    if it.disabled and b.SetEnabled then b:SetEnabled(false) end
                end
            end
        end
        MenuUtil.CreateContextMenu(owner, function(_, root) Fill(root, items) end)
        return
    end
    if not (UIDropDownMenu_Initialize and ToggleDropDownMenu) then return end
    classicMenu = classicMenu or CreateFrame("Frame", "KbOficiosMenu", UIParent, "UIDropDownMenuTemplate")
    UIDropDownMenu_Initialize(classicMenu, function(_, level)
        for _, it in ipairs(items) do
            local info = UIDropDownMenu_CreateInfo()
            if it.sub then
                info = nil
            elseif it.divider then
                info.text, info.disabled, info.notCheckable = "", true, true
            else
                info.text = it.text
                info.isTitle = it.title
                info.disabled = it.disabled
                info.notCheckable = not it.checked
                info.isNotRadio = not it.radio
                if it.checked then info.checked = it.checked end
                info.func = it.func and function() it.func() end
                info.keepShownOnClick = it.checked and not it.radio
            end
            if info then UIDropDownMenu_AddButton(info, level) end
        end
    end, "MENU")
    ToggleDropDownMenu(1, nil, classicMenu, "cursor", 0, 0)
end

---------------------------------------------------------------------------
-- Objetivo de oro
---------------------------------------------------------------------------
local function SetGoal(text)
    local n = tonumber((tostring(text or ""):gsub("[^%d]", "")))
    if not n or n <= 0 then
        ns.char.goal = nil
        ns.Print(ns.L("sin objetivo de oro."))
    else
        ns.char.goal = n * ns.G
        ns.Print((ns.L("objetivo de oro: %s.")):format(ns.Money(ns.char.goal)))
    end
    ns.RequestRefresh(0)
end
ns.SetGoal = SetGoal

-- Ventanas propias (no se usan las ventanas emergentes del juego: tocarlas "mancha" su código y
-- luego el juego bloquea cosas suyas, como salir del juego, culpando al addon)
local function Dialog(name, h)
    local f = Panel(name, 340, h)
    f:SetFrameStrata("DIALOG")
    f:SetPoint("CENTER", 0, 160)
    f:EnableMouse(true)
    f:Hide()
    tinsert(UISpecialFrames, name)
    f.text = Text(f, 12)
    f.text:SetPoint("TOPLEFT", 14, -14)
    f.text:SetWidth(312)
    f.ok = Button(f, "", 120)
    f.ok:SetPoint("BOTTOMRIGHT", f, "BOTTOM", -4, 12)
    f.cancel = Button(f, "", 120)
    f.cancel:SetPoint("BOTTOMLEFT", f, "BOTTOM", 4, 12)
    f.cancel:SetScript("OnClick", function() f:Hide(); if f.onCancel then f.onCancel() end end)
    return f
end

local goalDialog
function ns.AskGoal()
    if not goalDialog then
        goalDialog = Dialog("KbOficiosGoalDialog", 120)
        local eb = CreateFrame("EditBox", nil, goalDialog, "InputBoxTemplate")
        eb:SetSize(120, 20)
        eb:SetPoint("TOP", 0, -50)
        eb:SetAutoFocus(false)
        eb:SetNumeric(true)
        eb:SetMaxLetters(7)
        goalDialog.edit = eb
        local function Accept()
            SetGoal(eb:GetText())
            eb:ClearFocus()
            goalDialog:Hide()
        end
        eb:SetScript("OnEnterPressed", Accept)
        eb:SetScript("OnEscapePressed", function() eb:ClearFocus(); goalDialog:Hide() end)
        goalDialog.ok:SetScript("OnClick", Accept)
    end
    goalDialog.text:SetText(ns.L("Plan de Oficios: ¿cuánto oro quieres juntar? (0 = sin objetivo)"))
    goalDialog.ok:SetText(ns.L("Aceptar"))
    goalDialog.cancel:SetText(ns.L("Cancelar"))
    goalDialog.edit:SetText(ns.char.goal and tostring(math.floor(ns.char.goal / ns.G)) or "")
    goalDialog:Show()
    goalDialog.edit:SetFocus()
end

-- Aviso de tope de profesión: qué entrenar, el instructor más cercano y un botón para marcarlo
local capDialog
function ns.ShowCapWindow(head, body, pt, wait)
    -- con Kaballaddon: no se pone encima de su tutorial, las novedades o el diario. Espera a que no haya
    -- ninguna ventana suya abierta durante un par de comprobaciones seguidas (entre una bienvenida y la
    -- siguiente hay un momento sin ninguna) y, al entrar, a que pasen unos segundos.
    local K = rawget(_G, "Kaballaddon")
    wait = wait or { quiet = 0, tries = 0 }
    if K and K.AnyWindowShown and wait.tries < 120 then
        local busy = K.AnyWindowShown() or K.introHold or (ns.loginAt and GetTime() - ns.loginAt < 8)
        wait.quiet = busy and 0 or (wait.quiet + 1)
        if wait.quiet < 2 then
            wait.tries = wait.tries + 1
            ns.After(1.5, function() ns.ShowCapWindow(head, body, pt, wait) end)
            return
        end
    end
    if not capDialog then
        capDialog = Dialog("KbOficiosCapDialog", 150)
        capDialog.head = Text(capDialog, 14, 1, 0.3, 0.25)
        capDialog.head:SetPoint("TOPLEFT", 14, -12)
        capDialog.head:SetWidth(312)
        capDialog.text:ClearAllPoints()
        capDialog.text:SetPoint("TOPLEFT", 14, -34)
        capDialog.ok:SetScript("OnClick", function()
            if capDialog.pt then
                ns.SetWaypoint(capDialog.pt)
                if WorldMapFrame and not WorldMapFrame:IsShown() then ns.OpenMap(capDialog.pt.map) end
            end
            capDialog:Hide()
        end)
    end
    capDialog.pt = pt
    capDialog.head:SetText(head)
    capDialog.text:SetText(body)
    capDialog.ok:SetText(ns.L("Marcar en el mapa"))
    capDialog.ok:SetEnabled(pt ~= nil)
    capDialog.cancel:SetText(ns.L("Cerrar"))
    capDialog:SetHeight(34 + capDialog.text:GetStringHeight() + 50)
    capDialog:Show()
end

---------------------------------------------------------------------------
-- El menú del recuadro
---------------------------------------------------------------------------
local function SetMode(m, quiet)
    ns.char.mode = m
    ns.char.alt = {}
    if not quiet then
        ns.Print(m == "oro" and ns.L("objetivo |cffffd100Ganar oro|r: te digo lo que más dinero deja.")
            or ns.L("objetivo |cffffd100Subir la profesión|r: lo más rápido y barato."))
    end
    ns.BuildRoute()
    ns.RequestMapRedraw()
    ns.RequestRefresh(0)
end
ns.SetMode = SetMode

-- Zonas: seguro (tu nivel de personaje) o maximizado (tu nivel de profesión)
local function SetZoneMode(z, quiet)
    ns.char.zoneMode = z == "max" and "max" or "seguro"
    ns.char.alt = {}
    if not quiet then
        ns.Print(z == "max" and ns.L("zonas |cffffd100Maximizado|r: lo mejor para tu nivel de profesión, aunque la zona sea de más nivel que tú.")
            or ns.L("zonas |cffffd100Seguro|r: lo mejor en zonas de tu nivel de personaje."))
    end
    ns.BuildRoute()
    ns.RequestMapRedraw()
    ns.RequestRefresh(0)
end
ns.SetZoneMode = SetZoneMode

-- "Subir · Seguro", con color
function ns.ModeText()
    local g = ns.char.mode == "oro" and ("|cffffd100" .. ns.L("Oro") .. "|r") or ("|cff80ff80" .. ns.L("Subir") .. "|r")
    local z = ns.ZoneMode() == "max" and ("|cffff9040" .. ns.L("Maximizado") .. "|r") or ("|cff80c0ff" .. ns.L("Seguro") .. "|r")
    return g .. " · " .. z
end

-- Con Layer-Swap el cambio lo hace su comando /ls swap, y solo puede lanzarlo el botón (clic seguro)
function ns.LayerFromMenu()
    if ns.Layer.HasLayerSwap() then
        ns.Print(ns.L("con Layer-Swap, pulsa el botón de cambiar de layer del recuadro (el logo de Layer-Swap)."))
    else
        ns.Layer.Request()
    end
end

-- Submenú de nodos: hierbas, menas, solo de mis profesiones y cada tipo uno a uno
local function TypeItems(prof)
    local list = {}
    local all = {}
    for k, info in pairs(ns.NODES) do if info.prof == prof then all[k] = info end end
    for k in pairs(ns.db.nodeSkill) do
        local info = ns.NodeInfo(k)
        if info and info.prof == prof then all[k] = info end
    end
    for k, info in pairs(all) do list[#list + 1] = { k = k, skill = info.skill or 1, name = ns.ItemName(k, ns.Loc(info)) } end
    table.sort(list, function(a, b) if a.skill ~= b.skill then return a.skill < b.skill end return a.name < b.name end)
    local items = {}
    for _, e in ipairs(list) do
        items[#items + 1] = { text = ("%s (%d)"):format(e.name, e.skill),
            checked = function() return not (ns.char.hiddenNodes and ns.char.hiddenNodes[e.k]) end,
            func = function()
                ns.char.hiddenNodes = ns.char.hiddenNodes or {}
                ns.char.hiddenNodes[e.k] = not ns.char.hiddenNodes[e.k] or nil
                ns.RequestMapRedraw()
            end }
    end
    return items
end

function ns.NodeFilterItems()
    return {
        { text = ns.L("Hierbas"), checked = function() return ns.SettingOn("showHerbNodes") end, func = function() ns.ToggleSetting("showHerbNodes") end },
        { text = ns.L("Menas"), checked = function() return ns.SettingOn("showMineNodes") end, func = function() ns.ToggleSetting("showMineNodes") end },
        { text = ns.L("Solo de mis profesiones"), checked = function() return ns.SettingOn("nodesOnlyMine") end, func = function() ns.ToggleSetting("nodesOnlyMine") end },
        { text = ns.L("Puntos posibles (base clásica)"), checked = function() return ns.SettingOn("showClassic") end, func = function() ns.ToggleSetting("showClassic") end },
        { text = ns.L("Zonas de desuello"), checked = function() return ns.SettingOn("showSkin") end, func = function() ns.ToggleSetting("showSkin") end },
        { text = ns.L("Desuello: todos los bichos que puedo despellejar"), checked = function() return ns.SettingOn("skinAll") end, func = function() ns.ToggleSetting("skinAll") end },
        { divider = true },
        { text = ns.L("Hierbas, una a una"), sub = TypeItems(182) },
        { text = ns.L("Menas, una a una"), sub = TypeItems(186) },
    }
end

---------------------------------------------------------------------------
-- Botón del minimapa: clic = abrir el plan, clic derecho = su página en Kaballaddon
---------------------------------------------------------------------------
ns.ICON = "Interface\\Icons\\Trade_BlackSmithing"          -- plan B si el juego no tiene el atlas
ns.ICON_ATLAS = "UI-HUD-MicroMenu-Professions-Up"            -- el del botón de Profesiones del juego

local function IconAtlasInfo()
    if not (C_Texture and C_Texture.GetAtlasInfo) then return nil end
    local ok, info = pcall(C_Texture.GetAtlasInfo, ns.ICON_ATLAS)
    return ok and type(info) == "table" and info or nil
end

-- Pone el icono de Plan de Oficios en una textura. El del juego es más alto que ancho: se recorta a
-- cuadrado (por el centro) para que no se estire. zoom: cuánto margen vacío se quita por cada lado
-- (el dibujo del juego trae mucho aire alrededor y en pequeño casi no se ve).
local ICON_ZOOM = 0.2
function ns.SetPlanIcon(tex, zoom)
    zoom = zoom or ICON_ZOOM
    local info = IconAtlasInfo()
    local file = info and (info.file or info.filename)
    if file and info.leftTexCoord then
        local l, r, t, b = info.leftTexCoord, info.rightTexCoord, info.topTexCoord, info.bottomTexCoord
        local w, h = info.width or 1, info.height or 1
        if h > w then
            local cut = (b - t) * (1 - w / h) / 2
            t, b = t + cut, b - cut
        elseif w > h then
            local cut = (r - l) * (1 - h / w) / 2
            l, r = l + cut, r - cut
        end
        local zx, zy = (r - l) * zoom, (b - t) * zoom
        l, r, t, b = l + zx, r - zx, t + zy, b - zy
        tex:SetTexture(file)
        tex:SetTexCoord(l, r, t, b)
    elseif info and tex.SetAtlas then
        tex:SetAtlas(ns.ICON_ATLAS)
    else
        tex:SetTexture(ns.ICON)
        tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    end
end

-- El mismo icono dentro de un texto (tooltips)
function ns.PlanIconMarkup(size)
    size = size or 14
    if IconAtlasInfo() then return ("|A:%s:%d:%d|a"):format(ns.ICON_ATLAS, size, size) end
    return ("|T%s:%d|t"):format(ns.ICON, size)
end
-- Dos botones: el del plan y, si se enciende en Opciones o en /kb, el de «¿Vendo o espero?»
local miniBtn, sellBtn
local function MiniSettings()
    ns.db.minimap = ns.db.minimap or { angle = 165, hide = false }
    return ns.db.minimap
end

local function SellSettings()
    ns.db.minimapVentas = ns.db.minimapVentas or { angle = 190, hide = true }
    return ns.db.minimapVentas
end

local function PlaceMini(btn)
    local angle = math.rad(btn.settings().angle or 165)
    local r = (Minimap:GetWidth() / 2) + 10
    btn:ClearAllPoints()
    btn:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * r, math.sin(angle) * r)
end

-- ¿Hay otro botón (de otro addon o del juego) en ese ángulo del borde del minimapa?
local function MiniOccupied(btn, angleDeg)
    local r = (Minimap:GetWidth() / 2) + 10
    local x, y = math.cos(math.rad(angleDeg)) * r, math.sin(math.rad(angleDeg)) * r
    local mx, my = Minimap:GetCenter()
    local ms = Minimap:GetEffectiveScale()
    if not (mx and my and ms) then return false end
    local parents = { Minimap }
    if MinimapCluster then parents[#parents + 1] = MinimapCluster end
    for _, parent in ipairs(parents) do
        for _, child in ipairs({ parent:GetChildren() }) do
            if child ~= btn and child ~= Minimap and child.IsShown and child:IsShown() then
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

-- Hasta que lo muevas tú, busca un hueco libre en el borde
local function MiniAvoid(btn)
    local o = btn.settings()
    if o.moved or not btn:IsShown() then return end
    local start = o.angle or 165
    local ok, busy = pcall(MiniOccupied, btn, start)
    if not ok or not busy then return end
    for k = 1, 14 do
        local a2 = (start + math.ceil(k / 2) * 24 * ((k % 2 == 1) and 1 or -1)) % 360
        local ok2, busy2 = pcall(MiniOccupied, btn, a2)
        if ok2 and not busy2 then o.angle = a2; PlaceMini(btn); return end
    end
end

-- settings() = su tabla guardada (ángulo, movido, oculto); setIcon(textura); onClick(botón del ratón); tip(ficha)
local function MakeMiniButton(name, settings, setIcon, onClick, tip)
    local b = CreateFrame("Button", name, Minimap)
    b.settings = settings
    b:SetSize(31, 31)
    b:SetFrameStrata("MEDIUM")
    b:SetFrameLevel(8)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b:RegisterForDrag("LeftButton")
    b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
    local icon = b:CreateTexture(nil, "BACKGROUND")
    icon:SetSize(22, 22)
    icon:SetPoint("TOPLEFT", 6, -4)
    setIcon(icon)
    -- fondo oscuro redondo detrás del icono: sin él se transparenta el mapa y casi no se ve
    local bg = b:CreateTexture(nil, "BACKGROUND", nil, -8)
    bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
    bg:SetVertexColor(0.08, 0.08, 0.1, 1)
    bg:SetSize(25, 25)
    bg:SetPoint("CENTER", icon, "CENTER")
    local border = b:CreateTexture(nil, "OVERLAY")
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    border:SetSize(53, 53)
    border:SetPoint("TOPLEFT")
    PlaceMini(b)
    b:SetScript("OnDragStart", function(self)
        self:SetScript("OnUpdate", function()
            local mx, my = Minimap:GetCenter()
            local scale = Minimap:GetEffectiveScale()
            local cx, cy = GetCursorPosition()
            cx, cy = cx / scale, cy / scale
            local atan2 = math.atan2 or math.atan
            settings().angle = math.deg(atan2(cy - my, cx - mx))
            PlaceMini(b)
        end)
    end)
    b:SetScript("OnDragStop", function(self)
        self:SetScript("OnUpdate", nil)
        settings().moved = true
    end)
    b:SetScript("OnClick", function(_, button) onClick(button) end)
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        tip(GameTooltip)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    b:SetShown(not settings().hide)
    ns.After(5, function() MiniAvoid(b) end)
    ns.After(16, function() MiniAvoid(b) end)
    return b
end

-- Su página en Kaballaddon (/kb), como los demás planes
local function OpenHubPage()
    local K = rawget(_G, "Kaballaddon")
    if K and K.ShowMain then K.ShowMain("oficios") else ns.ShowWindow("opciones") end
end

local function BuildSellButton()
    if sellBtn or not Minimap then return end
    sellBtn = MakeMiniButton("KbOficiosSellMinimapButton", SellSettings, function(icon)
        icon:SetTexture("Interface\\Icons\\INV_Misc_Coin_01")
        icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        -- el icono es cuadrado: más pequeño, para que no asome por fuera del aro
        icon:SetSize(18, 18)
        icon:SetPoint("TOPLEFT", 7, -6)
    end, function(button)
        if button == "RightButton" then OpenHubPage() else ns.ToggleVentas() end
    end, function(tt)
        tt:AddLine("|cffd4a017" .. ns.L("¿Vendo o espero?") .. "|r")
        tt:AddLine(ns.L("|cffffd100Clic|r: abre o cierra la ventana.\n|cffffd100Clic derecho|r: su página en Kaballaddon."), 1, 1, 1)
    end)
end

function ns.BuildMinimapButton()
    if miniBtn or not Minimap then return end
    miniBtn = MakeMiniButton("KbOficiosMinimapButton", MiniSettings, ns.SetPlanIcon, function(button)
        if button == "RightButton" then OpenHubPage() else ns.ToggleJournal() end
    end, function(tt)
        tt:AddLine("|cffd4a017" .. ns.L("Plan de Oficios") .. "|r")
        tt:AddLine(ns.L("|cffffd100Clic|r: abre Plan de Oficios.\n|cffffd100Clic derecho|r: su página en Kaballaddon."), 1, 1, 1)
    end)
    if not SellSettings().hide then BuildSellButton() end
end

-- El botón de «¿Vendo o espero?»: apagado de serie
function ns.ToggleSellButton()
    local o = SellSettings()
    o.hide = not o.hide
    if not o.hide then BuildSellButton() end
    if sellBtn then
        sellBtn:SetShown(not o.hide)
        MiniAvoid(sellBtn)
    end
end

function ns.SellButtonShown()
    return not SellSettings().hide
end

function ns.ToggleMinimapButton()
    local o = MiniSettings()
    o.hide = not o.hide
    if miniBtn then miniBtn:SetShown(not o.hide) end
end

function ns.MinimapButtonShown()
    return not MiniSettings().hide
end

-- La lupa del recuadro: qué profesiones salen en él y qué nodos se ven en el mapa y el minimapa
function ns.FilterQuickMenu(owner)
    local items = { { title = true, text = ns.L("Profesiones en el recuadro") } }
    for _, it in ipairs(ns.ProfListItems()) do items[#items + 1] = it end
    items[#items + 1] = { divider = true }
    items[#items + 1] = { title = true, text = ns.L("Nodos en el mapa y el minimapa") }
    items[#items + 1] = { text = ns.L("Nodos en mapa y minimapa"), checked = function() return ns.char.showNodes end,
        func = function() ns.ToggleSetting("showNodes") end }
    for _, it in ipairs(ns.NodeFilterItems()) do items[#items + 1] = it end
    ns.ShowMenu(owner, items)
end

-- Qué profesiones salen en el recuadro (por personaje; nil = todas)
function ns.ProfHidden(e)
    local key = e.kind == "gold" and "gold" or e.line
    return key ~= nil and ns.char.hiddenProfs ~= nil and ns.char.hiddenProfs[key] and true or false
end

local function ToggleProf(key)
    ns.char.hiddenProfs = ns.char.hiddenProfs or {}
    ns.char.hiddenProfs[key] = not ns.char.hiddenProfs[key] or nil
    ns.RequestRefresh(0.05)
end

function ns.ProfListItems()
    local list = {}
    for line in pairs(ns.profs or {}) do
        if ns.PROFS[line] then list[#list + 1] = { line = line, name = ns.ProfName(line), secondary = ns.PROFS[line].secondary } end
    end
    table.sort(list, function(a, b)
        if (a.secondary or false) ~= (b.secondary or false) then return not a.secondary end
        return a.name < b.name
    end)
    local items = {}
    for _, p in ipairs(list) do
        items[#items + 1] = { text = p.name, keepShown = true,
            checked = function() return not (ns.char.hiddenProfs and ns.char.hiddenProfs[p.line]) end,
            func = function() ToggleProf(p.line) end }
    end
    items[#items + 1] = { text = ns.L("Oro: qué vender"), keepShown = true,
        checked = function() return not (ns.char.hiddenProfs and ns.char.hiddenProfs.gold) end,
        func = function() ToggleProf("gold") end }
    return items
end

function ns.MainMenu(owner)
    local items = {
        { title = true, text = ns.L("Plan de Oficios") },
        { title = true, text = ns.L("Objetivo") },
        { radio = true, text = ns.L("Subir la profesión rápido"), checked = function() return ns.char.mode ~= "oro" end,
            func = function() SetMode("subir") end },
        { radio = true, text = ns.L("Ganar oro rápido"), checked = function() return ns.char.mode == "oro" end,
            func = function() SetMode("oro") end },
        { title = true, text = ns.L("Zonas") },
        { radio = true, text = ns.L("Seguro: zonas de mi nivel de personaje"), checked = function() return ns.ZoneMode() ~= "max" end,
            func = function() SetZoneMode("seguro") end },
        { radio = true, text = ns.L("Maximizado: zonas de mi nivel de profesión"), checked = function() return ns.ZoneMode() == "max" end,
            func = function() SetZoneMode("max") end },
        { divider = true },
        { text = ns.L("Profesiones en el recuadro"), sub = ns.ProfListItems() },
        { text = ns.L("Nodos en mapa y minimapa"), checked = function() return ns.char.showNodes end, func = function() ns.ToggleSetting("showNodes") end },
        { text = ns.L("Qué nodos ver"), sub = ns.NodeFilterItems() },
        { text = ns.L("Filtro de recolección (mapa y minimapa)..."), func = function() ns.FilterMenu(owner) end },
        { text = ns.L("Botones de filtro en el mapa y el minimapa"), checked = function() return ns.SettingOn("filterButtons") end,
            func = function() ns.ToggleSetting("filterButtons"); ns.UpdateFilterButtons() end },
        { text = ns.L("Buscador en el mapa"), checked = function() return ns.SettingOn("mapSearch") end, func = function() ns.ToggleMapSearch() end },
        { text = ns.L("Quitar la búsqueda"), func = function() ns.SetSearch(nil); if ns.searchBox then ns.searchBox:SetText("") end end, disabled = not ns.search },
        { text = ns.L("Ruta en el mapa"), checked = function() return ns.char.routeMap end, func = function() ns.ToggleSetting("routeMap") end },
        { text = ns.L("Ruta en el minimapa"), checked = function() return ns.char.routeMini end, func = function() ns.ToggleSetting("routeMini") end },
        { text = ns.L("Rehacer la ruta desde aquí"), func = function() ns.BuildRoute(); ns.Print(ns.L("ruta rehecha.")) end },
        { divider = true },
        { text = ns.L("Cambiar de layer"), func = function() ns.LayerFromMenu() end },
        { text = ns.L("¿Vendo o espero?"), func = function() ns.ToggleVentas() end },
        { text = ns.L("Escanear la subasta"), func = function() ns.StartScan() end, disabled = not ns.AHOpen() },
        { text = ns.L("Objetivo de oro..."), func = function() ns.AskGoal() end },
        { text = ns.L("Diario completo"), func = function() ns.ToggleJournal() end },
        { text = ns.L("Tutorial"), func = function() ns.ShowTutorial(1) end },
        { divider = true },
        { text = ns.L("Compartir con amigos y hermandad"), checked = function() return ns.db.share end,
            func = function() ns.db.share = not ns.db.share end },
        { text = ns.L("Invitar a los míos a cambiar de layer"), checked = function() return ns.db.layerHost end,
            func = function() ns.db.layerHost = not ns.db.layerHost end },
        { text = ns.L("Botón en el minimapa"), checked = function() return not MiniSettings().hide end,
            func = function() ns.ToggleMinimapButton() end },
        { text = ns.L("Ocultar el recuadro (/oficios seguidor)"), func = function() ns.ToggleTracker() end },
    }
    ns.ShowMenu(owner, items)
end

---------------------------------------------------------------------------
-- El recuadro
---------------------------------------------------------------------------
local tracker
local ROWS, ROW_H, WIDTH = 8, 16, 236
local function SpellToOpen(line)
    local meta = ns.PROFS[line]
    if not meta or meta.kind ~= "craft" and not meta.open then return nil end
    if meta.open then
        local name = C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(meta.open)
            or (GetSpellInfo and GetSpellInfo(meta.open))
        return name
    end
    -- el nombre del hechizo en tu juego (puede no ser el de la hoja de habilidades)
    return (ns.ProfSpellName and ns.ProfSpellName(line)) or ns.ProfName(line)
end

---------------------------------------------------------------------------
-- Fichas con estructura (en vez de un bloque de texto):
--   cabecera  icono + nombre ............ nivel a la derecha
--   avisos    lo que pide atención, arriba y con el icono de aviso
--   datos     «Zona», «Ritmo», «Cebo»...: etiqueta a la izquierda y valor a la derecha si cabe,
--             como las estadísticas de un objeto
--   texto     las explicaciones, en su orden
--   notas     lo secundario (en gris), al final
--   clics     «Clic: ...» con «Clic» en dorado, como los botones del minimapa de los planes
-- Los textos son los mismos de siempre (e.lines): solo cambia cómo se ordenan y se pintan.
---------------------------------------------------------------------------
local TIP_WARN = { ff7040 = true, ffa040 = true, ff4040 = true, ff9040 = true, ff9933 = true, ff6060 = true }
local TIP_NOTE = { ["999999"] = true, aaaaaa = true, ["9d9d9d"] = true, ["808080"] = true, ["888888"] = true, b0b0b0 = true }
local TIP_ALERT = "|TInterface\\DialogFrame\\UI-Dialog-Icon-AlertNew:14:14:0:0|t "
local TIP_MIN_W = 260

local function Plain(s)
    return (s:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "  "):gsub("|H.-|h(.-)|h", "%1"))
end

-- Qué es cada línea: "warn", "note", "text" o "kv" (con etiqueta, valor y color de la etiqueta)
local function TipKind(l)
    local code = l:match("^|cff(%x%x%x%x%x%x)")
    code = code and code:lower()
    local label, value = l:match("^|cff%x%x%x%x%x%x([^|]-):|r%s*(.+)$")
    if code and TIP_WARN[code] then return "warn" end
    if label and #label <= 24 then return "kv", label, value, code end
    if code and TIP_NOTE[code] then return "note" end
    -- "Cebo: Shiny Bauble (+25...)", "Recoge: ...": etiqueta corta sin color
    local pl, pv = l:match("^([^:|%.%(]+):%s+(.+)$")
    if pl and #pl <= 18 and select(2, pl:gsub("%s", "")) <= 2 then return "kv", pl, pv, nil end
    return "text"
end

local function Rgb(code)
    if not code then return 1, 0.82, 0 end
    return tonumber(code:sub(1, 2), 16) / 255, tonumber(code:sub(3, 4), 16) / 255, tonumber(code:sub(5, 6), 16) / 255
end

-- "Clic: flecha · Mayús+clic: rehacer" -> una línea por clic, con el clic en dorado
local function TipClicks(tt, text)
    if not text or text == "" then return end
    for part in (text:gsub(" · ", "\n") .. "\n"):gmatch("(.-)\n") do
        local k, v = part:match("^([^:]+):%s*(.*)$")
        if k then tt:AddLine("|cffffd100" .. k .. "|r: " .. v, 1, 1, 1, true)
        elseif part ~= "" then tt:AddLine(part, 1, 1, 1, true) end
    end
end

-- spec = { icon, title, right (texto a la derecha del título), lines = {...}, clicks = "Clic: ..." }
function ns.RichTooltip(owner, anchor, spec)
    local tt = GameTooltip
    tt:SetOwner(owner, anchor or "ANCHOR_LEFT")
    if tt.SetMinimumWidth then tt:SetMinimumWidth(TIP_MIN_W); tt.kbMinW = true end
    local head = (spec.icon and ("|T" .. spec.icon .. ":16:16:0:0:64:64:5:59:5:59|t ") or "") .. (spec.title or "")
    if spec.right then tt:AddDoubleLine(head, spec.right, 1, 0.82, 0, 1, 1, 1) else tt:AddLine(head, 1, 0.82, 0) end
    local warns, body, notes = {}, {}, {}
    for _, l in ipairs(spec.lines or {}) do
        local kind = TipKind(l)
        if kind == "warn" then warns[#warns + 1] = l
        elseif kind == "note" then notes[#notes + 1] = l
        else body[#body + 1] = l end
    end
    if spec.sub and spec.sub ~= "" then tt:AddLine(spec.sub, 1, 1, 1, true) end
    for _, l in ipairs(warns) do tt:AddLine(TIP_ALERT .. l, 1, 0.55, 0.25, true) end
    if #body > 0 then
        tt:AddLine(" ")
        for _, l in ipairs(body) do
            local kind, label, value, code = TipKind(l)
            if kind == "kv" then
                local lr, lg, lb = Rgb(code)
                -- "Mil Agujas (para Pesca 125-225)": lo principal a la derecha y el paréntesis debajo, en gris
                local main, detail = value:match("^(.-)%s+%((.+)%)%.?$")
                if not (main and main ~= "" and #Plain(main) <= 26) then main, detail = value, nil end
                if #Plain(main) <= 26 and #label <= 14 then
                    tt:AddDoubleLine(label, main, lr, lg, lb, 1, 1, 1)
                    if detail then tt:AddLine("   " .. detail, 0.6, 0.6, 0.6, true) end
                else
                    tt:AddLine(("|cff%s%s:|r %s"):format(code or "ffd100", label, value), 1, 1, 1, true)
                end
            else
                tt:AddLine(l, 0.9, 0.9, 0.9, true)
            end
        end
    end
    if #notes > 0 then
        tt:AddLine(" ")
        for _, l in ipairs(notes) do tt:AddLine(l, 0.6, 0.6, 0.6, true) end
    end
    if spec.clicks then
        tt:AddLine(" ")
        TipClicks(tt, spec.clicks)
    end
    tt:Show()
end

-- la línea agrandada vuelve a su tamaño en cuanto la ficha se cierra o se usa para otra cosa
function ns.TipRestoreFont(tt)
    local b = tt.kbBigLine
    if b then
        tt.kbBigLine = nil
        pcall(b[1].SetFont, b[1], b[2], b[3], b[4])
    end
end
if GameTooltip and GameTooltip.HookScript then
    GameTooltip:HookScript("OnHide", function(tt)
        if tt.kbMinW and tt.SetMinimumWidth then tt:SetMinimumWidth(0); tt.kbMinW = nil end
        ns.TipRestoreFont(tt)
    end)
    pcall(GameTooltip.HookScript, GameTooltip, "OnTooltipCleared", function(tt) ns.TipRestoreFont(tt) end)
end

-- Ficha estructurada de una línea del plan (e.tip, Plan.lua):
--   [icono] Pesca ........................ 162 / 225
--   Pesca en Mil Agujas                      ← qué hacer
--   ⚠ Zona de nivel 30-40 (eres 25)          ← avisos
--
--   Zona ................. Mil Agujas  Pesca 125-225
--   Cebo .................. Shiny Bauble  +25
--
--   Te falta ........................... ~12s
--      [i] 2× Raw Rockscale Cod ............ 6c
--          sale al pescar en ...
--
--   Clic: flecha
local IND, IND2 = "   ", "       "
local function TipCard(owner, anchor, spec, tip)
    local tt = GameTooltip
    tt:SetOwner(owner, anchor or "ANCHOR_LEFT")
    ns.TipRestoreFont(tt)
    if tt.SetMinimumWidth then tt:SetMinimumWidth(TIP_MIN_W); tt.kbMinW = true end
    local head = (spec.icon and ("|T" .. spec.icon .. ":16:16:0:0:64:64:5:59:5:59|t ") or "") .. (spec.title or "")
    if spec.right then tt:AddDoubleLine(head, spec.right, 1, 0.82, 0, 1, 1, 1) else tt:AddLine(head, 1, 0.82, 0) end
    if tip.act and tip.act ~= "" then
        tt:AddLine(tip.act, 1, 1, 1, true)
        -- al fabricar, la orden («Haz ...») en letra más grande
        if tip.big then
            local fs = tt.NumLines and _G["GameTooltipTextLeft" .. tt:NumLines()]
            if fs and fs.GetFont then
                local font, size, flags = fs:GetFont()
                tt.kbBigLine = { fs, font, size, flags }
                fs:SetFont(font, (size or 12) + 3, flags)
            end
        end
    end
    for _, w in ipairs(tip.warn or {}) do tt:AddLine(TIP_ALERT .. w, 1, 0.5, 0.25, true) end
    if #(tip.facts or {}) > 0 then
        tt:AddLine(" ")
        for _, f in ipairs(tip.facts) do
            local label, value, dim = f[1], f[2] or "", f[3]
            local right = value .. (dim and ("  |cff999999" .. dim .. "|r") or "")
            if #Plain(right) + #label <= 40 then
                tt:AddDoubleLine(label, right, 1, 0.82, 0, 1, 1, 1)
            else
                -- no cabe en una línea: la etiqueta y, debajo y metido, el valor
                tt:AddLine(label, 1, 0.82, 0)
                tt:AddLine(IND .. right, 1, 1, 1, true)
            end
        end
    end
    for _, l in ipairs(tip.lists or {}) do
        if #l.items > 0 then
            tt:AddLine(" ")
            local r, g, b = Rgb(l.color)
            if l.right then tt:AddDoubleLine(l.title, l.right, r, g, b, 1, 1, 1) else tt:AddLine(l.title, r, g, b) end
            for _, it in ipairs(l.items) do
                local left = IND .. (it.icon and ("|T" .. it.icon .. ":14:14:0:0:64:64:5:59:5:59|t ") or "") .. it.text
                if it.right then tt:AddDoubleLine(left, it.right, 1, 1, 1, 0.85, 0.85, 0.85) else tt:AddLine(left, 1, 1, 1) end
                if it.sub then tt:AddLine(IND2 .. it.sub, 0.6, 0.6, 0.6, true) end
            end
        end
    end
    if tip.hint then
        tt:AddLine(" ")
        tt:AddLine(tip.hint, 0.6, 0.6, 0.6, true)
    end
    if spec.clicks then
        tt:AddLine(" ")
        TipClicks(tt, spec.clicks)
    end
    tt:Show()
end

local function RowTooltip(row)
    local e = row.entry
    if not e then return end
    local click
    if e.kind == "gold" then click = ns.L("Clic: ¿vendo o espero?")
    elseif e.action == "open" then
        click = ns.L("Clic: abre la profesión con la receta elegida")
        if e.find then click = click .. "\n" .. (ns.L("Mayús+clic: buscar %s en el mapa")):format(e.find.name) end
    elseif e.action == "route" then click = ns.L("Clic: flecha al siguiente nodo · Mayús+clic: rehacer la ruta")
    elseif e.target then click = ns.L("Clic: flecha") end
    if ns.HasAltZones(e) then
        click = (click and (click .. "\n") or "") .. (ns.L("Rueda o Ctrl+clic: otra zona (%d de %d)")):format(e.altIdx or 1, #e.altMaps)
    end
    local spec = { icon = e.icon, lines = e.lines, clicks = click }
    if e.tip then
        spec.title = e.name or e.title or ""
        if e.rank and e.max then
            spec.right = (e.alert and "|cffff9040%d|r" or "|cffffffff%d|r"):format(e.rank) .. ("|cff999999 / %d|r"):format(e.max)
        else
            spec.right = e.tip.right
        end
        TipCard(row, "ANCHOR_LEFT", spec, e.tip)
        return
    end
    if e.rank and e.max and e.name then
        -- «Pesca ........ 151 / 225»: el nivel a la derecha (naranja si toca entrenar)
        spec.title = e.name
        spec.right = (e.alert and "|cffff9040%d|r" or "|cffffffff%d|r"):format(e.rank) .. ("|cff999999 / %d|r"):format(e.max)
    else
        spec.title = e.title or e.name or ""
    end
    ns.RichTooltip(row, "ANCHOR_LEFT", spec)
end

ns.RowTooltip = RowTooltip   -- para el simulador (tools/simulador)

-- ¿Tiene esta línea otras zonas para elegir? (recolección, desuello y pesca; no si toca entrenar)
function ns.HasAltZones(e)
    return e and e.altMaps and #e.altMaps > 1 and (e.action == "route" or e.action == "zone") or false
end

-- Cambiar de zona desde el recuadro (rueda o Ctrl+clic): rehace el plan y la ficha al momento
local function RowCycle(row, step)
    local e = row.entry
    if not ns.HasAltZones(e) then return end
    local line = e.line
    if not ns.CycleZone(e, step) then return end
    ns.Refresh()
    -- la fila puede ser otra tras rehacer el plan: la de la misma profesión
    if row.entry and row.entry.line == line and GameTooltip.IsOwned and GameTooltip:IsOwned(row) then RowTooltip(row) end
    local ne = row.entry
    if ne and ne.line == line and ne.target and ns.PlayerZone() ~= ne.zone then ns.SetWaypoint(ne.target) end
end
ns.RowCycle = RowCycle   -- para el simulador

local function RowClick(row, button)
    local e = row.entry
    if not e then return end
    if button == "RightButton" then return end -- las opciones van en la tuerca de la cabecera
    if IsControlKeyDown() and ns.HasAltZones(e) then RowCycle(row, 1); return end
    if e.kind == "gold" then ns.ToggleVentas(); return end
    if e.action == "open" then
        -- si ya estaba abierta, la receta ya se eligió en PreClick (ns.HookOpenSelect)
        if row.kbKeepType == nil then ns.pendingSelect = e.select end
        if not SpellToOpen(e.line) then ns.Print(ns.L("abre la profesión desde tu libro de hechizos.")) end
        if IsShiftKeyDown() then
            if e.find then
                -- buscar en el mapa lo que te falta y flecha al sitio más cercano
                ns.SetSearch(e.find)
                local pt = ns.SearchNearest()
                if pt then ns.SetWaypoint(pt) end
                ns.Print((ns.L("buscando %s: remarcado en el mapa y el minimapa.")):format(e.find.name))
            elseif e.target and e.lines and #e.lines > 0 then
                ns.SetWaypoint(e.target)
            end
        end
        return
    end
    if e.action == "route" then
        if IsShiftKeyDown() then ns.BuildRoute(); ns.Print(ns.L("ruta rehecha desde aquí.")); end
        if not (ns.char.routeMini or ns.char.routeMap) then ns.char.routeMini = true; ns.RequestMapRedraw() end
        if not ns.route or ns.route.map ~= ns.PlayerZone() then ns.BuildRoute() end
        local nxt = ns.PlayerZone() == e.zone and ns.NextNode()
        ns.SetWaypoint(nxt and ns.NodePoint(nxt) or e.target, nxt ~= nil)
        return
    end
    if e.target then ns.SetWaypoint(e.target) end
end

local function BuildTracker()
    tracker = Panel("KbOficiosTracker", WIDTH, 40)
    tracker:SetFrameStrata("MEDIUM")
    Movable(tracker, "tracker")

    -- cabecera
    tracker.title = Text(tracker, 11, 1, 0.82, 0)
    tracker.title:SetPoint("TOPLEFT", 8, -6)
    local modeBtn = CreateFrame("Button", nil, tracker)
    modeBtn:SetPoint("TOPLEFT", 4, -3)
    modeBtn:SetSize(150, 14)
    modeBtn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    modeBtn:SetScript("OnClick", function(self, b)
        if b == "RightButton" then return end -- las opciones van en la tuerca
        if IsShiftKeyDown() then SetZoneMode(ns.ZoneMode() == "max" and "seguro" or "max")
        else SetMode(ns.char.mode == "oro" and "subir" or "oro") end
    end)
    modeBtn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:AddLine(ns.L("Objetivo y zonas"), 1, 0.82, 0)
        GameTooltip:AddLine(ns.L("Subir: lo más rápido y barato para ganar puntos. Oro: lo que más dinero deja."), 1, 1, 1, true)
        GameTooltip:AddLine(ns.L("Seguro: zonas de tu nivel de personaje. Maximizado: zonas de tu nivel de profesión, aunque sean de más nivel que tú."), 1, 1, 1, true)
        GameTooltip:AddLine(ns.L("Clic: cambiar objetivo · Mayús+clic: cambiar zonas · Arrastra para mover"), 0.6, 0.8, 1, true)
        GameTooltip:Show()
    end)
    modeBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
    modeBtn:RegisterForDrag("LeftButton")
    modeBtn:SetScript("OnDragStart", function() if not InCombatLockdown() then tracker:StartMoving() end end)
    modeBtn:SetScript("OnDragStop", function() tracker:GetScript("OnDragStop")(tracker) end)

    local function HeadButton(icon, tip, onClick, secure)
        local b = CreateFrame("Button", secure, tracker, secure and "SecureActionButtonTemplate" or nil)
        b:SetSize(15, 15)
        b.tex = b:CreateTexture(nil, "ARTWORK")
        b.tex:SetAllPoints()
        b.tex:SetTexture(icon)
        b.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
        if secure then
            b:RegisterForClicks("AnyUp", "AnyDown")
            b:SetAttribute("useOnKeyDown", false)
            b:HookScript("OnClick", function(self, button, down) if not down then ns.Safe("botón", onClick, self, button) end end)
        else
            b:SetScript("OnClick", onClick)
        end
        b:SetScript("OnEnter", function(self) tip(self) end)
        b:SetScript("OnLeave", function() GameTooltip:Hide() end)
        return b
    end

    tracker.menu = HeadButton("Interface\\Icons\\INV_Misc_Gear_01", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT"); GameTooltip:AddLine(ns.L("Opciones"), 1, 0.82, 0); GameTooltip:Show()
    end, function() ns.ToggleOptions() end)
    tracker.menu:SetPoint("TOPRIGHT", -5, -3)

    tracker.filter = HeadButton("Interface\\Common\\UI-Searchbox-Icon", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:AddLine(ns.L("Filtros"), 1, 0.82, 0)
        GameTooltip:AddLine(ns.L("Qué profesiones salen en el recuadro y qué nodos se ven en el mapa y el minimapa."), 1, 1, 1, true)
        GameTooltip:Show()
    end, function(self) ns.FilterQuickMenu(self) end)
    tracker.filter.tex:SetTexCoord(0, 1, 0, 1)
    tracker.filter:SetPoint("RIGHT", tracker.menu, "LEFT", -3, 0)

    tracker.layer = HeadButton("Interface\\Icons\\Spell_Arcane_Blink", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:AddLine(ns.L("Cambiar de layer"), 1, 0.82, 0)
        GameTooltip:AddLine(ns.L("Te mueve a otra copia de la zona, con los nodos sin recoger."), 1, 1, 1, true)
        local ok, why = ns.Layer.Status()
        if not ok then GameTooltip:AddLine(why, 1, 0.4, 0.4, true) end
        if ns.Layer.HasLayerSwap() then
            GameTooltip:AddLine(ns.L("Usa Layer-Swap (lo tienes instalado)."), 0.6, 1, 0.6, true)
        else
            local hosts = ns.Layer.HostsHere()
            GameTooltip:AddLine((ns.L("Compañeros con el addon en tu zona: %d")):format(#hosts), 0.8, 0.8, 0.8, true)
        end
        local zone = ns.PlayerZone()
        if zone then
            GameTooltip:AddLine((ns.L("Cambios esta hora aquí: %d de 10")):format(ns.Layer.SwapsLastHour(zone)), 0.8, 0.8, 0.8)
        end
        GameTooltip:Show()
    end, function()
        -- con Layer-Swap el clic ya ha lanzado "/ls swap" (macro del botón)
        if not ns.Layer.HasLayerSwap() then ns.Layer.Request() end
    end, "KbOficiosLayerButton")
    tracker.layer:SetPoint("RIGHT", tracker.filter, "LEFT", -3, 0)
    ns.UpdateLayerIcon()

    tracker.collapse = HeadButton("Interface\\Buttons\\UI-MinusButton-Up", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT"); GameTooltip:AddLine(ns.L("Plegar o desplegar"), 1, 0.82, 0); GameTooltip:Show()
    end, function()
        if InCombatLockdown() then return end
        ns.char.collapsed = not ns.char.collapsed
        ns.RequestRefresh(0)
    end)
    tracker.collapse:SetPoint("RIGHT", tracker.layer, "LEFT", -3, 0)

    -- filas
    tracker.rows = {}
    for i = 1, ROWS do
        local row = CreateFrame("Button", "KbOficiosRow" .. i, tracker, "SecureActionButtonTemplate")
        row:SetSize(WIDTH - 12, ROW_H)
        row:SetPoint("TOPLEFT", 6, -20 - (i - 1) * (ROW_H + 1))
        row:RegisterForClicks("AnyUp", "AnyDown")
        row:SetAttribute("useOnKeyDown", false) -- la acción, al soltar el botón
        row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
        row.icon = row:CreateTexture(nil, "ARTWORK")
        row.icon:SetSize(14, 14)
        row.icon:SetPoint("LEFT", 0, 0)
        row.text = Text(row, 11)
        row.text:SetPoint("LEFT", 18, 0)
        row.text:SetPoint("RIGHT", -2, 0)
        row.text:SetJustifyV("MIDDLE")
        if row.text.SetWordWrap then row.text:SetWordWrap(false) end
        row:HookScript("OnClick", function(self, button, down)
            if down then return end
            ns.Safe("clic", RowClick, self, button)
        end)
        ns.HookOpenSelect(row)
        row:SetScript("OnEnter", function(self) ns.Safe("detalle", RowTooltip, self) end)
        row:SetScript("OnLeave", function() GameTooltip:Hide() end)
        -- rueda: otra zona (por si en la mejor hay mucha gente). Hacia abajo, la siguiente.
        row:EnableMouseWheel(true)
        row:SetScript("OnMouseWheel", function(self, delta) ns.Safe("otra zona", RowCycle, self, delta > 0 and -1 or 1) end)
        row:Hide()
        tracker.rows[i] = row
    end

    -- aviso (una línea, solo cuando hace falta)
    tracker.alert = CreateFrame("Button", nil, tracker)
    tracker.alert:SetSize(WIDTH - 12, ROW_H)
    tracker.alert.text = Text(tracker.alert, 11, 1, 0.6, 0.2)
    tracker.alert.text:SetAllPoints()
    tracker.alert.text:SetJustifyV("MIDDLE")
    tracker.alert:SetScript("OnClick", function(self) if self.onClick then self.onClick() end end)
    tracker.alert:Hide()

    tracker.invite = CreateFrame("Button", "KbOficiosInvite", tracker, "SecureActionButtonTemplate")
    tracker.invite:SetSize(WIDTH - 12, ROW_H)
    tracker.invite:RegisterForClicks("AnyUp", "AnyDown")
    tracker.invite:SetAttribute("useOnKeyDown", false)
    tracker.invite:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
    tracker.invite.text = Text(tracker.invite, 11, 0.4, 1, 0.4)
    tracker.invite.text:SetAllPoints()
    tracker.invite.text:SetJustifyV("MIDDLE")
    tracker.invite:HookScript("OnClick", function(_, _, down) if not down then ns.Safe("invitar", ns.Layer.InviteClicked) end end)
    tracker.invite:Hide()

    -- se ve más tenue cuando no lo usas
    local acc = 0
    tracker:SetScript("OnUpdate", function(self, dt)
        acc = acc + dt
        if acc < 0.2 then return end
        acc = 0
        local over = MouseIsOver and MouseIsOver(self)
        local target = over and 1 or (InCombatLockdown() and 0.35 or (ns.char.alpha or 0.7))
        local a = self:GetAlpha()
        if math.abs(a - target) > 0.02 then self:SetAlpha(a + (target - a) * 0.5) end
    end)

    Restore(tracker, "tracker", { "TOPRIGHT", UIParent, "TOPRIGHT", -20, -240 })
    tracker:SetShown(ns.char.tracker ~= false)
end

function ns.ToggleTracker()
    if InCombatLockdown() then ns.Print(ns.L("espera a salir de combate.")); return end
    ns.char.tracker = not tracker:IsShown()
    tracker:SetShown(ns.char.tracker)
end

-- El botón de cambiar de layer lleva el logo de Layer-Swap si lo tienes; si no, el de Traslación
local LS_ICON = "Interface\\AddOns\\LayerSwap\\Media\\logo"
local function LayerSwapInstalled()
    if ns.Layer.HasLayerSwap() then return true end
    local get = (C_AddOns and C_AddOns.GetAddOnInfo) or GetAddOnInfo
    if not get then return false end
    local ok, name, _, _, _, reason = pcall(get, "LayerSwap")
    return ok and name ~= nil and reason ~= "MISSING"
end

function ns.UpdateLayerIcon()
    if not (tracker and tracker.layer) then return end
    local ls = LayerSwapInstalled()
    if tracker.layer.ls == ls then return end
    tracker.layer.ls = ls
    tracker.layer.tex:SetTexture(ls and LS_ICON or "Interface\\Icons\\Spell_Arcane_Blink")
    if ls then tracker.layer.tex:SetTexCoord(0, 1, 0, 1) else tracker.layer.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
end

function ns.UpdateLayerButton()
    if not tracker then return end
    ns.UpdateLayerIcon()
    local ok = ns.Layer.Status()
    tracker.layer.tex:SetDesaturated(not ok)
    tracker.layer:SetAlpha(ok and 1 or 0.5)
end

local function PaintTracker()
    if not (tracker and tracker:IsShown()) then return end
    local combat = InCombatLockdown()
    tracker.title:SetText("Plan · " .. ns.ModeText())
    local shown = 0
    local visible = {}
    for _, x in ipairs(ns.plan) do if not ns.ProfHidden(x) then visible[#visible + 1] = x end end
    for i, row in ipairs(tracker.rows) do
        local e = not ns.char.collapsed and visible[i]
        row.entry = e or nil
        if e then
            shown = shown + 1
            row.icon:SetTexture(e.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
            local head = e.kind == "gold" and e.title or ("%s %d"):format(e.name, e.rank or 0)
            local color = e.alert and "|cffff8040" or "|cffffffff"
            -- el oro solo enseña el dinero: lo que vender está en su ficha y en ¿Vendo o espero?
            if e.kind == "gold" then
                row.text:SetText(color .. head .. "|r")
            else
                row.text:SetText(color .. head .. "|r |cffaaaaaa·|r " .. (e.short or ""))
            end
            if not combat then
                local spell = e.action == "open" and SpellToOpen(e.line)
                row:SetAttribute("type1", spell and "spell" or nil)
                row:SetAttribute("spell1", spell or nil)
                row:Show()
            end
        elseif not combat then
            row:SetAttribute("type1", nil)
            row:Hide()
        end
    end
    -- aviso: ruta recogida -> cambia de layer
    local alert, invite
    local la = ns.Layer.Alert()
    if la and la.kind == "invite" then
        invite = la
    elseif la and la.kind == "leave" then
        alert = { la.text, function() ns.Layer.LeaveGroup() end }
    elseif not ns.char.collapsed and ns.RouteEmptyShare() >= 0.6 then
        alert = { ns.L("Casi toda la ruta recogida: clic para cambiar de layer"), function() ns.LayerFromMenu() end }
    end
    if not combat then
        local h = 22 + shown * (ROW_H + 1)
        -- botón del destello: con Layer-Swap escribe /ls swap (como si lo escribieras tú)
        local ls = ns.Layer.HasLayerSwap()
        tracker.layer:SetAttribute("type1", ls and "macro" or nil)
        tracker.layer:SetAttribute("macrotext1", ls and "/ls swap" or nil)
        if invite then
            tracker.invite:SetAttribute("type1", "macro")
            tracker.invite:SetAttribute("macrotext1", ns.Layer.InviteMacro(invite.who))
            tracker.invite.text:SetText(invite.text)
            tracker.invite:ClearAllPoints()
            tracker.invite:SetPoint("TOPLEFT", 6, -20 - shown * (ROW_H + 1))
            tracker.invite:Show()
            h = h + ROW_H + 1
        else
            tracker.invite:SetAttribute("type1", nil)
            tracker.invite:Hide()
        end
        if alert then
            tracker.alert:ClearAllPoints()
            tracker.alert:SetPoint("TOPLEFT", 6, -20 - shown * (ROW_H + 1) - (invite and (ROW_H + 1) or 0))
            tracker.alert.text:SetText(alert[1])
            tracker.alert.onClick = alert[2]
            tracker.alert:Show()
            h = h + ROW_H + 1
        else
            tracker.alert:Hide()
        end
        tracker:SetHeight(math.max(22, h + 2))
    end
    ns.UpdateLayerButton()
end

---------------------------------------------------------------------------
-- La ventana de Plan de Oficios: pestañas Plan, Oficio en Zona y Opciones, con el mismo tamaño y aspecto
---------------------------------------------------------------------------
local journal
local WIN_W, WIN_H = 980, 620                         -- tamaño normal (doble clic en la esquina)
local MIN_W, MIN_H, MAX_W, MAX_H = 760, 460, 1800, 1100
local CONTENT_TOP, CONTENT_BOTTOM = 66, 28            -- todas las pestañas: barra arriba y contenido debajo
local INNER_W = 432                                   -- ancho de una columna de Opciones
local CARD_MIN_W = 380                                -- las tarjetas del Plan van en columnas de al menos esto
local CARD_BACKDROP = {
    bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = true, tileSize = 16, edgeSize = 10,
    insets = { left = 2, right = 2, top = 2, bottom = 2 },
}

local function Cap(s)
    s = tostring(s or "")
    return (s:gsub("^(%l)", string.upper))
end

local function StrH(fs, fallback)
    local h = fs.GetStringHeight and fs:GetStringHeight()
    return (type(h) == "number" and h > 0) and h or (fallback or 12)
end

-- Una fila de opciones: "Objetivo:  [Subir][Oro]", botones dorados unidos. La elegida, con borde dorado
local function Seg(parent, w, options, get, set, label, labelW)
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(w, 20)
    f.btns = {}
    local x = 0
    if label then
        f.label = Text(f, 12, 1, 0.82, 0)
        f.label:SetPoint("LEFT", 0, 0)
        f.label:SetJustifyV("MIDDLE")
        f.labelKey = label
        x = labelW or 60
    end
    -- botones dorados unidos, como las pestañas (K.Kit.TabButton): el elegido, con borde dorado y en blanco
    local K = rawget(_G, "Kaballaddon")
    local Kit = K and K.Kit
    local bw = math.floor((w - x - (#options - 1) * 3) / #options)
    for i, o in ipairs(options) do
        local b
        if Kit then
            b = Kit.TabButton(f, 20)
            b:SetWidth(bw)
        else
            b = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
            b:SetSize(bw, 20)
        end
        b:SetPoint("LEFT", x + (i - 1) * (bw + 3), 0)
        b.opt = o
        b:SetScript("OnClick", function() if get() ~= o.value then set(o.value) end; f:Update() end)
        f.btns[i] = b
    end
    function f:Update()
        local cur = get()
        if self.label then self.label:SetText(ns.L(self.labelKey)) end
        for _, b in ipairs(self.btns) do
            local on = b.opt.value == cur
            if b.SetLabel then
                b:SetLabel(ns.L(b.opt.text), true)
                b:SetSelected(on)
            else
                b:SetText(ns.L(b.opt.text))
                if on then b:LockHighlight() else b:UnlockHighlight() end
            end
        end
    end
    return f
end

-- Casilla con su texto (label: texto o función)
local function Check(parent, label, get, set)
    local cb = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
    cb:SetSize(22, 22)
    cb.label = Text(parent, 12)
    cb.label:SetPoint("LEFT", cb, "RIGHT", 1, 1)
    cb.label:SetJustifyV("MIDDLE")
    cb:SetScript("OnClick", function(self)
        set(self:GetChecked() and true or false)
        ns.RequestRefresh(0.05)
    end)
    function cb:Update()
        self:SetChecked(get() and true or false)
        self.label:SetText(type(label) == "function" and label() or ns.L(label))
    end
    return cb
end

-- Recuadro oscuro con un borde dorado suave: el fondo de cada zona de contenido, igual en todas las pestañas
local function Inset(parent)
    local f = CreateFrame("Frame", nil, parent)
    local bg = f:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(0, 0, 0, 0.28)
    local function Edge(a, b, horizontal)
        local e = f:CreateTexture(nil, "BORDER")
        e:SetColorTexture(0.83, 0.63, 0.09, 0.3)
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

-- Ancho útil dentro del recuadro de contenido (sin la barra de desplazamiento)
local function ContentWidth()
    return math.max(200, (journal and journal:GetWidth() or WIN_W) - 46)
end

local function ScrollArea(parent)
    local inset = Inset(parent)
    inset:SetPoint("TOPLEFT", 12, -CONTENT_TOP)
    inset:SetPoint("BOTTOMRIGHT", -12, CONTENT_BOTTOM)
    local scroll = CreateFrame("ScrollFrame", nil, parent, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 16, -(CONTENT_TOP + 6))
    scroll:SetPoint("BOTTOMRIGHT", -32, CONTENT_BOTTOM + 6)
    local child = CreateFrame("Frame", nil, scroll)
    child:SetSize(INNER_W, 10)
    scroll:SetScrollChild(child)
    scroll.child = child
    scroll.inset = inset
    return scroll
end

-- Pestaña de la ventana: la elegida, con borde dorado y texto blanco
local TAB_BACKDROP = {
    bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = true, tileSize = 16, edgeSize = 10,
    insets = { left = 2, right = 2, top = 2, bottom = 2 },
}
local function TabButton(parent)
    local b = CreateFrame("Button", nil, parent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    b:SetSize(90, 24)
    if b.SetBackdrop then b:SetBackdrop(TAB_BACKDROP) end
    b.label = Text(b, 12)
    b.label:SetPoint("CENTER", b, "CENTER", 0, 0)
    b.label:SetJustifyH("CENTER")
    b.label:SetJustifyV("MIDDLE")
    local hl = b:CreateTexture(nil, "HIGHLIGHT")
    hl:SetPoint("TOPLEFT", 3, -3)
    hl:SetPoint("BOTTOMRIGHT", -3, 3)
    hl:SetColorTexture(1, 1, 1, 0.08)
    function b:SetLabel(text)
        self.label:SetText(text)
        self:SetWidth(math.max(70, (self.label:GetStringWidth() or 60) + 26))
    end
    function b:SetSelected(on)
        self.selected = on
        if self.SetBackdropColor then
            if on then
                self:SetBackdropColor(0.22, 0.17, 0.05, 0.95)
                self:SetBackdropBorderColor(0.83, 0.63, 0.09, 1)
            else
                self:SetBackdropColor(0.08, 0.08, 0.1, 0.9)
                self:SetBackdropBorderColor(0.4, 0.35, 0.25, 0.8)
            end
        end
        if on then self.label:SetTextColor(1, 1, 1) else self.label:SetTextColor(0.75, 0.7, 0.55) end
    end
    b:SetSelected(false)
    return b
end

-- Piezas para otras pestañas en su propio archivo (Zones.lua: «Oficio en Zona»)
ns.Kit = { Panel = Panel, Text = Text, Button = Button, Check = Check, Seg = Seg, Inset = Inset,
    CONTENT_TOP = CONTENT_TOP, CONTENT_BOTTOM = CONTENT_BOTTOM }

---------------------------------------------------------------- Plan: tarjetas
local function CardButton(card)
    local b = CreateFrame("Button", nil, card, "UIPanelButtonTemplate")
    b:SetHeight(20)
    return b
end

-- Clic en el icono de la tarjeta = abrir la profesión, que necesita un clic seguro. Para que la ventana no
-- quede protegida (y el juego no bloquee nada al cerrarla, moverla o desplazarla), el botón seguro no es hijo
-- de la ventana: cuelga de UIParent y se coloca encima del icono. En combate se esconde y queda el icono.
local openPool = {}
local function OpenButton(i)
    local b = openPool[i]
    if b then return b end
    b = CreateFrame("Button", "KbOficiosOpen" .. i, UIParent, "SecureActionButtonTemplate")
    b:SetFrameStrata("DIALOG")
    b:RegisterForClicks("AnyUp", "AnyDown")
    b:SetAttribute("useOnKeyDown", false)
    b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    ns.HookOpenSelect(b)
    b:HookScript("OnClick", function(self, _, down)
        if down or self.kbKeepType ~= nil then return end
        local e = self.entry
        if e then ns.pendingSelect = e.select end
    end)
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine(self.entry and self.entry.name or "", 1, 0.82, 0)
        GameTooltip:AddLine(ns.L("Clic: abre la profesión con la receta elegida"), 0.6, 0.8, 1)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    b:Hide()
    openPool[i] = b
    return b
end

local function HideOpenButtons()
    if InCombatLockdown() then return end
    for _, b in ipairs(openPool) do
        b:Hide()
        b:SetAttribute("type1", nil)
    end
end
ns.On("PLAYER_REGEN_DISABLED", HideOpenButtons)

---------------------------------------------------------------------------
-- Enlaces en el texto de las tarjetas: objetos (ficha al pasar el ratón) y sitios (botón del mapa)
---------------------------------------------------------------------------
-- Icono de los enlaces de sitio: la chincheta del mapa del juego (la del chat); si este cliente no la
-- tiene, el mapa enrollado
local PIN_ATLAS = "Waypoint-MapPin-ChatIcon"
local MAP_ICON = "|TInterface\\Icons\\INV_Misc_Map_01:14:14:0:0:64:64:5:59:5:59|t"
do
    local ok, info = pcall(function() return C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(PIN_ATLAS) end)
    if ok and info then MAP_ICON = "|A:" .. PIN_ATLAS .. ":14:14|a" end
end
local pinList, pinIndex = {}, {}
local sortedItems, sortedPlaces, sortedZones = {}, {}, {}

local function Escape(text) return (text:gsub("[%^%$%(%)%%%.%[%]%*%+%-%?]", "%%%0")) end

-- Los nombres, de más largo a más corto (así "Barra de hierro verde" gana a "Barra de hierro")
local function Rebuild()
    ns.linkDirty = false
    wipe(sortedItems); wipe(sortedPlaces); wipe(sortedZones)
    for name in pairs(ns.itemByName or {}) do sortedItems[#sortedItems + 1] = name end
    for name in pairs(ns.zoneByName or {}) do sortedZones[#sortedZones + 1] = name end
    for text in pairs(ns.placeByText or {}) do sortedPlaces[#sortedPlaces + 1] = text end
    local function Longer(a, b) return #a > #b end
    table.sort(sortedItems, Longer)
    table.sort(sortedPlaces, Longer)
    table.sort(sortedZones, Longer)
end

local function PinLink(text)
    local id = pinIndex[text]
    if not id then
        id = #pinList + 1
        pinList[id], pinIndex[text] = text, id
    end
    return "|Hkbpin:" .. id .. "|h" .. MAP_ICON .. "|h"
end

-- Cambia en el texto los sitios y objetos conocidos por enlaces. Lo ya cambiado se aparta con una
-- marca para que un nombre corto no se busque dentro de uno largo.
local function Linkify(text)
    if not text or text == "" then return text end
    if ns.linkDirty then Rebuild() end
    local parts = {}
    local function Keep(s) parts[#parts + 1] = s; return "\001" .. #parts .. "\002" end
    -- «Zona: Montañas de Alterac»: el iconito del mapa va delante del nombre (solo en esa línea)
    local label = ns.L("|cffffd100Zona:|r %s%s"):match("^(.-)%%s")
    if label and label ~= "" and text:find(label, 1, true) then
        -- todo el trozo «icono nombre (nivel 30-40)» es un solo enlace: se pulsa en cualquier parte
        for _, zone in ipairs(sortedZones) do
            local find = label .. zone
            local a, b = text:find(find, 1, true)
            while a do
                local tail = text:match("^ %b()", b + 1) or ""
                local link = "|Hkbmap:" .. ns.zoneByName[zone] .. "|h" .. MAP_ICON .. " " .. zone .. tail .. "|h"
                local mark = Keep(label .. link)
                text = text:sub(1, a - 1) .. mark .. text:sub(b + #tail + 1)
                a, b = text:find(find, a + #mark, true)
            end
        end
    end
    for _, place in ipairs(sortedPlaces) do
        if text:find(place, 1, true) then
            text = text:gsub(Escape(place), function() return Keep(place .. " " .. PinLink(place)) end)
        end
    end
    for _, name in ipairs(sortedItems) do
        if text:find(name, 1, true) then
            local id = ns.itemByName[name]
            text = text:gsub(Escape(name), function() return Keep("|Hitem:" .. id .. "|h" .. name .. "|h") end)
        end
    end
    return (text:gsub("\001(%d+)\002", function(n) return parts[tonumber(n)] end))
end

local function LinkEnter(self, link)
    local kind, id = link:match("^(%a+):(%d+)")
    if kind == "item" then
        GameTooltip:SetOwner(self, "ANCHOR_CURSOR")
        pcall(GameTooltip.SetHyperlink, GameTooltip, "item:" .. id)
        GameTooltip:Show()
    elseif kind == "kbmap" then
        GameTooltip:SetOwner(self, "ANCHOR_CURSOR")
        GameTooltip:AddLine(ns.MapName(tonumber(id)) or "", 1, 0.82, 0)
        GameTooltip:AddLine(ns.L("Clic: ver la zona en el mapa"), 0.6, 0.8, 1)
        GameTooltip:Show()
    elseif kind == "kbpin" then
        local text = pinList[tonumber(id)]
        GameTooltip:SetOwner(self, "ANCHOR_CURSOR")
        GameTooltip:AddLine(text or "", 1, 0.82, 0)
        GameTooltip:AddLine(rawget(_G, "TomTom") and ns.L("Clic: flecha de TomTom y mapa") or ns.L("Clic: chincheta y mapa"), 0.6, 0.8, 1)
        GameTooltip:Show()
    end
end

local function LinkClick(self, link)
    local kind, id = link:match("^(%a+):(%d+)")
    if kind == "item" then
        -- Mayús+clic: al chat, como cualquier objeto
        if IsModifiedClick and IsModifiedClick("CHATLINK") and ChatEdit_InsertLink and GetItemInfo then
            local _, full = GetItemInfo(tonumber(id))
            if full then ChatEdit_InsertLink(full) end
        end
    elseif kind == "kbmap" then
        -- solo abre el mapa del juego en esa zona (sin flecha)
        ns.OpenMap(tonumber(id))
    elseif kind == "kbpin" then
        local pt = ns.placeByText[pinList[tonumber(id)] or ""]
        if pt then ns.ShowOnMap(pt) end
    end
end

local function NewCard(parent)
    local c = CreateFrame("Frame", nil, parent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    c:SetWidth(INNER_W)
    if c.SetBackdrop then
        c:SetBackdrop(CARD_BACKDROP)
        c:SetBackdropColor(0.09, 0.09, 0.11, 0.9)
    end
    c.icon = c:CreateTexture(nil, "ARTWORK")
    c.icon:SetSize(24, 24)
    c.icon:SetPoint("TOPLEFT", 8, -8)
    c.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    c.name = Text(c, 13, 1, 0.82, 0)
    c.name:SetPoint("TOPLEFT", 40, -8)
    c.rank = Text(c, 11, 0.7, 0.7, 0.7)
    -- (se coloca más abajo, encima del final de la barra)
    c.rank:SetJustifyH("RIGHT")
    c.bar = CreateFrame("StatusBar", nil, c)
    c.bar:SetPoint("TOPLEFT", 40, -25)
    c.bar:SetPoint("TOPRIGHT", -40, -25)
    c.bar:SetHeight(5)
    c.bar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
    c.bar:SetMinMaxValues(0, 1)
    c.bar.bg = c.bar:CreateTexture(nil, "BACKGROUND")
    c.bar.bg:SetAllPoints()
    c.bar.bg:SetColorTexture(0.2, 0.2, 0.22, 0.9)
    -- los números (176 / 225) encima del final de la barra, para no chocar con el libro
    c.rank:SetPoint("BOTTOMRIGHT", c.bar, "TOPRIGHT", 0, 3)
    -- libro de instructor a la derecha de la barra: siguiente instructor, coste y requisitos
    c.find = CreateFrame("Button", nil, c)
    c.find:SetSize(26, 26)
    c.find:SetPoint("TOPRIGHT", -8, -6)
    c.find.icon = c.find:CreateTexture(nil, "ARTWORK")
    c.find.icon:SetAllPoints()
    c.find.icon:SetTexture("Interface\\Icons\\INV_Misc_Book_09")
    c.find.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    c.find:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    c.find:SetPushedTexture("Interface\\Buttons\\UI-Quickslot-Depress")
    -- flecha verde hacia arriba: ya puedes entrenar el siguiente rango
    c.find.up = c.find:CreateTexture(nil, "OVERLAY")
    c.find.up:SetSize(14, 14)
    c.find.up:SetPoint("BOTTOMRIGHT", 4, -3)
    c.find.up:SetTexture("Interface\\Buttons\\UI-MicroStream-Green")
    c.find.up:SetTexCoord(0, 1, 1, 0) -- la de la textura apunta hacia abajo: se le da la vuelta
    c.find.up:Hide()
    c.find:SetScript("OnClick", function()
        if c.entry and c.entry.line then ns.Safe("lupa del siguiente rango", ns.LocateNextRank, c.entry.line) end
    end)
    c.find:SetScript("OnEnter", function(self)
        local info = c.entry and c.entry.line and ns.NextRankInfo(c.entry.line)
        if not info then return end
        ns.RichTooltip(self, "ANCHOR_RIGHT", { title = info.head, lines = info.lines,
            clicks = info.pt and ns.L("Clic: flecha y mapa") or nil })
    end)
    c.find:SetScript("OnLeave", function() GameTooltip:Hide() end)
    c.now = Text(c, 12)
    c.now:SetPoint("TOPLEFT", 40, -36)
    c.detail = Text(c, 11, 0.72, 0.72, 0.72)
    if c.detail.SetSpacing then c.detail:SetSpacing(2) end
    if c.SetHyperlinksEnabled then
        c:EnableMouse(true)
        c:SetHyperlinksEnabled(true)
        c:SetScript("OnHyperlinkEnter", LinkEnter)
        c:SetScript("OnHyperlinkLeave", function() GameTooltip:Hide() end)
        c:SetScript("OnHyperlinkClick", LinkClick)
    end
    c.btns = {}
    for i = 1, 3 do c.btns[i] = CardButton(c) end
    -- el icono se pulsa para abrir la profesión; fuera de combate lo tapa el botón seguro (y si no
    -- encuentro el hechizo, o en combate, queda este, que solo avisa)
    c.open = CreateFrame("Button", nil, c)
    c.open:SetAllPoints(c.icon)
    c.open:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    c.open:SetScript("OnClick", function()
        if InCombatLockdown() then ns.Print(ns.L("espera a salir de combate."))
        else ns.Print(ns.L("abre la profesión desde tu libro de hechizos.")) end
    end)
    c.open:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine(c.entry and c.entry.name or "", 1, 0.82, 0)
        GameTooltip:AddLine(InCombatLockdown() and ns.L("espera a salir de combate.") or ns.L("Clic: abre la profesión con la receta elegida"), 0.6, 0.8, 1)
        GameTooltip:Show()
    end)
    c.open:SetScript("OnLeave", function() GameTooltip:Hide() end)
    c.open:Hide()
    return c
end

-- Los botones de cada tarjeta: { texto, función } (abrir la profesión va en el icono: es un clic seguro)
local function CardActions(e)
    local list = {}
    if e.kind == "gold" then
        list[#list + 1] = { ns.L("¿Vendo o espero?"), function() ns.ToggleVentas() end }
        list[#list + 1] = { ns.L("Objetivo de oro"), function() ns.AskGoal() end }
        if e.target then list[#list + 1] = { ns.L("Flecha a la subasta"), function() ns.SetWaypoint(e.target) end } end
        return list
    end
    if e.action == "route" then
        list[#list + 1] = { ns.L("Flecha"), function() RowClick({ entry = e }, "LeftButton") end }
        list[#list + 1] = { ns.L("Rehacer la ruta"), function() ns.BuildRoute(); ns.Print(ns.L("ruta rehecha desde aquí.")) end }
    elseif e.action == "trainer" and e.target then
        list[#list + 1] = { ns.L("Flecha al instructor"), function() ns.SetWaypoint(e.target) end }
    elseif e.action == "open" then
        if e.find then
            list[#list + 1] = { ns.L("Buscar en el mapa"), function()
                ns.SetSearch(e.find)
                local pt = ns.SearchNearest()
                if pt then ns.SetWaypoint(pt) end
                ns.Print((ns.L("buscando %s: remarcado en el mapa y el minimapa.")):format(e.find.name))
            end }
        end
    elseif e.target then
        list[#list + 1] = { ns.L("Flecha"), function() ns.SetWaypoint(e.target) end }
    end
    if ns.HasAltZones(e) then
        list[#list + 1] = { (ns.L("Otra zona (%d/%d)")):format(e.altIdx or 1, #e.altMaps), function()
            if ns.CycleZone(e, 1) then ns.Refresh() end
        end }
    end
    return list
end

local function PaintCard(c, e, x, y, w)
    c.entry = e
    c:ClearAllPoints()
    c:SetPoint("TOPLEFT", x, -y)
    c:SetWidth(w)
    c.now:SetWidth(w - 50)
    c.detail:SetWidth(w - 50)
    c.icon:SetTexture(e.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
    if e.kind == "gold" then
        c.name:SetText(ns.L("Oro"))
        local money = GetMoney() or 0
        c.rank:SetText(ns.char.goal and (ns.Money(money, true) .. " / " .. ns.Money(ns.char.goal, true)) or ns.Money(money, true))
        c.bar:SetValue(ns.char.goal and math.min(1, money / ns.char.goal) or 0)
        c.bar:SetStatusBarColor(0.95, 0.75, 0.2)
        c.bar:SetShown(ns.char.goal ~= nil)
        c.find:Hide()
    else
        c.find:SetShown(e.line ~= nil and ns.profs[e.line] ~= nil)
        c.find.up:SetShown(e.line ~= nil and ns.TrainReady(e.line))
        c.name:SetText(e.name or "")
        c.rank:SetText(("%d / %d"):format(e.rank or 0, e.max or 0))
        c.bar:SetValue((e.max and e.max > 0) and math.min(1, (e.rank or 0) / e.max) or 0)
        if e.alert then c.bar:SetStatusBarColor(1, 0.55, 0.15) else c.bar:SetStatusBarColor(0.3, 0.8, 0.3) end
        c.bar:Show()
    end
    if c.SetBackdropBorderColor then
        if e.alert then c:SetBackdropBorderColor(1, 0.5, 0.15, 0.95) else c:SetBackdropBorderColor(0.45, 0.4, 0.3, 0.8) end
    end
    local now = Cap(e.short ~= "" and e.short or ns.L("nada que hacer ahora"))
    now = Linkify(now)
    c.now:SetText(e.alert and ("|cffff9040" .. now .. "|r") or now)
    local nowH = StrH(c.now)
    c.detail:ClearAllPoints()
    c.detail:SetPoint("TOPLEFT", 40, -(38 + nowH))
    c.detail:SetText(Linkify(table.concat(e.lines or {}, "\n")))
    local detH = (e.lines and #e.lines > 0) and (StrH(c.detail) + 4) or 0
    local by = 40 + nowH + detH + 4
    -- botones
    local x = 40
    local acts = CardActions(e)
    c.open:SetShown(e.action == "open")
    for i, b in ipairs(c.btns) do
        local a = acts[i]
        if a then
            b:SetText(a[1])
            b:SetWidth(math.max(70, (b:GetFontString() and b:GetFontString():GetStringWidth() or 80) + 20))
            b:ClearAllPoints()
            b:SetPoint("TOPLEFT", x, -by)
            b:SetScript("OnClick", function() a[2](); ns.RequestRefresh(0.05) end)
            b:Show()
            x = x + b:GetWidth() + 4
        else
            b:Hide()
        end
    end
    local anyBtn = #acts > 0
    local h = by + (anyBtn and 26 or 2)
    c:SetHeight(math.max(48, h))
    c:Show()
    return h
end

local function StatusLine()
    local peers = 0
    for _ in pairs(ns.Net.Peers()) do peers = peers + 1 end
    local last, who = ns.LastScan()
    local share = ns.db.share and (ns.L("Compartiendo") .. " · " .. (ns.L("%d compañeros")):format(peers)) or ns.L("Sin compartir")
    return ("%s · %s %s%s"):format(share, ns.L("escaneo"), ns.Ago(last),
        who and (" (" .. (who == "yo" and ns.L("tuyo") or who) .. ")") or "")
end

-- Pone cada botón seguro encima del icono de su tarjeta (solo si se ve dentro del desplazamiento)
local function PlaceOpenButtons()
    if InCombatLockdown() then return end
    local n = 0
    local t = journal and journal.plan
    if t and journal:IsShown() and journal.tab == "plan" then
        local top, bottom = t.scroll:GetTop(), t.scroll:GetBottom()
        for _, c in ipairs(t.cards) do
            local e = c:IsShown() and c.entry
            local slot = c.open
            if top and bottom and e and e.action == "open" and slot:IsShown() then
                local l, st, sb = slot:GetLeft(), slot:GetTop(), slot:GetBottom()
                local spell = SpellToOpen(e.line)
                if spell and l and st and sb and st <= top + 1 and sb >= bottom - 1 then
                    local ratio = slot:GetEffectiveScale() / UIParent:GetEffectiveScale()
                    n = n + 1
                    local b = OpenButton(n)
                    b.entry = e
                    b:SetAttribute("type1", "spell")
                    b:SetAttribute("spell1", spell)
                    b:SetSize(slot:GetWidth() * ratio, slot:GetHeight() * ratio)
                    b:ClearAllPoints()
                    b:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", l * ratio, st * ratio)
                    b:Show()
                end
            end
        end
    end
    for i = n + 1, #openPool do
        openPool[i]:Hide()
        openPool[i]:SetAttribute("type1", nil)
    end
end

local function PaintPlanTab()
    local t = journal.plan
    t.goalSeg:Update()
    t.zoneSeg:Update()
    journal.status:SetText(StatusLine())
    -- en combate no se tocan las tarjetas (llevan un botón seguro): se repintan al salir
    local combat = InCombatLockdown()
    if combat then
        -- sin tarjetas todavía: que no diga que no ve tus profesiones, sino que espera a salir de combate
        if not (t.cards[1] and t.cards[1]:IsShown()) then
            t.empty:SetText(ns.L("En combate: el plan sale en cuanto termine."))
            t.empty:Show()
        end
        return
    end
    t.empty:SetText(ns.L("Aún no veo tus profesiones: abre la ventana de cada una una vez."))
    -- las tarjetas, en tantas columnas como quepan; cada una va a la columna más corta
    local W = ContentWidth()
    local GAP = 8
    local cols = math.max(1, math.floor((W + GAP) / (CARD_MIN_W + GAP)))
    local cw = math.floor((W - GAP * (cols - 1)) / cols)
    local colY = {}
    for i = 1, cols do colY[i] = 0 end
    local n = 0
    for _, e in ipairs(ns.plan) do
        n = n + 1
        local c = t.cards[n]
        if not c then
            c = NewCard(t.scroll.child)
            t.cards[n] = c
        end
        local k = 1
        for i = 2, cols do if colY[i] < colY[k] then k = i end end
        c.col = k
        colY[k] = colY[k] + PaintCard(c, e, (k - 1) * (cw + GAP), colY[k], cw) + GAP
    end
    for i = n + 1, #t.cards do t.cards[i]:Hide() end
    local y = 0
    for i = 1, cols do y = math.max(y, colY[i]) end
    t.scroll.child:SetWidth(W)
    t.scroll.child:SetHeight(math.max(10, y))
    t.empty:SetWidth(W - 8)
    t.empty:SetShown(n == 0)
    journal.status:SetText(StatusLine())
    PlaceOpenButtons()
end

---------------------------------------------------------------- Opciones
local function BuildOptionsTab(t)
    local child = t.scroll.child
    t.widgets = {}
    local y = 0
    local function Head(text)
        local h = Text(child, 13, 1, 0.82, 0)
        h:SetPoint("TOPLEFT", 2, -y)
        h.key = text
        t.widgets[#t.widgets + 1] = { Update = function() h:SetText(ns.L(h.key)) end }
        y = y + 20
    end
    local col = 0
    local function Box(label, get, set)
        local cb = Check(child, label, get, set)
        cb:SetPoint("TOPLEFT", col == 0 and 0 or INNER_W / 2, -y)
        t.widgets[#t.widgets + 1] = cb
        if col == 1 then y = y + 24 end
        col = 1 - col
        return cb
    end
    local function EndRow() if col == 1 then y = y + 24; col = 0 end end
    local function Buttons(list)
        EndRow()
        local x = 2
        for _, it in ipairs(list) do
            local b = Button(child, "", 130, 22)
            b:SetPoint("TOPLEFT", x, -y)
            b.key = it[1]
            b:SetScript("OnClick", function(self) it[2](self); ns.RequestRefresh(0.05) end)
            t.widgets[#t.widgets + 1] = { Update = function()
                b:SetText(ns.L(b.key))
                b:SetWidth(math.max(110, (b:GetFontString() and b:GetFontString():GetStringWidth() or 100) + 24))
            end }
            t.widgets[#t.widgets].Update()
            x = x + b:GetWidth() + 6
        end
        y = y + 28
    end
    local function Gap() EndRow(); y = y + 8 end

    -- El plan
    Head("Plan")
    local goal = Seg(child, INNER_W - 4, { { value = "subir", text = "Subir la profesión" }, { value = "oro", text = "Ganar oro" } },
        function() return ns.char.mode == "oro" and "oro" or "subir" end, function(v) SetMode(v) end, "Objetivo:", 76)
    goal:SetPoint("TOPLEFT", 2, -y)
    t.widgets[#t.widgets + 1] = goal
    y = y + 24
    local zone = Seg(child, INNER_W - 4, { { value = "seguro", text = "Seguras (de tu nivel)" }, { value = "max", text = "Maximizado (de tu profesión)" } },
        function() return ns.ZoneMode() == "max" and "max" or "seguro" end, function(v) SetZoneMode(v) end, "Zonas:", 76)
    zone:SetPoint("TOPLEFT", 2, -y)
    t.widgets[#t.widgets + 1] = zone
    y = y + 26
    local goalText = Text(child, 12, 0.85, 0.85, 0.85)
    goalText:SetPoint("TOPLEFT", 4, -(y + 4))
    t.widgets[#t.widgets + 1] = { Update = function()
        goalText:SetText((ns.L("Objetivo de oro: %s")):format(ns.char.goal and ns.Money(ns.char.goal) or ns.L("ninguno")))
    end }
    local goalBtn = Button(child, "", 90, 20)
    goalBtn:SetPoint("TOPLEFT", 260, -y)
    goalBtn:SetScript("OnClick", function() ns.AskGoal() end)
    t.widgets[#t.widgets + 1] = { Update = function() goalBtn:SetText(ns.L("Cambiar")) end }
    y = y + 26
    Box("% de subir en la ventana de profesiones", function() return ns.SettingOn("skillChance") end,
        function() ns.ToggleSetting("skillChance"); if ns.RefreshSkillChance then ns.RefreshSkillChance() end end)
    Gap()

    -- El recuadro (las profesiones se pintan cada vez: cambian según el personaje)
    Head("Recuadro")
    t.profTop = y
    t.profBoxes = {}
    t.afterProf = CreateFrame("Frame", nil, child)
    t.afterProf:SetSize(INNER_W, 10)
    local saveY = y
    y = 0
    local inner = t.afterProf
    local function InnerBox(label, get, set)
        local cb = Check(inner, label, get, set)
        cb:SetPoint("TOPLEFT", col == 0 and 0 or INNER_W / 2, -y)
        t.widgets[#t.widgets + 1] = cb
        if col == 1 then y = y + 24 end
        col = 1 - col
    end
    InnerBox("Mostrar el recuadro", function() return ns.char.tracker ~= false end, function() ns.ToggleTracker() end)
    InnerBox("Botón en el minimapa", function() return not MiniSettings().hide end, function() ns.ToggleMinimapButton() end)
    InnerBox("¿Vendo o espero?: en el minimapa", ns.SellButtonShown, function() ns.ToggleSellButton() end)
    if col == 1 then y = y + 24; col = 0 end
    t.afterH = y + 8
    y = saveY
    t.rest = CreateFrame("Frame", nil, child)
    t.rest:SetSize(INNER_W, 10)
    -- lo que va debajo se coloca relativo a t.rest (que se mueve según cuántas profesiones haya)
    child = t.rest
    y = 0
    Head("Mapa y minimapa")
    Box("Nodos en mapa y minimapa", function() return ns.char.showNodes end, function() ns.ToggleSetting("showNodes") end)
    Box("Hierbas", function() return ns.SettingOn("showHerbNodes") end, function() ns.ToggleSetting("showHerbNodes") end)
    Box("Menas", function() return ns.SettingOn("showMineNodes") end, function() ns.ToggleSetting("showMineNodes") end)
    Box("Solo de mis profesiones", function() return ns.SettingOn("nodesOnlyMine") end, function() ns.ToggleSetting("nodesOnlyMine") end)
    Box("Puntos posibles (base clásica)", function() return ns.SettingOn("showClassic") end, function() ns.ToggleSetting("showClassic") end)
    Box("Zonas de desuello", function() return ns.SettingOn("showSkin") end, function() ns.ToggleSetting("showSkin") end)
    Box("Ruta en el mapa", function() return ns.char.routeMap end, function() ns.ToggleSetting("routeMap") end)
    Box("Ruta en el minimapa", function() return ns.char.routeMini end, function() ns.ToggleSetting("routeMini") end)
    Box("Buscador en el mapa", function() return ns.SettingOn("mapSearch") end, function() ns.ToggleMapSearch() end)
    Box("Botones de filtro en el mapa", function() return ns.SettingOn("filterButtons") end,
        function() ns.ToggleSetting("filterButtons"); ns.UpdateFilterButtons() end)
    Box("Botón de rutas en el mapa", function() return ns.SettingOn("routeButton") end,
        function() ns.ToggleSetting("routeButton"); ns.UpdateFilterButtons() end)
    Buttons({
        { "Rehacer la ruta", function() ns.BuildRoute(); ns.Print(ns.L("ruta rehecha.")) end },
        { "Hierbas y menas, una a una", function(self) ns.FilterQuickMenu(self) end },
    })
    Gap()
    Head("Hermandad y layer")
    Box("Compartir con amigos y hermandad", function() return ns.db.share end, function() ns.db.share = not ns.db.share end)
    Box("Invitar a los míos a cambiar de layer", function() return ns.db.layerHost end, function() ns.db.layerHost = not ns.db.layerHost end)
    Buttons({ { "Cambiar de layer", function() ns.LayerFromMenu() end } })
    Gap()
    Head("Herramientas")
    Buttons({
        { "Escanear la subasta", function() if ns.AHOpen() then ns.StartScan() else ns.Print(ns.L("abre la casa de subastas para escanear.")) end end },
        { "¿Vendo o espero?", function() ns.ToggleVentas() end },
        { "Tutorial", function() ns.ShowTutorial(1) end },
    })
    Gap()
    Head("Comandos")
    local cmds = Text(child, 11, 0.7, 0.7, 0.7)
    cmds:SetPoint("TOPLEFT", 2, -y)
    cmds:SetWidth(INNER_W - 4)
    t.widgets[#t.widgets + 1] = { Update = function()
        cmds:SetText(ns.L("/oficios · /oficios subir|oro · /oficios seguro|max · /oficios ruta · /oficios nodos · /oficios layer") .. "\n"
            .. ns.L("/oficios escanear · /oficios precios · /oficios objetivo 250 · /oficios seguidor · /oficios tutorial · /oficios informe") .. "\n"
            .. ns.L("/oficios buscar flor de paz (también con el buscador del mapa)"))
    end }
    y = y + 50
    t.restH = y
end

local function PaintOptionsTab()
    local t = journal.opts
    -- casillas de las profesiones de este personaje (y la línea de oro)
    local items = ns.ProfListItems()
    local child = t.scroll.child
    for i, it in ipairs(items) do
        local cb = t.profBoxes[i]
        if not cb then
            cb = CreateFrame("CheckButton", nil, child, "UICheckButtonTemplate")
            cb:SetSize(22, 22)
            cb.label = Text(child, 12)
            cb.label:SetPoint("LEFT", cb, "RIGHT", 1, 1)
            cb.label:SetJustifyV("MIDDLE")
            t.profBoxes[i] = cb
        end
        local row, colX = math.floor((i - 1) / 2), ((i - 1) % 2) * (INNER_W / 2)
        cb:ClearAllPoints()
        cb:SetPoint("TOPLEFT", colX, -(t.profTop + row * 24))
        cb:SetChecked(it.checked() and true or false)
        cb.label:SetText(it.text)
        cb:SetScript("OnClick", function() it.func() end)
        cb:Show(); cb.label:Show()
    end
    for i = #items + 1, #t.profBoxes do t.profBoxes[i]:Hide(); t.profBoxes[i].label:Hide() end
    local y = t.profTop + math.ceil(#items / 2) * 24
    t.afterProf:ClearAllPoints()
    t.afterProf:SetPoint("TOPLEFT", 0, -y)
    y = y + t.afterH
    -- con la ventana ancha, el resto va en una segunda columna; si no, debajo
    local W = ContentWidth()
    t.rest:ClearAllPoints()
    if W >= INNER_W * 2 + 24 then
        t.rest:SetPoint("TOPLEFT", INNER_W + 24, 0)
        t.twoCols = true
        child:SetHeight(math.max(y, t.restH))
    else
        t.rest:SetPoint("TOPLEFT", 0, -y)
        t.twoCols = false
        child:SetHeight(y + t.restH)
    end
    child:SetWidth(W)
    for _, w in ipairs(t.widgets) do w:Update() end
    journal.status:SetText(StatusLine())
end

---------------------------------------------------------------- la ventana
local function TabKey(tab)
    if tab == "opciones" or tab == "zonas" then return tab end
    return "plan"
end

local function SelectTab(tab)
    journal.tab = TabKey(tab)
    journal.plan:SetShown(journal.tab == "plan")
    journal.opts:SetShown(journal.tab == "opciones")
    if journal.zones then journal.zones:SetShown(journal.tab == "zonas") end
    for key, b in pairs(journal.tabs) do b:SetSelected(key == journal.tab) end
end

-- La esquina de abajo a la derecha estira la ventana (las tres pestañas a la vez) y guarda el tamaño
local function AddGrip()
    if not journal.SetResizable then return end
    journal:SetResizable(true)
    if journal.SetResizeBounds then
        journal:SetResizeBounds(MIN_W, MIN_H, MAX_W, MAX_H)
    else
        if journal.SetMinResize then journal:SetMinResize(MIN_W, MIN_H) end
        if journal.SetMaxResize then journal:SetMaxResize(MAX_W, MAX_H) end
    end
    local grip = CreateFrame("Button", nil, journal)
    journal.grip = grip
    grip:SetSize(16, 16)
    grip:SetPoint("BOTTOMRIGHT", -3, 3)
    grip:SetFrameLevel(journal:GetFrameLevel() + 20)
    grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
    grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
    grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
    grip:SetScript("OnMouseDown", function(_, button)
        if button == "LeftButton" and not InCombatLockdown() then journal:StartSizing("BOTTOMRIGHT") end
    end)
    grip:SetScript("OnMouseUp", function()
        journal:StopMovingOrSizing()
        local w, h = journal:GetWidth(), journal:GetHeight()
        if w and h and w > 0 and h > 0 then ns.char.journalSize = { math.floor(w + 0.5), math.floor(h + 0.5) } end
        local point, _, rel, x, y = journal:GetPoint()
        ns.char.pos.journal = { point, rel, x, y }
        ns.PaintJournal()
    end)
    grip:SetScript("OnDoubleClick", function()
        ns.char.journalSize = nil
        journal:SetSize(WIN_W, WIN_H)
        ns.PaintJournal()
    end)
    grip:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOPLEFT")
        GameTooltip:AddLine(ns.L("Arrastra para cambiar el tamaño."), 1, 1, 1)
        GameTooltip:AddLine(ns.L("Doble clic: tamaño normal."), 0.7, 0.7, 0.7)
        GameTooltip:Show()
    end)
    grip:SetScript("OnLeave", GameTooltip_Hide)
    -- al estirarla se recolocan las columnas (como mucho unas pocas veces por segundo)
    local pending
    journal:SetScript("OnSizeChanged", function()
        if pending then return end
        pending = true
        ns.After(0.05, function()
            pending = nil
            ns.PaintJournal()
        end)
    end)
end

local function BuildJournal()
    local sz = ns.char.journalSize
    journal = Panel("KbOficiosJournal", sz and sz[1] or WIN_W, sz and sz[2] or WIN_H)
    journal:SetFrameStrata("HIGH")
    Movable(journal, "journal")
    journal:Hide()
    tinsert(UISpecialFrames, "KbOficiosJournal")
    local icon = journal:CreateTexture(nil, "ARTWORK")
    icon:SetSize(26, 26)
    icon:SetPoint("TOPLEFT", 10, -6)
    ns.SetPlanIcon(icon)
    local title = Text(journal, 15, 1, 0.82, 0)
    title:SetPoint("LEFT", icon, "RIGHT", 6, 0)
    title:SetJustifyV("MIDDLE")
    title:SetText(ns.L("Plan de Oficios"))
    journal.titleText = title
    local close = CreateFrame("Button", nil, journal, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", -2, -2)
    -- pestañas, de izquierda a derecha: Plan · Oficio en Zona · Opciones
    -- Plan y Oficio en Zona: debajo del título, a la izquierda; Opciones: arriba a la derecha, junto a la X
    local tPlan = TabButton(journal)
    tPlan:SetPoint("TOPLEFT", 12, -37)
    tPlan:SetScript("OnClick", function() SelectTab("plan"); ns.PaintJournal() end)
    local tZones = TabButton(journal)
    tZones:SetPoint("LEFT", tPlan, "RIGHT", 4, 0)
    tZones:SetScript("OnClick", function() SelectTab("zonas"); ns.PaintJournal() end)
    local tOpts = TabButton(journal)
    tOpts:SetPoint("TOPRIGHT", -34, -6)
    tOpts:SetScript("OnClick", function() SelectTab("opciones"); ns.PaintJournal() end)
    journal.tabs = { plan = tPlan, opciones = tOpts, zonas = tZones }
    -- línea dorada bajo el título y las pestañas
    local rule = journal:CreateTexture(nil, "ARTWORK")
    rule:SetColorTexture(0.83, 0.63, 0.09, 0.45)
    rule:SetHeight(1)
    rule:SetPoint("TOPLEFT", 10, -33)
    rule:SetPoint("TOPRIGHT", -10, -33)
    journal.status = Text(journal, 11, 0.6, 0.6, 0.6)
    journal.status:SetPoint("BOTTOMLEFT", 14, 9)
    journal.status:SetPoint("BOTTOMRIGHT", -26, 9)
    journal.status:SetWordWrap(false)

    -- pestaña Plan
    local plan = CreateFrame("Frame", nil, journal)
    plan:SetAllPoints()
    plan.goalSeg = Seg(plan, 214, { { value = "subir", text = "Subir" }, { value = "oro", text = "Oro" } },
        function() return ns.char.mode == "oro" and "oro" or "subir" end, function(v) SetMode(v) end, "Objetivo:", 66)
    plan.goalSeg:SetPoint("RIGHT", plan.zoneSeg or plan, "LEFT", -18, 0)
    plan.zoneSeg = Seg(plan, 214, { { value = "seguro", text = "Seguras" }, { value = "max", text = "Máximo" } },
        function() return ns.ZoneMode() == "max" and "max" or "seguro" end, function(v) SetZoneMode(v) end, "Zonas:", 52)
    plan.zoneSeg:SetPoint("TOPRIGHT", -16, -39)
    plan.goalSeg:ClearAllPoints()
    plan.goalSeg:SetPoint("RIGHT", plan.zoneSeg, "LEFT", -18, 0)
    plan.scroll = ScrollArea(plan)
    plan.cards = {}
    plan.empty = Text(plan.scroll.child, 12, 0.7, 0.7, 0.7)
    plan.empty:SetPoint("TOPLEFT", 4, -4)
    plan.empty:SetWidth(INNER_W - 8)
    plan.empty:SetText(ns.L("Aún no veo tus profesiones: abre la ventana de cada una una vez."))
    journal.plan = plan

    -- pestaña Opciones
    local opts = CreateFrame("Frame", nil, journal)
    opts:SetAllPoints()
    opts.head = Text(opts, 12, 0.85, 0.85, 0.85)
    opts.head:SetPoint("LEFT", journal.tabs.zonas, "RIGHT", 18, 0)
    opts.scroll = ScrollArea(opts)
    BuildOptionsTab(opts)
    journal.opts = opts

    -- pestaña Oficio en Zona (Zones.lua)
    if ns.BuildZonesTab then journal.zones = ns.BuildZonesTab(journal) end
    AddGrip()

    journal:SetScript("OnShow", function() ns.PaintJournal() end)
    journal:SetScript("OnHide", HideOpenButtons)
    -- los botones seguros siguen a la ventana al moverla y al desplazar las tarjetas
    local acc = 0
    journal:SetScript("OnUpdate", function(_, dt)
        acc = acc + dt
        if acc < 0.05 then return end
        acc = 0
        PlaceOpenButtons()
    end)
    Restore(journal, "journal", { "CENTER", UIParent, "CENTER", 0, 40 })
    SelectTab("plan")
end

local function PaintJournal()
    if not (journal and journal:IsShown()) then return end
    journal.tabs.plan:SetLabel(ns.L("Plan"))
    journal.tabs.zonas:SetLabel(ns.L("Oficio en Zona"))
    journal.tabs.opciones:SetLabel(ns.L("Opciones"))
    if journal.tab == "opciones" then
        journal.opts.head:SetText(ns.L("Cómo se ve y cómo funciona Plan de Oficios."))
        PaintOptionsTab(); PlaceOpenButtons()
    elseif journal.tab == "zonas" then
        HideOpenButtons()
        if ns.PaintZonesTab then ns.PaintZonesTab(journal) end
    else PaintPlanTab() end
end
ns.PaintJournal = function() ns.Safe("ventana", PaintJournal) end

-- Abre la ventana en una pestaña (sin decir cuál, en Plan); si ya estaba abierta en esa pestaña, la cierra
function ns.ShowWindow(tab, toggle)
    if not journal then BuildJournal() end
    tab = TabKey(tab)
    if toggle and journal:IsShown() and journal.tab == tab then journal:Hide(); return end
    SelectTab(tab)
    journal:Show()
    -- Al abrirla, el plan recién hecho: si aún no se había calculado (abierta nada más entrar) o es de
    -- hace rato, se rehace ya en vez de enseñar "Aún no veo tus profesiones" hasta el siguiente repaso.
    if ns.Refresh and (not ns.planAt or GetTime() - ns.planAt > 9) then
        if not next(ns.profs or {}) and ns.ScanProfessions then ns.Safe("profesiones", ns.ScanProfessions) end
        ns.Safe("refresco", ns.Refresh)
    else
        ns.PaintJournal()
    end
end

function ns.ToggleJournal() ns.ShowWindow("plan", true) end
function ns.ToggleOptions() ns.ShowWindow("opciones", true) end

---------------------------------------------------------------------------
-- ¿Vendo o espero?
---------------------------------------------------------------------------
local ventas
local MAXROWS = 40
local ROW_H = 24
local VW = 640
local VH, VH_MIN, VH_MAX = 620, 440, 1000
local BOX_TOP, HEAD_H = 64, 24    -- dónde empieza el recuadro de la lista y lo que ocupan sus títulos
local COIN = "Interface\\Icons\\INV_Misc_Coin_01"
local CHART_DAYS = 14
-- con «Grupos desplegables» (Opciones, apagado de serie), la lista va en grupos con su título
local GROUP = { de = "Vender ya", sell = "Vender ya", some = "Puedes vender", ok = "Puedes vender", wait = "Esperar" }
local ORDER = { de = 0, sell = 1, some = 2, ok = 3, wait = 4, old = 5, learn = 6, none = 7 }
-- columnas: x dentro de la fila
local COL = { name = 30, bags = 262, now = 314, normal = 404, advice = 488 }
local ROW_W = VW - 24 - 12 - 14        -- deja sitio a la barra de desplazamiento

local function Hex(code)
    code = code or "ffffff"
    return tonumber(code:sub(1, 2), 16) / 255, tonumber(code:sub(3, 4), 16) / 255, tonumber(code:sub(5, 6), 16) / 255
end

-- En la ayuda de cada fila, de quién es el precio: verde = tu escaneo, azul = de un compañero, gris = otros
local function SourceColor(src)
    if src == "yo" then return "40ff40" end
    if type(src) == "string" and src:sub(1, 4) == "red:" then return "66bbff" end
    return "999999"
end

local function Strip(parent, a)
    local t = parent:CreateTexture(nil, "BORDER")
    t:SetColorTexture(1, 1, 1, a or 0.04)
    return t
end

-- días de la semana (date("%w"): 0 = domingo)
local WD_SHORT = { "do", "lu", "ma", "mi", "ju", "vi", "sá" }
local WD_LONG = { "domingo", "lunes", "martes", "miércoles", "jueves", "viernes", "sábado" }
local function Weekday(day) return tonumber(date("%w", day * ns.DAY + 43200)) + 1 end

---------------------------------------------------------------------------
-- Gráfica de líneas: el precio más bajo de cada día de las 2 últimas semanas, con el día de la semana
---------------------------------------------------------------------------
local CHART_H = 150
local function BuildChart(parent)
    local c = Inset(parent)
    c:SetSize(VW - 24, CHART_H)
    c.title = Text(c, 12, 1, 0.82, 0)
    c.title:SetPoint("TOPLEFT", 8, -6)
    c.legend = Text(c, 10, 0.6, 0.6, 0.6)
    c.legend:SetPoint("TOPRIGHT", -8, -8)
    c.legend:SetJustifyH("RIGHT")
    c.plotL, c.plotB, c.plotW, c.plotH = 50, 22, VW - 24 - 50 - 10, CHART_H - 52
    c.yTop = Text(c, 10, 0.6, 0.6, 0.6); c.yTop:SetJustifyH("RIGHT"); c.yTop:SetWidth(42)
    c.yTop:SetPoint("TOPRIGHT", c, "BOTTOMLEFT", c.plotL - 6, c.plotB + c.plotH + 5)
    c.yBot = Text(c, 10, 0.6, 0.6, 0.6); c.yBot:SetJustifyH("RIGHT"); c.yBot:SetWidth(42)
    c.yBot:SetPoint("BOTTOMRIGHT", c, "BOTTOMLEFT", c.plotL - 6, c.plotB - 4)
    c.base = c:CreateTexture(nil, "ARTWORK")
    c.base:SetColorTexture(1, 1, 1, 0.15)
    c.base:SetPoint("BOTTOMLEFT", c.plotL, c.plotB)
    c.base:SetSize(c.plotW, 1)
    c.norm = c:CreateTexture(nil, "ARTWORK")
    c.norm:SetColorTexture(1, 1, 1, 0.35)
    c.norm:SetSize(c.plotW, 1)
    c.normText = Text(c, 10, 0.75, 0.75, 0.75)
    c.lines = {}
    c.days = {}
    local slot = c.plotW / CHART_DAYS
    c.slot = slot
    for i = 1, CHART_DAYS do
        local hit = CreateFrame("Frame", nil, c)
        hit:SetSize(slot, c.plotH + 18)
        hit:SetPoint("BOTTOMLEFT", c.plotL + (i - 1) * slot, c.plotB - 18)
        hit:EnableMouse(true)
        hit.col = hit:CreateTexture(nil, "BACKGROUND", nil, 3)   -- columna al pasar el ratón / fin de semana
        hit.col:SetPoint("BOTTOMLEFT", 0, 18)
        hit.col:SetSize(slot, c.plotH)
        hit.col:SetColorTexture(1, 1, 1, 0.06)
        hit.col:Hide()
        hit.dot = c:CreateTexture(nil, "OVERLAY")
        hit.wd = Text(c, 10, 0.6, 0.6, 0.6)
        hit.wd:SetPoint("TOP", hit, "BOTTOM", 0, 15)
        hit.wd:SetJustifyH("CENTER")
        hit:SetScript("OnEnter", function(self)
            if not self.day then return end
            self.col:Show()
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            local name = ns.L(WD_LONG[Weekday(self.day)])
            GameTooltip:AddLine(self.isToday and (ns.L("Hoy") .. ", " .. name)
                or (name .. " " .. date("%d/%m", self.day * ns.DAY + 43200)), 1, 0.82, 0)
            if self.price then
                GameTooltip:AddLine(ns.Money(self.price), 1, 1, 1)
            else
                GameTooltip:AddLine(ns.L("Sin datos ese día"), 0.6, 0.6, 0.6)
            end
            GameTooltip:Show()
        end)
        hit:SetScript("OnLeave", function(self) self.col:Hide(); GameTooltip:Hide() end)
        c.days[i] = hit
    end
    c.empty = Text(c, 11, 0.6, 0.6, 0.6)
    c.empty:SetPoint("CENTER", c, "BOTTOMLEFT", c.plotL + c.plotW / 2, c.plotB + c.plotH / 2)
    c.empty:SetJustifyH("CENTER")
    c.empty:SetWidth(c.plotW - 20)
    return c
end

local function Line(c, i)
    local l = c.lines[i]
    if not l and c.CreateLine then
        l = c:CreateLine(nil, "ARTWORK")
        if l.SetThickness then l:SetThickness(2) end
        c.lines[i] = l
    end
    return l
end

local function ClearChart(c, msg)
    for _, d in ipairs(c.days) do d.dot:Hide(); d.day = nil end
    for _, l in pairs(c.lines) do l:Hide() end
    c.yTop:SetText(""); c.yBot:SetText(""); c.norm:Hide(); c.normText:SetText("")
    c.empty:SetText(msg or "")
end

-- La subasta de la pestaña elegida
local function ViewMarket()
    return ventas.view == "neutral" and ns.NeutralMarket() or ns.Market()
end

local function PaintChart(c, e)
    local today = math.floor(time() / ns.DAY)
    local first = today - CHART_DAYS + 1
    for i, d in ipairs(c.days) do
        local day = first + i - 1
        d.wd:SetText(day == today and ns.L("hoy") or ns.L(WD_SHORT[Weekday(day)]))
        d.wd:SetTextColor(0.6, 0.6, 0.6)
    end
    if not e then
        c.title:SetText(ns.L("Precio de las 2 últimas semanas"))
        c.legend:SetText("")
        ClearChart(c, ns.L("Elige un objeto de la lista."))
        return
    end
    local hist = ViewMarket().days[e.id] or {}
    local vals, lo, hi, n = {}, nil, nil, 0
    for i = 1, CHART_DAYS do
        local p = hist[first + i - 1]
        if i == CHART_DAYS and e.info.current and not e.info.approx and not e.info.old and (not p or e.info.current < p) then p = e.info.current end
        vals[i] = p
        if p then n = n + 1; lo = math.min(lo or p, p); hi = math.max(hi or p, p) end
    end
    local normal = e.info.normal
    if normal then lo = math.min(lo or normal, normal); hi = math.max(hi or normal, normal) end
    c.title:SetText("|T" .. ns.ItemIcon(e.id) .. ":14:14:0:0:64:64:5:59:5:59|t " .. ns.ItemName(e.id))
    if n == 0 then
        c.legend:SetText("")
        ClearChart(c, ns.L("Aún no hay precios de estos días: escanea la subasta y vuelve mañana."))
        return
    end
    c.empty:SetText("")
    -- el día de la semana que mejor se vende (con al menos 5 días de datos y un 3% sobre lo normal)
    local sum, cnt = {}, {}
    for i = 1, CHART_DAYS do
        if vals[i] then
            local w = Weekday(first + i - 1)
            sum[w] = (sum[w] or 0) + vals[i]; cnt[w] = (cnt[w] or 0) + 1
        end
    end
    local best, bestAvg
    for w, s in pairs(sum) do
        local avg = s / cnt[w]
        if not bestAvg or avg > bestAvg then best, bestAvg = w, avg end
    end
    local ref = normal or ns.Median(vals) or 0
    if n >= 5 and best and ref > 0 and bestAvg >= ref * 1.03 then
        c.legend:SetText((ns.L("mejor día para vender: |cff40ff40%s|r")):format(ns.L(WD_LONG[best])))
        for i, d in ipairs(c.days) do
            if Weekday(first + i - 1) == best and first + i - 1 ~= today then d.wd:SetTextColor(0.25, 1, 0.25) end
        end
    else
        c.legend:SetText(ns.L("lo más barato de cada día"))
    end
    -- escala que no empieza en 0, para que se vean las subidas y bajadas
    local span = hi - lo
    if span < hi * 0.1 then span = hi * 0.1 end
    local bottom = math.max(0, lo - span * 0.25)
    local top = hi + span * 0.15
    local function Y(p) return (p - bottom) / (top - bottom) * c.plotH end
    c.yTop:SetText(ns.Money(top, true)); c.yBot:SetText(ns.Money(bottom, true))
    local ar, ag, ab = Hex(e.info.color)
    local prevX, prevY, li = nil, nil, 0
    for _, l in pairs(c.lines) do l:Hide() end
    for i, d in ipairs(c.days) do
        local p = vals[i]
        d.day, d.price, d.isToday = first + i - 1, p, i == CHART_DAYS
        if p then
            local x, y = c.plotL + (i - 0.5) * c.slot, c.plotB + Y(p)
            d.y = y
            local size = d.isToday and 8 or 5
            d.dot:SetSize(size, size)
            d.dot:ClearAllPoints()
            d.dot:SetPoint("CENTER", c, "BOTTOMLEFT", x, y)
            if d.isToday then d.dot:SetColorTexture(ar, ag, ab, 1) else d.dot:SetColorTexture(1, 0.82, 0.2, 1) end
            d.dot:Show()
            if prevX then
                li = li + 1
                local l = Line(c, li)
                if l then
                    l:SetColorTexture(0.83, 0.63, 0.09, 0.9)
                    l:SetStartPoint("BOTTOMLEFT", c, prevX, prevY)
                    l:SetEndPoint("BOTTOMLEFT", c, x, y)
                    l:Show()
                end
            end
            prevX, prevY = x, y
        else
            d.dot:Hide(); d.y = nil
        end
    end
    if normal then
        c.norm:ClearAllPoints()
        c.norm:SetPoint("BOTTOMLEFT", c.plotL, c.plotB + Y(normal))
        c.norm:Show()
        c.normText:ClearAllPoints()
        c.normText:SetPoint("BOTTOMLEFT", c.norm, "TOPLEFT", 2, 1)
        c.normText:SetText((ns.L("normal %s")):format(ns.Money(normal)))
    else
        c.norm:Hide(); c.normText:SetText("")
    end
end

---------------------------------------------------------------------------
-- La ventana
---------------------------------------------------------------------------
local PaintRows

local function SelectRow(row)
    -- clic en el título de un grupo: se pliega o se despliega (se recuerda en cada personaje)
    if row.group then
        ns.char.ventasFold = ns.char.ventasFold or {}
        ns.char.ventasFold[row.group] = not ns.char.ventasFold[row.group] or nil
        ns.RefreshVentas()
        return
    end
    if not row.entry then return end
    ventas.selected = row.entry.id
    PaintRows()
    PaintChart(ventas.chart, row.entry)
end

local function RowTooltipVentas(self)
    local e = self.entry
    if not e then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:AddLine("|T" .. ns.ItemIcon(e.id) .. ":16:16:0:0:64:64:5:59:5:59|t " .. ns.ItemName(e.id), 1, 1, 1)
    if e.keep then
        GameTooltip:AddLine(ns.L("Guárdalo"), 1, 0.63, 0.25)
        GameTooltip:AddLine(ns.L("Lo usas para subir una profesión."), 0.85, 0.85, 0.85, true)
    else
        local r, g, b = Hex(e.info.color)
        GameTooltip:AddLine(e.info.label, r, g, b)
        if e.info.detail and e.info.detail ~= "" then GameTooltip:AddLine(e.info.detail, 0.85, 0.85, 0.85, true) end
    end
    if e.deText then GameTooltip:AddLine(e.deText, 0.75, 0.75, 0.75, true) end
    if e.info.t then
        local from = ns.SourceName(e.info.src)
        local r, g, b = Hex(SourceColor(e.info.src))
        GameTooltip:AddLine((ns.L("Precio de %s.")):format(ns.Ago(e.info.t) .. (from and (" (" .. from .. ")") or "")), r, g, b)
    end
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine("|cffffd100" .. ns.L("Clic") .. "|r: " .. ns.L("ver su gráfica de precio"), 1, 1, 1)
    GameTooltip:Show()
end

local function MakeRow(i)
    local row = CreateFrame("Button", nil, ventas.box)
    row:SetSize(ROW_W, ROW_H)
    row:SetPoint("TOPLEFT", 6, -HEAD_H - (i - 1) * ROW_H)
    row.stripe = Strip(row, i % 2 == 0 and 0.03 or 0)
    row.stripe:SetAllPoints()
    row.hl = row:CreateTexture(nil, "HIGHLIGHT")
    row.hl:SetAllPoints()
    row.hl:SetColorTexture(1, 1, 1, 0.08)
    row.sel = row:CreateTexture(nil, "BORDER", nil, 1)
    row.sel:SetAllPoints()
    row.sel:SetColorTexture(0.83, 0.63, 0.09, 0.18)
    row.mark = row:CreateTexture(nil, "ARTWORK")      -- barrita del color del consejo
    row.mark:SetSize(3, ROW_H - 4)
    row.mark:SetPoint("LEFT", 2, 0)
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(20, 20)
    row.icon:SetPoint("LEFT", 8, 0)
    row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    local function Col(x, w, r, g, b)
        local t = Text(row, 12, r, g, b)
        t:SetPoint("LEFT", x, 0)
        t:SetJustifyV("MIDDLE")
        if w then t:SetWidth(w) end
        if t.SetWordWrap then t:SetWordWrap(false) end
        return t
    end
    row.name = Col(COL.name, COL.bags - COL.name - 8)
    row.header = Text(row, 12, 1, 0.82, 0)
    row.header:SetPoint("LEFT", 6, 0)
    row.header:SetJustifyV("MIDDLE")
    row.bags = Col(COL.bags)
    row.now = Col(COL.now)
    row.normal = Col(COL.normal, nil, 0.7, 0.7, 0.7)
    row.advice = Col(COL.advice, ROW_W - COL.advice - 4)
    row:SetScript("OnClick", SelectRow)
    row:SetScript("OnEnter", RowTooltipVentas)
    row:SetScript("OnLeave", function() GameTooltip:Hide() end)
    row:EnableMouseWheel(true)
    row:SetScript("OnMouseWheel", function(_, delta) ventas:GetScript("OnMouseWheel")(ventas, delta) end)
    ventas.rows[i] = row
    return row
end

-- Cuántas filas caben con el alto que tiene ahora la ventana
local function VisibleRows()
    local h = ventas:GetHeight() or VH
    local bottom = ventas.bottomH or (CHART_H + 50)
    return math.max(3, math.min(MAXROWS, math.floor((h - BOX_TOP - HEAD_H - bottom - 10) / ROW_H)))
end

PaintRows = function()
    local list = ventas.lines or {}
    local vis = VisibleRows()
    local maxOff = math.max(0, #list - vis)
    ventas.offset = math.max(0, math.min(ventas.offset or 0, maxOff))
    for i = 1, math.max(vis, #ventas.rows) do
        local row = ventas.rows[i] or (i <= vis and MakeRow(i))
        if row then
            local e = i <= vis and list[ventas.offset + i]
            row.entry = e and not e.header and e or nil
            row.group = e and e.group or nil
            row.header:SetText(e and e.header or "")
            row.icon:SetShown(row.entry ~= nil)
            row.mark:SetShown(row.entry ~= nil)
            if e and e.header then
                row.stripe:SetColorTexture(0.2, 0.6, 1, 0.12)
                for _, t in ipairs({ row.name, row.bags, row.now, row.normal, row.advice }) do t:SetText("") end
                row.sel:Hide()
                row:Show()
            elseif e then
                row.stripe:SetColorTexture(1, 1, 1, (ventas.offset + i) % 2 == 0 and 0.03 or 0)
                row.icon:SetTexture(ns.ItemIcon(e.id))
                row.name:SetText((e.keep and "|cffffa040" or "|cffffffff") .. ns.ItemName(e.id) .. "|r")
                row.bags:SetText(tostring(e.n))
                row.now:SetText(e.info.current and ((e.info.approx and "~" or "") .. ns.Money(e.info.current)) or "-")
                row.normal:SetText(e.info.normal and ns.Money(e.info.normal) or "-")
                row.mark:SetColorTexture(Hex(e.keep and "ffa040" or e.info.color))
                row.advice:SetText(e.keep and ("|cffffa040" .. ns.L("Guárdalo") .. "|r")
                    or ("|cff" .. e.info.color .. e.info.label .. "|r" .. (e.info.old and "|cff999999 *|r" or "")))
                row.sel:SetShown(e.id == ventas.selected)
                row:Show()
            else
                row:Hide()
            end
        end
    end
    -- barra de desplazamiento: solo si no cabe todo
    local sb = ventas.scroll
    sb:ClearAllPoints()
    sb:SetPoint("TOPRIGHT", -5, -HEAD_H)
    sb:SetHeight(vis * ROW_H)
    if maxOff > 0 then
        sb.busy = true
        sb:SetMinMaxValues(0, maxOff)
        sb:SetValue(ventas.offset)
        sb.busy = false
        sb:Show()
    else
        sb:Hide()
    end
    if #list == 0 then
        ventas.empty:SetText(ventas.noScan and ns.L("Aún no has escaneado una subasta neutral. Abre la de Gadgetzan, Bahía del Botín o Vista Eterna y pulsa «Escanear subasta».")
            or ns.L("No llevas nada con precio de subasta."))
    else
        ventas.empty:SetText("")
    end
end

local function SaveSize()
    ventas:StopMovingOrSizing()
    local h = ventas:GetHeight()
    if h and h > 0 then ns.char.ventasH = math.floor(h + 0.5) end
    local point, _, rel, x, y = ventas:GetPoint()
    ns.char.pos.ventas = { point, rel, x, y }
    ns.RefreshVentas()
end

local function BuildVentas()
    ventas = Panel("KbOficiosVentas", VW, math.max(VH_MIN, ns.char.ventasH or VH))
    ventas.view = ns.AtNeutralAH() and "neutral" or "bando"
    ventas:SetFrameStrata("HIGH")
    Movable(ventas, "ventas")
    ventas:Hide()
    tinsert(UISpecialFrames, "KbOficiosVentas")
    -- cabecera con las medidas de Plan de Misiones (K.Kit.Header): icono, título dorado, «(?)» y línea;
    -- debajo, las pestañas (una por subasta) y de cuándo son los precios. Opciones, junto a la X
    local icon = ventas:CreateTexture(nil, "ARTWORK")
    icon:SetSize(22, 22)
    icon:SetPoint("TOPLEFT", 10, -4)
    icon:SetTexture(COIN)
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    local title = Text(ventas, 15, 1, 0.82, 0)
    title:SetPoint("LEFT", icon, "RIGHT", 6, 0)
    title:SetJustifyV("MIDDLE")
    ventas.titleText = title
    local hub = rawget(_G, "Kaballaddon")
    if hub and hub.Kit and hub.Kit.HelpButton then
        local help = hub.Kit.HelpButton(ventas, function() return ns.L("¿Vendo o espero?") end, function()
            return ns.L("Qué vender ya y qué guardar de tus bolsas, con la gráfica de precios.") .. "\n\n"
                .. ns.L("No pongas más de 2 o 3 montones del mismo objeto a la vez.")
        end)
        help:SetPoint("LEFT", title, "RIGHT", 4, 0)
    end
    local close = CreateFrame("Button", nil, ventas, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", -2, -2)
    local rule = ventas:CreateTexture(nil, "ARTWORK")
    rule:SetColorTexture(0.83, 0.63, 0.09, 0.45)
    rule:SetHeight(1)
    rule:SetPoint("TOPLEFT", 10, -29)
    rule:SetPoint("TOPRIGHT", -10, -29)
    -- qué subasta es y dónde está (en las pestañas y en las casillas de arriba)
    local function AHTip(owner, neutral, note)
        local name, what, where = ns.AHInfo(neutral)
        GameTooltip:SetOwner(owner, "ANCHOR_TOP")
        GameTooltip:AddLine(name, 1, 0.82, 0)
        GameTooltip:AddLine(what, 1, 1, 1, true)
        GameTooltip:AddLine("|cffffd100" .. ns.L("Dónde:") .. "|r " .. where, 1, 1, 1, true)
        if note then GameTooltip:AddLine(note, 0.7, 0.7, 0.7, true) end
        GameTooltip:Show()
    end
    local function View(key)
        ventas.view, ventas.offset, ventas.optsOpen = key, 0, false
        ns.RefreshVentas()
    end
    local tFaction = TabButton(ventas)
    tFaction:SetPoint("TOPLEFT", 6, -33)
    tFaction:SetScript("OnClick", function() View("bando") end)
    local tNeutral = TabButton(ventas)
    tNeutral:SetPoint("LEFT", tFaction, "RIGHT", 4, 0)
    tNeutral:SetScript("OnClick", function() View("neutral") end)
    ventas.tabs = { bando = tFaction, neutral = tNeutral }
    -- Opciones: arriba a la derecha, como en Plan de Oficios; otro clic vuelve a la lista
    ventas.optsTab = TabButton(ventas)
    ventas.optsTab:SetPoint("TOPRIGHT", -34, -3)
    ventas.optsTab:SetScript("OnClick", function()
        ventas.optsOpen = not ventas.optsOpen
        ns.RefreshVentas()
    end)
    for key, tab in pairs(ventas.tabs) do
        tab:SetScript("OnEnter", function(self) AHTip(self, key == "neutral") end)
        tab:SetScript("OnLeave", function() GameTooltip:Hide() end)
    end
    ventas.sub = Text(ventas, 11, 0.6, 0.6, 0.6)
    ventas.sub:SetPoint("TOPRIGHT", -14, -39)
    ventas.sub:SetWidth(VW - 14 - 300)
    ventas.sub:SetJustifyH("RIGHT")
    ventas.sub:SetJustifyV("MIDDLE")
    if ventas.sub.SetWordWrap then ventas.sub:SetWordWrap(false) end
    -- pestaña Opciones: qué precios salen al pasar el ratón por un objeto y cómo se ve la lista
    local opts = Inset(ventas)
    ventas.opts = opts
    opts:SetPoint("TOPLEFT", 12, -BOX_TOP)
    opts:SetPoint("BOTTOMRIGHT", -12, 36)
    opts:Hide()
    ventas.optHeads, ventas.checks = {}, {}
    local optY = 12
    local function OptHead(key)
        local h = Text(opts, 13, 1, 0.82, 0)
        h:SetPoint("TOPLEFT", 14, -optY)
        h.key = key
        ventas.optHeads[#ventas.optHeads + 1] = h
        optY = optY + 22
    end
    local function OptCheck(get, set, name, tip)
        local cb = Check(opts, name, get, function(on) set(on); ns.RefreshVentas(); ns.RefreshProfit() end)
        cb:SetPoint("TOPLEFT", 12, -optY)
        optY = optY + 26
        -- la ficha sale también al pasar por el nombre, que además se puede pulsar
        local hit = CreateFrame("Button", nil, opts)
        hit:SetPoint("TOPLEFT", cb.label, "TOPLEFT", 0, 4)
        hit:SetPoint("BOTTOMRIGHT", cb.label, "BOTTOMRIGHT", 0, -4)
        hit:SetScript("OnClick", function() set(not get()); ns.RefreshVentas(); ns.RefreshProfit() end)
        cb.hit = hit
        for _, f in ipairs({ cb, hit }) do
            f:SetScript("OnEnter", function(self) tip(self) end)
            f:SetScript("OnLeave", function() GameTooltip:Hide() end)
        end
        ventas.checks[#ventas.checks + 1] = cb
        return cb
    end
    local function TextTip(title, body, note)
        return function(owner)
            GameTooltip:SetOwner(owner, "ANCHOR_TOP")
            GameTooltip:AddLine(ns.L(title), 1, 0.82, 0)
            GameTooltip:AddLine(ns.L(body), 1, 1, 1, true)
            if note then GameTooltip:AddLine(ns.L(note), 0.7, 0.7, 0.7, true) end
            GameTooltip:Show()
        end
    end
    local function Db(key) return function() return ns.db[key] end, function(on) ns.db[key] = on end end
    local function Ours(neutral) return function(owner) AHTip(owner, neutral, ns.L("Márcala para ver este precio al pasar el ratón por un objeto y lo que ganas con cada receta en la ventana de profesiones.")) end end
    OptHead("Precios en objetos y recetas")
    local get, set = Db("tipFaction")
    ventas.tipFaction = OptCheck(get, set, ns.FactionAHName, Ours(false))
    get, set = Db("tipNeutral")
    ventas.tipNeutral = OptCheck(get, set, function() return ns.L("Sub. neutral") end, Ours(true))
    if ns.AuctionatorTip() ~= nil then
        ventas.tipAuctionator = OptCheck(ns.AuctionatorTip, ns.SetAuctionatorTip, function() return "Auctionator" end,
            TextTip("Auctionator", "Enseña los precios de Auctionator al pasar el ratón y su coste y beneficio en las recetas.",
                "No dice de qué subasta son: puede ser la de tu bando o la neutral. Son las mismas opciones que en los ajustes de Auctionator."))
    end
    optY = optY + 8
    OptHead("Lista")
    ventas.groupCheck = OptCheck(function() return ns.char.ventasGroups == true end, function(on) ns.char.ventasGroups = on end,
        function() return ns.L("Grupos desplegables") end,
        TextTip("Grupos desplegables", "Separa la lista en grupos (Vender ya, Esperar, Guárdalo...) que se pliegan con un clic. Sin marcar, sale todo seguido en el mismo orden."))
    -- la lista, en su recuadro, con los títulos de las columnas
    local box = Inset(ventas)
    ventas.box = box
    box:SetPoint("TOPLEFT", 12, -BOX_TOP)
    ventas.heads = {}
    for _, c in ipairs({ { "Objeto", COL.name }, { "Llevas", COL.bags }, { "Ahora", COL.now },
        { "Normal", COL.normal }, { "Consejo", COL.advice } }) do
        local h = Text(box, 11, 1, 0.82, 0)
        h:SetPoint("TOPLEFT", 6 + c[2], -7)
        h.key = c[1]
        ventas.heads[#ventas.heads + 1] = h
    end
    ventas.rows = {}
    ventas.offset = 0
    ventas.empty = Text(box, 12, 0.7, 0.7, 0.7)
    ventas.empty:SetPoint("TOPLEFT", 12, -HEAD_H - 8)
    ventas.empty:SetWidth(VW - 48)
    -- desplazamiento: rueda del ratón sobre la lista y una barra fina a la derecha
    local sb = CreateFrame("Slider", nil, box)
    ventas.scroll = sb
    sb:SetWidth(10)
    if sb.SetOrientation then sb:SetOrientation("VERTICAL") end
    if sb.SetValueStep then sb:SetValueStep(1) end
    if sb.SetObeyStepOnDrag then sb:SetObeyStepOnDrag(true) end
    sb.track = sb:CreateTexture(nil, "BACKGROUND")
    sb.track:SetAllPoints()
    sb.track:SetColorTexture(1, 1, 1, 0.05)
    local thumb = sb:CreateTexture(nil, "OVERLAY")
    thumb:SetColorTexture(0.83, 0.63, 0.09, 0.8)
    thumb:SetSize(8, 28)
    if sb.SetThumbTexture then sb:SetThumbTexture(thumb) end
    sb:SetScript("OnValueChanged", function(self, v)
        if self.busy then return end
        local off = math.floor((v or 0) + 0.5)
        if off ~= ventas.offset then ventas.offset = off; PaintRows() end
    end)
    sb:Hide()
    ventas:EnableMouseWheel(true)
    ventas:SetScript("OnMouseWheel", function(_, delta)
        ventas.offset = (ventas.offset or 0) - delta * 3
        PaintRows()
    end)
    ventas.chart = BuildChart(ventas)
    ventas.foot = Text(ventas, 10, 0.6, 0.6, 0.6)
    ventas.foot:SetWidth(VW - 28)
    ventas.foot:SetJustifyV("BOTTOM")
    ventas.foot:SetPoint("BOTTOMLEFT", 14, 36)
    ventas.scan = Button(ventas, ns.L("Escanear subasta"), 140, 24)
    ventas.scan:SetPoint("BOTTOMRIGHT", -24, 6)
    ventas.scan:SetScript("OnClick", function()
        -- se escanea la subasta que tienes abierta: enseño su pestaña
        ventas.view, ventas.optsOpen = ns.AtNeutralAH() and "neutral" or "bando", false
        ns.StartScan()
        ns.RefreshVentas()
    end)
    if ventas.scan.SetMotionScriptsWhileDisabled then ventas.scan:SetMotionScriptsWhileDisabled(true) end
    ventas.scan:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine(ns.L("Escanear toda la subasta"), 1, 0.82, 0)
        GameTooltip:AddLine(ns.AtNeutralAH() and ns.L("Tarda unos segundos. Los precios de la subasta neutral van aparte y no se comparten.")
            or ns.L("Tarda unos segundos. Los precios se comparten con tus amigos y tu hermandad."), 1, 1, 1, true)
        if not ns.AHOpen() then GameTooltip:AddLine(ns.L("Abre la subasta para escanear."), 1, 0.5, 0.25, true) end
        GameTooltip:Show()
    end)
    ventas.scan:SetScript("OnLeave", function() GameTooltip:Hide() end)
    -- la esquina de abajo a la derecha estira la ventana hacia abajo (más filas a la vista)
    if ventas.SetResizable then
        ventas:SetResizable(true)
        if ventas.SetResizeBounds then
            ventas:SetResizeBounds(VW, VH_MIN, VW, VH_MAX)
        else
            if ventas.SetMinResize then ventas:SetMinResize(VW, VH_MIN) end
            if ventas.SetMaxResize then ventas:SetMaxResize(VW, VH_MAX) end
        end
        local grip = CreateFrame("Button", nil, ventas)
        ventas.grip = grip
        grip:SetSize(16, 16)
        grip:SetPoint("BOTTOMRIGHT", -3, 3)
        grip:SetFrameLevel(ventas:GetFrameLevel() + 20)
        grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
        grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
        grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
        grip:SetScript("OnMouseDown", function(_, button)
            if button == "LeftButton" and not InCombatLockdown() then ventas:StartSizing("BOTTOMRIGHT") end
        end)
        grip:SetScript("OnMouseUp", SaveSize)
        grip:SetScript("OnDoubleClick", function()
            ns.char.ventasH = nil
            ventas:SetHeight(VH)
            ns.RefreshVentas()
        end)
        grip:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_TOPLEFT")
            GameTooltip:AddLine(ns.L("Arrastra para cambiar el tamaño."), 1, 1, 1)
        end)
        grip:SetScript("OnLeave", function() GameTooltip:Hide() end)
        -- mientras se estira, las filas siguen al tamaño
        ventas:SetScript("OnSizeChanged", function() if ventas.list then PaintRows() end end)
    end
    Restore(ventas, "ventas", { "CENTER", UIParent, "CENTER", 280, 0 })
end

-- Texto de los botones mientras se escanea; sin %, si ya no se sabe cuánto falta
local function ScanLabel(pct, approx)
    return pct and (ns.L("Escaneando %s%d%%")):format(approx and "~" or "", pct) or ns.L("Escaneando...")
end

function ns.RefreshVentas()
    if not (ventas and ventas:IsShown()) then return end
    local neutral = ventas.view == "neutral"
    local market = ViewMarket()
    ventas.noScan = neutral and not next(market.cur)
    ventas.titleText:SetText(ns.L("¿Vendo o espero?"))
    ventas.tabs.bando:SetLabel(ns.FactionAHName())
    ventas.tabs.neutral:SetLabel(ns.L("Sub. neutral"))
    for key, tab in pairs(ventas.tabs) do tab:SetSelected(key == ventas.view and not ventas.optsOpen) end
    ventas.optsTab:SetLabel(ns.L("Opciones"))
    ventas.optsTab:SetSelected(ventas.optsOpen)
    ventas.opts:SetShown(ventas.optsOpen)
    ventas.box:SetShown(not ventas.optsOpen)
    ventas.chart:SetShown(not ventas.optsOpen)
    ventas.foot:SetShown(not ventas.optsOpen)
    for _, h in ipairs(ventas.optHeads) do h:SetText(ns.L(h.key)) end
    for _, cb in ipairs(ventas.checks) do cb:Update() end
    for _, h in ipairs(ventas.heads) do h:SetText(ns.L(h.key)) end
    local keep = {}
    for _, e in ipairs(ns.plan) do for id in pairs(e.keep or {}) do keep[id] = true end end
    -- encantadores: las piezas que conviene desencantar van aparte (Disenchant.lua). Ese consejo compara
    -- con los precios de tu bando: en la pestaña neutral no sale
    local de = {}
    for _, it in ipairs(not neutral and ns.DEBagItems and ns.DEBagItems() or {}) do
        if it.id then
            local d = de[it.id]
            if not d then d = { n = 0, check = it.check }; de[it.id] = d end
            d.n = d.n + 1
            if it.check.code == "de" then d.check = it.check end
        end
    end
    local list, total, anyDE = {}, 0, false
    for id, n in pairs(ventas.noScan and {} or ns.SellableBagItems()) do
        local v = ns.SellValue(id, market)
        local d = de[id]
        if v and v > 0 and not (d and d.check.code == "de") then
            local info = ns.Advice(id, market)
            list[#list + 1] = { id = id, n = n, info = info, v = v * n, keep = keep[id], deText = d and d.check.detail }
            if not keep[id] and (info.code == "sell" or info.code == "ok") then total = total + v * n end
        end
    end
    for id, d in pairs(de) do
        local c = d.check
        if c.code == "de" then
            anyDE = true
            list[#list + 1] = { id = id, n = d.n, v = c.de * d.n, deText = c.detail,
                info = { code = "de", label = c.label, color = c.color, current = c.de, normal = c.sell,
                    detail = ns.L("vale más desencantarlo que venderlo"), approx = true } }
        end
    end
    table.sort(list, function(a, b)
        if (a.keep or false) ~= (b.keep or false) then return not a.keep end
        local oa, ob = ORDER[a.info.code] or 9, ORDER[b.info.code] or 9
        if oa ~= ob then return oa < ob end
        return a.v > b.v
    end)
    ventas.list = list
    ventas.lines = {}
    local lastGroup
    local grouped = ns.char.ventasGroups == true
    local fold, count = grouped and ns.char.ventasFold or {}, {}
    local function GroupOf(e) return e.keep and "Guárdalo" or GROUP[e.info.code] or "Sin historial" end
    for _, e in ipairs(list) do local g = GroupOf(e); count[g] = (count[g] or 0) + 1 end
    for _, e in ipairs(list) do
        local group = GroupOf(e)
        if grouped and group ~= lastGroup then
            lastGroup = group
            ventas.lines[#ventas.lines + 1] = { group = group,
                header = ("|TInterface\\Buttons\\UI-%sButton-Up:14:14|t %s |cff999999(%d)|r"):format(fold[group] and "Plus" or "Minus", ns.L(group), count[group]) }
        end
        if not fold[group] then ventas.lines[#ventas.lines + 1] = e end
    end
    -- el objeto de la gráfica: el que pinchaste o, si ya no lo llevas, el primero
    local chosen, anyOld = nil, false
    for _, e in ipairs(list) do
        if e.id == ventas.selected then chosen = e end
        if e.info.old and not e.keep then anyOld = true end
    end
    chosen = chosen or list[1]
    ventas.selected = chosen and chosen.id
    -- abajo: notas y botón; encima, la gráfica; lo que queda de alto, para la lista
    local notes = {}
    if anyOld then notes[#notes + 1] = ns.L("|cffcccccc*|r precio de hace más de 3 días: escanea antes de vender.") end
    if anyDE then notes[#notes + 1] = ns.L("|cffc080ffDESENCANTA|r: «Ahora» es lo que da al desencantar; «Normal», al venderlo.") end
    ventas.foot:SetText(table.concat(notes, "\n"))
    local low = 36 + (#notes > 0 and (ventas.foot:GetStringHeight() or 12) + 4 or 0)
    ventas.chart:ClearAllPoints()
    ventas.chart:SetPoint("BOTTOMLEFT", 12, low)
    ventas.bottomH = low + CHART_H
    ventas.box:ClearAllPoints()
    ventas.box:SetPoint("TOPLEFT", 12, -BOX_TOP)
    ventas.box:SetPoint("BOTTOMRIGHT", -12, ventas.bottomH + 6)
    PaintRows()
    PaintChart(ventas.chart, chosen)
    -- arriba, solo el último escaneo completo: así sabes lo al día que está la lista
    local last, who = ns.LastCompleteScan(market)
    who = who == "yo" and ns.L("tuyo") or who
    ventas.sub:SetText(last and ((ns.L("último escaneo completo %s")):format(ns.Ago(last)) .. (who and (" (" .. tostring(who) .. ")") or ""))
        or ns.L("aún sin escaneo completo"))
    -- el botón de escanear, gris si la subasta no está abierta o ya se está escaneando
    local pct, approx, rows = ns.ScanProgress()
    local open = ns.AHOpen() and not ventas.ahClosed
    if rows then
        if neutral == ns.AtNeutralAH() then
            ventas.sub:SetText(pct and (ns.L("|cffffd100escaneando %s%d%%|r · no cierres la subasta")):format(approx and "~" or "", pct)
                or (ns.L("|cffffd100escaneando: %d leídos|r · no cierres la subasta")):format(rows))
        end
        ventas.scan:SetText(ScanLabel(pct, approx))
        ventas.scan:Disable()
    else
        ventas.scan:SetText(ns.L("Escanear subasta"))
        if open then ventas.scan:Enable() else ventas.scan:Disable() end
    end
end

function ns.ToggleVentas()
    if not ventas then BuildVentas() end
    -- al abrirla, la pestaña de la subasta que tienes delante (lejos de una, la de tu bando)
    if not ventas:IsShown() then ventas.view, ventas.offset, ventas.optsOpen = ns.AtNeutralAH() and "neutral" or "bando", 0, false end
    ventas:SetShown(not ventas:IsShown())
    ns.RefreshVentas()
end

---------------------------------------------------------------------------
-- En la subasta: botón del Plan de Oficios que abre ¿Vendo o espero?
---------------------------------------------------------------------------
local scanButton
local AH_LABEL = "|T" .. COIN .. ":16:16:0:0:64:64:5:59:5:59|t "
function ns.OnAuctionShow()
    local ah = rawget(_G, "AuctionHouseFrame") or rawget(_G, "AuctionFrame")
    if ah and not scanButton then
        scanButton = Button(ah, AH_LABEL .. ns.L("¿Vendo o espero?"), 160, 24)
        scanButton:SetPoint("BOTTOMRIGHT", ah, "TOPRIGHT", -24, 2)
        scanButton:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:AddDoubleLine("|T" .. COIN .. ":16:16:0:0:64:64:5:59:5:59|t " .. ns.L("¿Vendo o espero?"), ns.L("Plan de Oficios"), 1, 0.82, 0, 0.6, 0.6, 0.6)
            GameTooltip:AddLine(ns.L("Qué vender ya y qué guardar de tus bolsas, con la gráfica de precios."), 1, 1, 1, true)
            GameTooltip:AddLine((ns.L("Precios de %s")):format(ns.Ago((ns.LastScan(ns.HereMarket())))), 0.6, 0.6, 0.6)
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine("|cffffd100" .. ns.L("Clic") .. "|r: " .. ns.L("abre o cierra la ventana"), 1, 1, 1)
            GameTooltip:AddLine("|cffffd100" .. ns.L("Mayús+clic") .. "|r: " .. ns.L("escanea la subasta"), 1, 1, 1)
            GameTooltip:Show()
        end)
        scanButton:SetScript("OnLeave", function() GameTooltip:Hide() end)
        scanButton:SetScript("OnClick", function()
            if IsShiftKeyDown() then ns.StartScan() else ns.ToggleVentas() end
        end)
    end
    if not ventas then BuildVentas() end
    ventas.ahClosed = nil
    ventas.view, ventas.offset, ventas.optsOpen = ns.AtNeutralAH() and "neutral" or "bando", 0, false
    if ah and not ns.char.pos.ventas then
        ventas:ClearAllPoints()
        ventas:SetPoint("TOPLEFT", ah, "TOPRIGHT", 8, 0)
    end
    for id in pairs(ns.SellableBagItems()) do
        if ns.SellValue(id) and ns.Price(id) then ventas:Show(); break end
    end
    ns.RefreshVentas()
end

-- Mientras se escanea: el % en el botón de la subasta y en ¿Vendo o espero?
function ns.OnScanProgress()
    local pct, approx, rows = ns.ScanProgress()
    if scanButton then
        if rows then
            scanButton:SetText(AH_LABEL .. ScanLabel(pct, approx))
        else
            scanButton:SetText(AH_LABEL .. ns.L("¿Vendo o espero?"))
        end
    end
    if ventas and ventas:IsShown() then ns.RefreshVentas() end
end

-- Al cerrar la subasta: la ventana se cierra si no la has movido; si sigue abierta, el botón de escanear pasa a gris
function ns.OnAuctionClosed()
    if not ventas then return end
    ventas.ahClosed = true
    if not ns.char.pos.ventas then ventas:Hide() else ns.RefreshVentas() end
end

---------------------------------------------------------------------------
-- Bienvenida y sustituir los addons anteriores
---------------------------------------------------------------------------
-- Tutorial: unas páginas que explican el addon. Sale la primera vez (y cada vez que entras hasta que
-- marcas "No volver a mostrar"). En un personaje nuevo, aunque esté marcado, sale la última página para
-- elegir objetivo y zonas. /oficios tutorial lo abre cuando quieras.
local PAGES = {
    { title = "Bienvenido a Plan de Oficios", body = "Te dice en cada momento qué hacer con tus profesiones: dónde recoger, qué bichos despellejar, qué fabricar y qué vender.\n\nDetecta solo las profesiones de cada personaje. Las de este: %s.\n\nTodo se maneja desde el recuadro y el mapa. Pulsa Siguiente (es un minuto).", img = "overview" },
    { title = "El recuadro", body = "Una línea por profesión y otra para el oro.\n|cffffd100Clic|r: hace lo que toca (flecha al siguiente nodo o zona, o abre la profesión con la receta elegida). |cffffd100Ratón encima|r: el detalle. |cffffd100Tuerca|r de la cabecera: las opciones.\n|cffffd100Mayús+clic|r en una profesión que fabrica: busca en el mapa lo que te falta. Arrastra la cabecera para moverlo; el destello cambia de layer.", img = "tracker" },
    { title = "Objetivo y zonas", body = "|cffffd100Objetivo|r: |cff80ff80subir la profesión|r (lo más rápido y barato) o |cffffd100ganar oro|r (lo que más dinero deja).\n|cffffd100Zonas|r (para recoger y despellejar): |cff80c0ffseguro|r, lo mejor en zonas de tu nivel de personaje, o |cffff9040maximizado|r, lo mejor para tu nivel de profesión aunque la zona sea de más nivel (te avisa del peligro).\nSe cambian en la cabecera del recuadro o en las opciones.", img = "modes" },
    { title = "Profesiones que fabrican", body = "Alquimia, Sastrería, Herrería, Encantamiento, Ingeniería, Cocina...: la primera vez haz |cffffd100clic|r en su línea. Se abre la ventana de la profesión y leo tus recetas (te aviso en el chat). Vuelve a abrirla cuando aprendas recetas nuevas.\nDesde entonces la línea te dice qué receta hacer (la que más puntos da por menos dinero, o la que más oro deja). Con el ratón encima: cuánto cuesta, qué te falta y de dónde sale. Clic: abre la profesión con esa receta elegida. |cffffd100Mayús+clic|r: busca en el mapa lo que te falta.", img = "craft" },
    { title = "Mapa: nodos y ruta", body = "Hierbas y menas en el mapa y el minimapa: en color las que puedes recoger. Los |cffff9933puntos posibles|r (más tenues) vienen de la base clásica y pasan a reales cuando alguien recoge allí.\nLa línea amarilla es la vuelta más corta por lo que te interesa. Pasa el ratón por un nodo para ver qué es y qué nivel pide. Filtros: el botón de la caballa en el mapa y en el borde del minimapa (todo, solo lo descubierto, solo lo que puedes recoger...).", img = "map" },
    { title = "Desuello", body = "Con Desuello, el plan te dice de qué nivel son los bichos que te convienen y en qué zona hay más.\nUna |cffffd100huella|r marca dónde salen en grupo (más grande, más bichos). Con el ratón ves el bicho, su nivel, cuántos hay y el Desuello que pide.\nClic en la línea de Desuello del recuadro: flecha al mejor sitio.", img = "skin" },
    { title = "Buscador en el mapa", body = "Arriba a la derecha del mapa grande hay un |cffffd100buscador|r. Escribe una hierba, mena, cuero, tela (paño de lana), material de encantamiento (polvo extraño), \"verdes 25\" o un bicho (sin acentos vale) y elige uno de la lista.\nTe dice en qué zonas hay (clic en una para verla), lo remarca con brillo en el mapa y el minimapa y te pone la flecha al más cercano. Se quita con la X.\nTambién en el chat: /oficios buscar flor de paz.", img = "search" },
    { title = "Subasta y precios", body = "Trae precios de partida para aconsejar desde el primer día.\nAl abrir la subasta sale |cffffd100¿Vendo o espero?|r con lo que llevas en las bolsas y la gráfica de precios de 2 semanas. Pulsa |cffffd100Escanear subasta|r (o usa Auctionator): los consejos mejoran con cada escaneo.", img = "auction" },
    { title = "Hermandad, amigos y layer", body = "Lo que escaneas y recoges se comparte solo con tu hermandad y tus amigos que tengan el addon, y lo suyo te llega a ti, aunque no estéis conectados a la vez.\nEl botón del |cffffd100destello|r pide cambiar de layer (para que vuelvan a salir los nodos): a tus compañeros de la zona les sale una línea para invitarte con un clic.", img = "layer" },
    { title = "Elige cómo empezar", body = "Elige el objetivo y las zonas para este personaje. Lo puedes cambiar cuando quieras.\n\nLo primero: abre una vez la ventana de cada profesión que fabrica (para que lea tus recetas) y escanea la subasta hoy. /oficios tutorial vuelve a abrir esta guía.", choose = true },
}

local tutorial
local function BuildTutorial()
    local f = Panel("KbOficiosTutorial", 480, 500)
    f:SetFrameStrata("DIALOG")
    f:SetPoint("CENTER", 0, 80)
    Movable(f, "tutorial")
    f:Hide()
    tinsert(UISpecialFrames, "KbOficiosTutorial")
    f.title = Text(f, 16, 1, 0.82, 0)
    f.title:SetPoint("TOPLEFT", 16, -14)
    f.page = Text(f, 11, 0.6, 0.6, 0.6)
    f.page:SetPoint("TOPRIGHT", -34, -16)
    f.page:SetJustifyH("RIGHT")
    local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", -2, -2)
    close:SetScript("OnClick", function() f:Hide() end)
    -- ilustración de la página (Media\tut_<página>_<idioma>.tga, 512x256 dibujada a 448x224)
    f.img = f:CreateTexture(nil, "ARTWORK")
    f.img:SetSize(448, 224)
    f.img:SetPoint("TOPLEFT", 16, -40)
    f.imgBorder = CreateFrame("Frame", nil, f, BackdropTemplateMixin and "BackdropTemplate" or nil)
    f.imgBorder:SetPoint("TOPLEFT", f.img, -2, 2)
    f.imgBorder:SetPoint("BOTTOMRIGHT", f.img, 2, -2)
    if f.imgBorder.SetBackdrop then
        f.imgBorder:SetBackdrop({ edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 10 })
        f.imgBorder:SetBackdropBorderColor(0.6, 0.5, 0.2, 0.9)
    end
    f.body = Text(f, 12)
    f.body:SetWidth(448)
    f.body:SetSpacing(2)

    -- elección de objetivo y zonas (última página)
    f.choice = CreateFrame("Frame", nil, f)
    f.choice:SetPoint("TOPLEFT", 16, -120)
    f.choice:SetSize(448, 130)
    local function Row(y, label)
        local t = Text(f.choice, 12, 1, 0.82, 0)
        t:SetPoint("TOPLEFT", 0, y)
        t:SetText(ns.L(label))
        return t
    end
    Row(-4, "Objetivo")
    f.bGold = {}
    f.bGold.subir = Button(f.choice, "", 210, 24)
    f.bGold.subir:SetPoint("TOPLEFT", 0, -22)
    f.bGold.oro = Button(f.choice, "", 210, 24)
    f.bGold.oro:SetPoint("LEFT", f.bGold.subir, "RIGHT", 8, 0)
    Row(-56, "Zonas")
    f.bZone = {}
    f.bZone.seguro = Button(f.choice, "", 210, 24)
    f.bZone.seguro:SetPoint("TOPLEFT", 0, -74)
    f.bZone.max = Button(f.choice, "", 210, 24)
    f.bZone.max:SetPoint("LEFT", f.bZone.seguro, "RIGHT", 8, 0)
    f.goal = Button(f.choice, ns.L("Objetivo de oro (opcional)..."), 210, 22)
    f.goal:SetPoint("TOPLEFT", 0, -106)
    f.goal:SetScript("OnClick", function() ns.AskGoal() end)
    function f:PaintChoice()
        local function Label(b, text, on) b:SetText((on and "|cff40ff40» " or "") .. ns.L(text) .. (on and " «|r" or "")) end
        Label(self.bGold.subir, "Subir la profesión", ns.char.mode ~= "oro")
        Label(self.bGold.oro, "Ganar oro", ns.char.mode == "oro")
        Label(self.bZone.seguro, "Seguro (mi nivel)", ns.ZoneMode() ~= "max")
        Label(self.bZone.max, "Maximizado (profesión)", ns.ZoneMode() == "max")
    end
    for m, b in pairs(f.bGold) do b:SetScript("OnClick", function() SetMode(m, true); f:PaintChoice() end) end
    for z, b in pairs(f.bZone) do b:SetScript("OnClick", function() SetZoneMode(z, true); f:PaintChoice() end) end

    -- pie: no volver a mostrar, anterior, siguiente
    f.never = CreateFrame("CheckButton", nil, f, "UICheckButtonTemplate")
    f.never:SetSize(24, 24)
    f.never:SetPoint("BOTTOMLEFT", 12, 10)
    f.never:SetScript("OnClick", function(b) ns.db.tutorialHide = b:GetChecked() and true or nil end)
    local nl = Text(f, 11, 0.85, 0.85, 0.85)
    nl:SetPoint("LEFT", f.never, "RIGHT", 2, 0)
    nl:SetJustifyV("MIDDLE")
    nl:SetText(ns.L("No volver a mostrar"))
    f.next = Button(f, "", 100, 22)
    f.next:SetPoint("BOTTOMRIGHT", -14, 12)
    f.prev = Button(f, ns.L("Anterior"), 100, 22)
    f.prev:SetPoint("RIGHT", f.next, "LEFT", -6, 0)
    f.prev:SetScript("OnClick", function() f:Open(f.index - 1) end)
    f.next:SetScript("OnClick", function()
        if f.index < #PAGES then f:Open(f.index + 1)
        else
            ns.char.welcomed = true
            f:Hide()
            ns.Print(ns.L("listo. Clic en una línea del recuadro para actuar; las opciones, en la tuerca. /oficios tutorial vuelve a abrir esta guía."))
        end
    end)
    f:SetScript("OnHide", function()
        -- cerrarlo también cuenta como elegido (con lo que esté marcado)
        if ns.char then ns.char.welcomed = true end
    end)

    function f:Open(i)
        i = math.max(1, math.min(#PAGES, i or 1))
        self.index = i
        local pg = PAGES[i]
        self.title:SetText(ns.L(pg.title))
        self.page:SetText(("%d / %d"):format(i, #PAGES))
        local body = ns.L(pg.body)
        if i == 1 then
            local names = {}
            for line in pairs(ns.profs or {}) do names[#names + 1] = ns.ProfName(line) end
            table.sort(names)
            body = body:format(#names > 0 and table.concat(names, ", ") or ns.L("ninguna todavía (aprende una con un instructor)"))
        end
        self.body:SetText(body)
        self.body:ClearAllPoints()
        if pg.img then
            self.img:SetTexture(("Interface\\AddOns\\Kaballaddon_Oficios\\Media\\tut_%s_%s"):format(pg.img, ns.lang == "es" and "es" or "en"))
            self.img:Show()
            self.imgBorder:Show()
            self.body:SetPoint("TOPLEFT", 16, -276)
        else
            self.img:Hide()
            self.imgBorder:Hide()
            self.body:SetPoint("TOPLEFT", 16, -42)
        end
        self.choice:SetShown(pg.choose and true or false)
        if pg.choose then self:PaintChoice() end
        self.prev:SetShown(i > 1)
        self.next:SetText(i < #PAGES and ns.L("Siguiente") or ns.L("Empezar"))
        self.never:SetChecked(ns.db.tutorialHide and true or false)
        self:Show()
    end
    return f
end

function ns.ShowTutorial(page)
    tutorial = tutorial or BuildTutorial()
    tutorial:Open(page or 1)
end
ns.TUTORIAL_PAGES = #PAGES

local function Welcome()
    if not ns.db.tutorialHide then
        ns.ShowTutorial(1)
    elseif not ns.char.welcomed then
        ns.ShowTutorial(#PAGES)
    end
end

local function OfferReplace()
    if ns.char.keepOld then return end
    local loaded = (C_AddOns and C_AddOns.IsAddOnLoaded) or IsAddOnLoaded
    if not loaded then return end
    local old = {}
    for _, name in ipairs({ "PlanDeOro", "PlanDeForja" }) do
        local ok, is = pcall(loaded, name)
        if ok and is then old[#old + 1] = name end
    end
    if #old == 0 then return end
    local labels = { PlanDeOro = "Plan de Oro", PlanDeForja = "Plan de Forja" }
    local shown = {}
    for _, n in ipairs(old) do shown[#shown + 1] = labels[n] end
    local f = Dialog("KbOficiosReplaceDialog", 110)
    f.text:SetText((ns.L("Plan de Oficios sustituye a %s (ya he traído su historial de precios). ¿Lo desactivo? Se recargará la interfaz.")):format(table.concat(shown, " y ")))
    f.ok:SetText(ns.L("Sí"))
    f.cancel:SetText(ns.L("No"))
    f.onCancel = function() ns.char.keepOld = true end
    f.ok:SetScript("OnClick", function()
        for _, name in ipairs(old) do
            if C_AddOns and C_AddOns.DisableAddOn then pcall(C_AddOns.DisableAddOn, name)
            elseif DisableAddOn then pcall(DisableAddOn, name) end
        end
        ReloadUI()
    end)
    f:Show()
end

---------------------------------------------------------------------------
-- Informe (para quien te pasó el addon, si algo falla)
---------------------------------------------------------------------------
local function Report()
    ns.Print((ns.L("versión %s · modo %s · bando %s · idioma %s")):format(ns.VERSION, ns.ModeText(), ns.Faction(), ns.lang))
    local profs = {}
    for line, p in pairs(ns.profs) do
        local book = ns.char.recipes[line]
        local n = 0
        for _ in pairs(book or {}) do n = n + 1 end
        profs[#profs + 1] = (ns.L("%s %d/%d (%d recetas)")):format(ns.ProfName(line), p.rank, p.max, n)
    end
    ns.Print(ns.L("profesiones: ") .. (#profs > 0 and table.concat(profs, ", ") or ns.L("ninguna")))
    if ns.unknownProf then ns.Print(ns.L("ventana de profesión sin reconocer: ") .. ns.unknownProf) end
    local m = ns.Market()
    local prices = 0
    for _ in pairs(m.cur) do prices = prices + 1 end
    local last, who = ns.LastScan()
    ns.Print((ns.L("precios: %d · último escaneo %s (%s) · escaneos guardados %d")):format(prices, ns.Ago(last), who == "yo" and ns.L("tuyo") or tostring(who), #m.scans))
    local nodes, maps = 0, 0
    for map in pairs(ns.db.nodes) do maps = maps + 1; nodes = nodes + ns.NodeCount(map) end
    local c = ns.NodeOrigins()
    ns.Print((ns.L("nodos tuyos: %d · de compañeros: %d (de %d recolectores) · de partida: %d")):format(c.mine, c.others, c.gatherers, c.seed))
    ns.Print((ns.L("puntos posibles de la base clásica: %d (%s)")):format(c.classic, ns.classicState or "?"))
    ns.Print((ns.L("sitios de desuello: %d (%s)")):format(ns.skinCount or 0, ns.skinState or "?"))
    if ns.RateSummary then
        local zones, hours, peers = ns.RateSummary()
        ns.Print((ns.L("ritmo de recogida: %d zonas medidas, %.1f h tuyas · datos de %d compañeros")):format(zones, hours, peers))
    end
    ns.Print((ns.L("sitios de bichos con tela y verdes: %d (%s)")):format(ns.farmCount or 0, ns.farmState or "?"))
    if ns.CraftData then
        local d = ns.CraftData()
        local nr, nt = 0, #d.trainers
        for _, list in pairs(d.byLine) do nr = nr + #list end
        local r = ns.route
        ns.Print((ns.L("base de recetas: %d recetas, %d instructores · ruta: %d nodos, %d fuera · filtro: mapa %s, minimapa %s")):format(
            nr, nt, r and #r.order or 0, r and r.skipped or 0, ns.NodeView("map"), ns.NodeView("mini")))
    end
    -- recetas leídas de cada profesión que fabrica
    local parts = {}
    for line, p in pairs(ns.profs or {}) do
        local meta = ns.PROFS[line]
        if meta and meta.kind == "craft" then
            local book = ns.char.recipes[line]
            local n = 0
            for _ in pairs(book or {}) do n = n + 1 end
            local at = ns.char.recipesAt and ns.char.recipesAt[line]
            parts[#parts + 1] = n > 0 and ("%s %d (%s)"):format(ns.ProfName(line), n, at and ns.Ago(at) or "?")
                or ("%s: %s"):format(ns.ProfName(line), ns.L("aún no, abre su ventana"))
        end
    end
    if #parts > 0 then ns.Print(ns.L("recetas leídas: ") .. table.concat(parts, " · ")) end
    local here = ns.PlayerZone()
    if here then
        local nz = 0
        for _, n in pairs(ns.db.nodes[here] or {}) do if n.maybe then nz = nz + 1 end end
        ns.Print((ns.L("en esta zona (%s): %d puntos posibles · nodos dibujados en el mapa por encima de la capa %s")):format(
            ns.MapName(here), nz, tostring(ns.mapOverlayLevel or "?")))
    end
    ns.Print((ns.L("nodos: %d en %d mapas · ruta: %s · menú del minimapa: %s")):format(nodes, maps,
        ns.route and (ns.L("%d nodos en %s")):format(#ns.route.order, ns.MapName(ns.route.map)) or ns.L("ninguna"), ns.trackingHook))
    local peers, names = 0, {}
    for name in pairs(ns.Net.Peers()) do peers = peers + 1; names[#names + 1] = ns.Net.Short(name) end
    local s = ns.db.netStats
    ns.Print((ns.L("compartir: %s · compañeros %d · mensajes enviados %d, recibidos %d · cola %d")):format(
        ns.L(ns.db.share and "sí" or "no"), peers, s.sent or 0, s.recv or 0, ns.Net.QueueSize()))
    if #names > 0 then ns.Print((ns.L("compañeros con el addon: %s")):format(table.concat(names, ", "))) end
    ns.Print((ns.L("nodos recibidos: %d · enviados: %d")):format(s.nodesIn or 0, s.nodesOut or 0))
    ns.Print((ns.L("layer: Layer-Swap %s · anfitrión %s")):format(ns.L(ns.Layer.HasLayerSwap() and "sí" or "no"), ns.L(ns.db.layerHost and "sí" or "no")))
    if #ns.db.errors == 0 then
        ns.Print(ns.L("sin errores apuntados."))
    else
        for i = math.max(1, #ns.db.errors - 7), #ns.db.errors do
            local e = ns.db.errors[i]
            ns.Print(("|cffff6060error|r [%s] x%d %s: %s"):format(date("%d/%m %H:%M", e.t), e.n or 1, e.where, e.err))
        end
    end
end

---------------------------------------------------------------------------
-- Comandos
---------------------------------------------------------------------------
ns.Report = function() ns.Safe("informe", Report) end

-- Diagnóstico de distancias (/oficios distancia): qué devuelve el juego para tu posición y la del instructor
function ns.DistanceDiag()
    local function V(v)
        if v == nil then return "nil" end
        if ns.IsSecret(v) then return "secreto" end
        if type(v) == "number" then return ("%.1f"):format(v) end
        return tostring(v)
    end
    local map, zone = ns.PlayerMap(), ns.PlayerZone()
    local okU, a, b, c, inst = pcall(UnitPosition, "player")
    ns.Print(("mapa %s · zona %s · UnitPosition %s %s %s instancia %s"):format(V(map), V(zone), okU and V(a) or "error", V(b), V(c), V(inst)))
    local x, y = ns.PlayerXY(zone)
    ns.Print(("en la zona: %s, %s"):format(V(x and x * 100), V(y and y * 100)))
    if zone and x then
        local n, w, cont = ns.MapToWorld(zone, x, y)
        ns.Print(("mundo según el mapa de tu zona: %s, %s, continente %s"):format(V(n), V(w), V(cont)))
    end
    local seen = 0
    for line in pairs(ns.profs) do
        local pt = ns.TrainerPoint(line)
        if pt and seen < 3 then
            seen = seen + 1
            local n, w, cont = ns.MapToWorld(pt.map, pt.x / 100, pt.y / 100)
            ns.Print(("%s: mapa %s (%.0f, %.0f) → mundo %s, %s, continente %s · distancia %s"):format(ns.ProfName(line), V(pt.map),
                pt.x, pt.y, V(n), V(w), V(cont), V(ns.Distance(pt))))
        end
    end
end

if Kaballaddon and Kaballaddon.Intro then
    -- Con Kaballaddon, el tutorial completo de Oficios se abre desde el de Kaballaddon (o su página).
    -- Al entrar solo sale, en un personaje nuevo, la última página para elegir objetivo y zonas.
    Kaballaddon.Intro(30, function()
        if ns.oldRunning or not (ns.db and ns.char) then return nil end
        if ns.char.welcomed then return nil end
        ns.ShowTutorial(#PAGES)
        local f = _G.KbOficiosTutorial
        return f and f:IsShown() and f or nil
    end)
end

SLASH_KBOFICIOS1 = "/oficios"
SLASH_KBOFICIOS2 = "/po"
SlashCmdList.KBOFICIOS = function(msg)
    if not ns.char then return end
    msg = (msg or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
    local cmd, arg = msg:match("^(%S*)%s*(.-)$")
    -- los mismos comandos en inglés
    local ALIAS = { mode = "modo", gold = "oro", level = "subir", route = "ruta", nodes = "nodos", scan = "escanear",
        prices = "precios", sell = "precios", goal = "objetivo", tracker = "seguidor", share = "compartir",
        report = "informe", reload = "recargar", help = "ayuda", language = "idioma", lang = "idioma",
        safe = "seguro", maximized = "max", maximizado = "max", maximo = "max", ["máximo"] = "max", zones = "zonas",
        guide = "tutorial", guia = "tutorial", ["guía"] = "tutorial", search = "buscar", find = "buscar" }
    cmd = ALIAS[cmd] or cmd
    if cmd == "modo" and (arg == "gold" or arg == "level") then arg = arg == "gold" and "oro" or "subir" end
    if cmd == "idioma" then
        local choice = (arg == "es" or arg == "español" or arg == "spanish") and "es"
            or ((arg == "en" or arg == "inglés" or arg == "english") and "en") or "auto"
        ns.SetLanguage(choice)
        ns.Print((ns.L("idioma: %s.")):format(choice == "auto" and (ns.lang .. " (auto)") or choice))
        -- con Kaballaddon cambia en todos los módulos sin recargar; sin él, hay que recargar
        if not (Kaballaddon and Kaballaddon.SetLanguage) then ReloadUI() end
        return
    end
    if cmd == "modo" then
        if arg == "oro" or arg == "dinero" then SetMode("oro") elseif arg == "subir" then SetMode("subir")
        else SetMode(ns.char.mode == "oro" and "subir" or "oro") end
    elseif cmd == "oro" then SetMode("oro")
    elseif cmd == "subir" then SetMode("subir")
    elseif cmd == "seguro" then SetZoneMode("seguro")
    elseif cmd == "max" then SetZoneMode("max")
    elseif cmd == "zonas" then SetZoneMode(ns.ZoneMode() == "max" and "seguro" or "max")
    elseif cmd == "tutorial" then ns.ShowTutorial(1)
    elseif cmd == "buscar" then ns.SearchCommand(arg)
    elseif cmd == "ruta" then ns.ToggleSetting("routeMap"); ns.char.routeMini = ns.char.routeMap; ns.RequestMapRedraw()
        ns.Print(ns.char.routeMap and ns.L("ruta activada.") or ns.L("ruta desactivada."))
    elseif cmd == "nodos" then ns.ToggleSetting("showNodes"); ns.Print(ns.char.showNodes and ns.L("nodos visibles.") or ns.L("nodos ocultos."))
    elseif cmd == "layer" or cmd == "capa" then ns.LayerFromMenu()
    elseif cmd == "escanear" then ns.StartScan()
    elseif cmd == "precios" or cmd == "vender" then ns.ToggleVentas()
    elseif cmd == "objetivo" then
        if arg ~= "" then SetGoal(arg) else ns.AskGoal() end
    elseif cmd == "seguidor" or cmd == "recuadro" then ns.ToggleTracker()
    elseif cmd == "compartir" then ns.db.share = not ns.db.share; ns.Print(ns.db.share and ns.L("compartes precios y nodos.") or ns.L("ya no compartes nada."))
    elseif cmd == "informe" then ns.Safe("informe", Report)
    elseif cmd == "distancia" then ns.Safe("distancia", ns.DistanceDiag)
    elseif cmd == "recargar" then ReloadUI()
    elseif cmd == "ayuda" then
        ns.Print(ns.L("/oficios (el plan) · subir|oro · seguro|max · buscar flor de paz · ruta · nodos · layer · escanear · precios · objetivo 250 · seguidor · compartir · tutorial · informe"))
    else
        ns.ToggleJournal()
    end
    ns.RequestRefresh(0)
end

---------------------------------------------------------------------------
-- Repintar y arrancar
---------------------------------------------------------------------------
-- Al cambiar el idioma en Kaballaddon: los títulos que solo se ponen al crear las ventanas
function ns.OnLanguageChanged()
    if journal and journal.titleText then journal.titleText:SetText(ns.L("Plan de Oficios")) end
    if ventas and ventas.titleText then ventas.titleText:SetText(ns.L("¿Vendo o espero?")) end
    if scanButton then scanButton:SetText(AH_LABEL .. ns.L("¿Vendo o espero?")) end
    if ns.RefreshVentas then ns.RefreshVentas() end
end

function ns.Refresh()
    ns.planAt = GetTime()
    ns.BuildPlan()
    ns.Safe("recuadro", PaintTracker)
    ns.Safe("diario", PaintJournal)
end

ns.On("PLAYER_LOGIN", function()
    ns.loginAt = GetTime()
    ns.InitDB()
    ns.Market()
    ns.ScanProfessions()
    ns.Safe("importar", ns.ImportOld)
    ns.Safe("red", ns.Net.Init)
    ns.Safe("nodos", ns.InitNodes)
    ns.Safe("recuadro", BuildTracker)
    ns.Safe("minimapa", ns.BuildMinimapButton)
    ns.Print((ns.L("v%s cargado. /oficios abre el plan; el engranaje del recuadro, las opciones.")):format(ns.VERSION))
    ns.After(2, function()
        ns.ScanProfessions()
        ns.Refresh()
        -- con Kaballaddon, el tutorial de Oficios sale en su turno (después del de Kaballaddon y las novedades)
        if not (Kaballaddon and Kaballaddon.Intro) then ns.Safe("bienvenida", Welcome) end
        ns.Safe("sustituir", OfferReplace)
    end)
    if C_Timer and C_Timer.NewTicker then
        -- El plan entero (zonas, nodos, cientos de recetas) se rehacía cada 3 s, también en combate y con
        -- todo cerrado. Ahora solo si se ve el recuadro o el diario, fuera de combate y como mucho cada
        -- 9 s: lo que cambia de verdad (bolsas, dinero, zona, botín, profesiones) ya lo rehace al momento.
        C_Timer.NewTicker(3, function()
            if InCombatLockdown() then return end
            if not ((tracker and tracker:IsShown()) or (journal and journal:IsShown())) then return end
            if GetTime() - (ns.planAt or 0) < 9 then return end
            ns.Safe("refresco", ns.Refresh)
        end)
    end
end)

for _, e in ipairs({ "PLAYER_MONEY", "BAG_UPDATE_DELAYED", "ZONE_CHANGED_NEW_AREA", "LOOT_CLOSED", "PLAYER_REGEN_ENABLED" }) do
    ns.On(e, function() ns.RequestRefresh(0.5) end)
end
ns.On("BAG_UPDATE_DELAYED", function() if ns.RefreshVentas then ns.RefreshVentas() end end)
