-- Kaballaddon: lo que se ve.
--   * Botón en el minimapa (la caballa): clic abre la ventana, clic derecho los módulos, arrastrar lo mueve.
--     Lleva una "!" cuando hay novedades sin ver o una versión nueva por ahí.
--   * Ventana con una barra a la izquierda:
--       Módulos     una página de inicio por módulo (Plan de Oficios, Plan de Encargos...) con
--                   sus accesos directos: diario, objetivos, tutorial...
--       Kaballaddon Novedades, Versiones y Opciones
--   * Al entrar con una versión nueva de algo, salen solas sus novedades (se puede quitar).
--   * Las ventanas grandes nunca se pisan: al abrir una se cierran las demás (K.RegisterWindow).
local ADDON, K = ...
local L = function(s) return K.L(s) end

local GOLD = "d4a017"
local TAGS = {
    N = { "33ff99", "Nuevo" },
    M = { "66ccff", "Mejora" },
    A = { "ff9933", "Arreglo" },
}

local function Pick(pair)
    if type(pair) ~= "table" then return pair end
    return (K.lang == "es") and pair[1] or (pair[2] or pair[1])
end
K.Pick = Pick

---------------------------------------------------------------------------
-- Novedades: qué falta por ver
---------------------------------------------------------------------------
-- Las entradas de un módulo que son nuevas para ti
local function PendingEntries(m)
    local log = m.changelog
    if type(log) ~= "table" or #log == 0 or not m.version then return nil end
    local seen = K.db.seen[m.key]
    if not seen then
        -- primera vez con este módulo: solo la versión actual
        for _, e in ipairs(log) do
            if K.CompareVersions(e.v, m.version) <= 0 then return { e } end
        end
        return nil
    end
    if K.CompareVersions(m.version, seen) <= 0 then return nil end
    local out = {}
    for _, e in ipairs(log) do
        if K.CompareVersions(e.v, seen) > 0 and K.CompareVersions(e.v, m.version) <= 0 then out[#out + 1] = e end
    end
    return #out > 0 and out or nil
end

function K.PendingNews()
    local out = {}
    for _, m in ipairs(K.Modules()) do
        local list = PendingEntries(m)
        if list then out[#out + 1] = { m = m, entries = list } end
    end
    return out
end

function K.MarkNewsSeen()
    for _, m in ipairs(K.Modules()) do
        if m.version then K.db.seen[m.key] = m.version end
    end
    if K.UpdateBadge then K.UpdateBadge() end
end

-- Un módulo tiene novedades sin ver (su botón de la barra lleva un puntito verde)
function K.HasNews(key)
    local m = K.Module(key)
    return m ~= nil and PendingEntries(m) ~= nil
end

-- Sus novedades se dan por vistas (al salir de su página)
function K.MarkModuleSeen(key)
    local m = K.Module(key)
    if m and m.version then K.db.seen[m.key] = m.version end
    if K.UpdateBadge then K.UpdateBadge() end
end

local function EntryText(m, e, lines, isNew)
    local date = e.d and (" · " .. e.d:gsub("^(%d+)%-(%d+)%-(%d+)$", "%3/%2/%1")) or ""
    lines[#lines + 1] = K.Color(GOLD, (L("versión %s")):format(e.v) .. date)
    for _, it in ipairs(e.items or {}) do
        local tag = TAGS[it[1]] or TAGS.N
        local text = (K.lang == "es" or not it[3]) and it[2] or it[3]
        lines[#lines + 1] = "  " .. K.Color(tag[1], L(tag[2])) .. "  " .. text
    end
    lines[#lines + 1] = " "
end

-- La página de Novedades: lo nuevo desde la última vez (o, si estás al día, lo último de cada módulo).
-- El historial de cada módulo está en su propia página; el del núcleo, al final de esta.
local function NewsText()
    local lines = {}
    local pending = K.PendingNews()
    if #pending > 0 then
        for _, p in ipairs(pending) do
            lines[#lines + 1] = K.Color("ffffff", p.m.title)
            for _, e in ipairs(p.entries) do EntryText(p.m, e, lines, true) end
        end
    else
        lines[#lines + 1] = K.Color("aaaaaa", L("Estás al día. Lo último de cada módulo:"))
        lines[#lines + 1] = " "
        for _, m in ipairs(K.Modules()) do
            local e = m.changelog and m.changelog[1]
            if e and not m.core then
                lines[#lines + 1] = K.Color("ffffff", m.title)
                EntryText(m, e, lines)
            end
        end
    end
    lines[#lines + 1] = K.Color("aaaaaa", L("El historial completo de cada módulo está en su página (botones de la izquierda)."))
    local core = K.Module("kaballaddon")
    if #pending == 0 and core and core.changelog and #core.changelog > 1 then
        lines[#lines + 1] = " "
        lines[#lines + 1] = K.Color("ffffff", L("Historial de Kaballaddon"))
        for _, e in ipairs(core.changelog) do EntryText(core, e, lines) end
    end
    return table.concat(lines, "\n")
end

-- Historial de un módulo para su página, con [Nuevo] en lo que aún no has visto
local function ModuleLogText(m, fresh)
    local pend = fresh or {}
    if not fresh then
        for _, e in ipairs(PendingEntries(m) or {}) do pend[e.v] = true end
    end
    local lines = {}
    for _, e in ipairs(m.changelog or {}) do EntryText(m, e, lines, pend[e.v]) end
    return table.concat(lines, "\n")
end

---------------------------------------------------------------------------
-- Piezas
---------------------------------------------------------------------------
local main, pages = nil, {}
local state = { page = nil, news = nil }
local CONTENT_W = 440

local function ScrollText(parent, w)
    local scroll = CreateFrame("ScrollFrame", nil, parent, "UIPanelScrollFrameTemplate")
    local child = CreateFrame("Frame", nil, scroll)
    child:SetSize(w, 10)
    scroll:SetScrollChild(child)
    local text = K.Text(child, 12)
    text:SetPoint("TOPLEFT", 0, 0)
    text:SetWidth(w)
    text:SetSpacing(2)
    scroll.text, scroll.child = text, child
    function scroll:SetContent(s)
        text:SetText(s)
        child:SetHeight(math.max(10, (text:GetStringHeight() or 10) + 10))
        self:SetVerticalScroll(0)
    end
    return scroll
end

local function Check(parent, label, onClick)
    local cb = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
    cb:SetSize(24, 24)
    local t = K.Text(parent, 12)
    t:SetPoint("LEFT", cb, "RIGHT", 4, 0)
    t:SetText(label)
    cb.label = t
    cb:SetScript("OnClick", function(self) onClick(self:GetChecked() and true or false) end)
    return cb
end

local function Tip(widget, getText)
    widget:SetScript("OnEnter", function(self)
        local t = getText()
        if not t or t == "" then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(t, 1, 1, 1, 1, true)
        GameTooltip:Show()
    end)
    widget:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

---------------------------------------------------------------------------
-- Página de inicio de un módulo (instalado o por venir)
---------------------------------------------------------------------------
-- El módulo da:  desc = {es, en}, status() -> {líneas}, actions() -> { {text, func, tip, disabled}, ... }
local function ModuleInfo(key)
    local m = K.Module(key)
    if m then return m, false end
    for _, u in ipairs(K.UPCOMING) do if u.key == key then return u, true end end
end

local function BuildLanding(page)
    page.icon = page:CreateTexture(nil, "ARTWORK")
    page.icon:SetSize(40, 40)
    page.icon:SetPoint("TOPLEFT", 4, -2)
    page.title = K.Text(page, 17, 0.83, 0.63, 0.09)
    page.title:SetPoint("TOPLEFT", page.icon, "TOPRIGHT", 10, -2)
    page.version = K.Text(page, 11, 0.6, 0.6, 0.6)
    page.version:SetPoint("TOPLEFT", page.title, "BOTTOMLEFT", 0, -3)
    page.desc = K.Text(page, 12, 0.9, 0.9, 0.9)
    page.desc:SetPoint("TOPLEFT", 4, -54)
    page.desc:SetWidth(CONTENT_W)
    page.desc:SetSpacing(2)
    page.status = K.Text(page, 12, 1, 0.85, 0.4)
    page.status:SetWidth(CONTENT_W)
    page.status:SetSpacing(2)
    page.buttons = {}
    page.logTitle = K.Text(page, 13, 0.83, 0.63, 0.09)
    page.log = ScrollText(page, CONTENT_W - 26)
end

local function PaintLanding(page, key)
    local m, soon = ModuleInfo(key)
    if not m then return end
    if m.atlas and page.icon.SetAtlas and C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(m.atlas) then
        page.icon:SetAtlas(m.atlas)
    else
        page.icon:SetTexture(m.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
        page.icon:SetTexCoord(0, 1, 0, 1)
    end
    page.icon:SetDesaturated(soon and true or false)
    page.title:SetText(m.title)
    local badge = soon and m.badge and K.Safe("estado " .. key, m.badge) or nil
    page.version:SetText(soon and K.Color(badge and "ff9933" or "66ccff", badge or L("Próximamente")) or (L("versión %s")):format(m.version or "?"))
    page.desc:SetText(Pick(m.desc) or "")
    -- El resumen (objetivo, profesiones, oro...) ya se ve dentro de cada plan: en los módulos cargados no
    -- se repite aquí. Solo sale en las páginas de los que no se han cargado, para decir por qué.
    local lines = soon and m.status and K.Safe("estado " .. key, m.status) or nil
    local text = type(lines) == "table" and table.concat(lines, "\n") or ""
    page.status:ClearAllPoints()
    page.status:SetPoint("TOPLEFT", page.desc, "BOTTOMLEFT", 0, -10)
    page.status:SetText(text)
    local actions = m.actions and K.Safe("accesos " .. key, m.actions) or {}
    local top = 54 + (page.desc:GetStringHeight() or 40) + 16
    if text ~= "" then top = top + 10 + (page.status:GetStringHeight() or 0) end
    for i, a in ipairs(actions) do
        local b = page.buttons[i]
        if not b then
            b = K.Button(page, "", 214, 26)
            page.buttons[i] = b
        end
        local col, row = (i - 1) % 2, math.floor((i - 1) / 2)
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", 4 + col * 222, -top - row * 32)
        b:SetText(a.text)
        b:SetEnabled(not a.disabled)
        b:SetScript("OnClick", function()
            -- antes de abrir otra ventana se cierra esta: así no se pisan
            if a.keepOpen then K.Safe("acceso", a.func)
            else
                if main then main:Hide() end
                K.After(0.05, function() K.Safe("acceso", a.func) end)
            end
        end)
        Tip(b, function() return a.tip end)
        b:Show()
    end
    for j = #actions + 1, #page.buttons do page.buttons[j]:Hide() end
    -- sus novedades, debajo de los accesos
    local rows = math.ceil(#actions / 2)
    local logTop = top + rows * 32 + 6
    if not soon and m.changelog and #m.changelog > 0 then
        page.logTitle:ClearAllPoints()
        page.logTitle:SetPoint("TOPLEFT", 4, -logTop)
        page.logTitle:SetText(L("Novedades"))
        page.logTitle:Show()
        page.log:ClearAllPoints()
        page.log:SetPoint("TOPLEFT", 4, -(logTop + 20))
        page.log:SetPoint("BOTTOMRIGHT", -26, 4)
        page.log:SetContent(ModuleLogText(m, state.fresh and state.fresh.key == m.key and state.fresh.set or nil))
        page.log:Show()
    else
        page.logTitle:Hide()
        page.log:Hide()
    end
end

---------------------------------------------------------------------------
-- Novedades
---------------------------------------------------------------------------
local function BuildNews(page)
    page.scroll = ScrollText(page, CONTENT_W - 26)
    page.scroll:SetPoint("TOPLEFT", 4, -4)
    page.scroll:SetPoint("BOTTOMRIGHT", -26, 34)
    page.auto = Check(page, L("No mostrar automáticamente"), function(on)
        K.db.opts.autoNews = not on
        if K.RefreshMain then K.RefreshMain() end
    end)
    page.auto:SetPoint("BOTTOMLEFT", 0, 4)
end

local function PaintNews(page)
    page.scroll:SetContent(state.newsText or NewsText())
    page.auto:SetChecked(not K.db.opts.autoNews)
    page.auto.label:SetText(L("No mostrar automáticamente"))
end

---------------------------------------------------------------------------
-- Versiones
---------------------------------------------------------------------------
-- ¿Hay algo más nuevo que lo mío? (de alguien de la hermandad)
local function Outdated()
    for _, m in ipairs(K.Modules()) do
        local latest = K.Versions.Latest(m.key)
        if m.version and latest and K.CompareVersions(m.version, latest) < 0 then return true end
    end
    return next(K.newer) ~= nil
end

local function BuildVersions(page)
    page.scroll = ScrollText(page, CONTENT_W - 26)
    page.scroll:SetPoint("TOPLEFT", 4, -4)
    page.scroll:SetPoint("BOTTOMRIGHT", -26, 92)
    -- Descarga de la última versión: el juego no abre páginas web, así que el enlace va en una caja
    -- de texto ya seleccionada para copiarlo con Ctrl+C y pegarlo en el navegador.
    page.dlText = K.Text(page, 12)
    page.dlText:SetPoint("BOTTOMLEFT", 4, 70)
    page.dlText:SetWidth(CONTENT_W - 8)
    page.link = CreateFrame("EditBox", nil, page, "InputBoxTemplate")
    page.link:SetSize(CONTENT_W - 150, 20)
    page.link:SetPoint("BOTTOMLEFT", 10, 40)
    page.link:SetAutoFocus(false)
    page.link:SetText(K.DOWNLOAD_URL)
    page.link:SetCursorPosition(0)
    page.link:SetScript("OnTextChanged", function(self, userInput)
        -- no se puede cambiar: si se escribe algo, vuelve el enlace
        if userInput and self:GetText() ~= K.DOWNLOAD_URL then
            self:SetText(K.DOWNLOAD_URL)
            self:HighlightText()
        end
    end)
    page.link:SetScript("OnEditFocusGained", function(self) self:HighlightText() end)
    page.link:SetScript("OnEditFocusLost", function(self) self:HighlightText(0, 0) end)
    page.link:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    page.link:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    page.copy = K.Button(page, L("Copiar enlace"), 120)
    page.copy:SetPoint("LEFT", page.link, "RIGHT", 8, 0)
    page.copy:SetScript("OnClick", function()
        page.link:SetFocus()
        page.link:HighlightText()
        K.Print(L("Enlace seleccionado: pulsa Ctrl+C para copiarlo y pégalo en el navegador."))
    end)
    Tip(page.copy, function() return L("Selecciona el enlace de descarga para copiarlo con Ctrl+C.") end)
    page.ask = K.Button(page, L("Preguntar ahora"), 140)
    page.ask:SetPoint("BOTTOMLEFT", 4, 4)
    page.ask:SetScript("OnClick", function() K.Versions.Ask(true) end)
end

local function VersionList(v)
    local parts = {}
    for _, m in ipairs(K.Modules()) do
        local mine = v[m.key]
        if mine then
            local latest = K.Versions.Latest(m.key)
            local color = (latest and K.CompareVersions(mine, latest) < 0) and "ff5555" or "33ff99"
            parts[#parts + 1] = ("%s %s"):format(m.title, K.Color(color, mine))
        end
    end
    for key, ver in pairs(v) do
        if not K.Module(key) then parts[#parts + 1] = ("%s %s"):format(K.Versions.Pretty(key), K.Color("aaaaaa", ver)) end
    end
    return table.concat(parts, " · ")
end

local function PaintVersions(page)
    local lines = {}
    local mine = {}
    for _, m in ipairs(K.Modules()) do mine[m.key] = m.version end
    local latest = {}
    for _, m in ipairs(K.Modules()) do latest[#latest + 1] = m.title .. " " .. (K.Versions.Latest(m.key) or "?") end
    lines[#lines + 1] = K.Color(GOLD, (L("Última versión conocida: %s")):format(table.concat(latest, " · ")))
    lines[#lines + 1] = " "
    lines[#lines + 1] = K.Color("ffffff", L("Tú")) .. ":  " .. VersionList(mine)
    lines[#lines + 1] = " "
    lines[#lines + 1] = K.Color("aaaaaa", L("Compañeros de hermandad con el addon que se han visto en los últimos 14 días."))
    local rows = K.Versions.Rows()
    if #rows == 0 then lines[#lines + 1] = L("Aún no se ha visto a nadie. Pulsa \"Preguntar ahora\" con gente conectada.") end
    for _, r in ipairs(rows) do
        local dot = r.online and "|TInterface\\COMMON\\Indicator-Green:12:12|t" or "|TInterface\\COMMON\\Indicator-Gray:12:12|t"
        local detail
        if r.legacy then
            detail = K.Color("ff9933", L("sin Kaballaddon")) .. " · " .. r.legacy .. " " .. K.Color("ff5555", tostring(r.legacyV or "?"))
        else
            detail = VersionList(r.v or {})
        end
        lines[#lines + 1] = ("%s %s  %s  %s"):format(dot, K.Short(r.name), detail,
            K.Color("777777", "(" .. (L("visto %s")):format(K.Ago(r.seen)) .. ")"))
    end
    page.scroll:SetContent(table.concat(lines, "\n"))
    page.ask:SetText(L("Preguntar ahora"))
    page.copy:SetText(L("Copiar enlace"))
    if Outdated() then
        page.dlText:SetText(K.Color("ff5555", L("Hay una versión más nueva que la tuya.")) .. " "
            .. L("Descárgala de aquí (el zip trae Instalar.bat):"))
    else
        page.dlText:SetText(K.Color("33ff99", L("Estás actualizado.")) .. " "
            .. L("La última versión publicada siempre está aquí:"))
    end
end

---------------------------------------------------------------------------
-- Opciones
---------------------------------------------------------------------------
local changedModules = false
local function AddOnState(folder)
    if C_AddOns and C_AddOns.GetAddOnEnableState then
        local ok, s = pcall(C_AddOns.GetAddOnEnableState, folder, UnitName("player"))
        if ok and type(s) == "number" then return s > 0 end
        ok, s = pcall(C_AddOns.GetAddOnEnableState, UnitName("player"), folder)
        if ok and type(s) == "number" then return s > 0 end
    end
    return true
end

local function SetAddOn(folder, on)
    local fn = on and ((C_AddOns and C_AddOns.EnableAddOn) or EnableAddOn) or ((C_AddOns and C_AddOns.DisableAddOn) or DisableAddOn)
    if not fn then return end
    pcall(fn, folder)
    local me = UnitName and UnitName("player")
    if me then pcall(fn, folder, me) end
    changedModules = true
end

-- Quitar o volver a poner módulos. Plan de Mazmorra y Plan de Equipo van montados en Plan de Misiones.
local DEPENDENTS = { PlanDeMisiones = { "PlanDeMazmorra", "PlanDeEquipo" } }
local NEEDS = { PlanDeMazmorra = "PlanDeMisiones", PlanDeEquipo = "PlanDeMisiones" }

local function TitleOf(folder)
    for _, m in ipairs(K.Modules()) do if m.folder == folder then return m.title end end
    for _, u in ipairs(K.UPCOMING) do if u.folder == folder then return u.title end end
    return folder
end

-- Los módulos instalados: los cargados y los que están en la carpeta pero no se han cargado
local function ModuleRows()
    local rows, seen = {}, {}
    for _, m in ipairs(K.Modules()) do
        if not m.core and m.folder and not seen[m.folder] then
            rows[#rows + 1] = { title = m.title, folder = m.folder, version = m.version, loaded = true, remove = m.remove }
            seen[m.folder] = true
        end
    end
    for _, u in ipairs(K.UPCOMING) do
        if u.folder and not seen[u.folder] then
            local st = K.AddOnState(u.folder)
            if st ~= "missing" then rows[#rows + 1] = { title = u.title, folder = u.folder, state = st } end
            seen[u.folder] = true
        end
    end
    return rows
end
K.ModuleRows = ModuleRows

function K.RemoveModule(r)
    local also = {}
    for _, d in ipairs(DEPENDENTS[r.folder] or {}) do
        local st = K.AddOnState(d)
        if st ~= "missing" and st ~= "disabled" then also[#also + 1] = TitleOf(d) end
    end
    local text = (L("¿Quitar %s?\n\nSe desactiva y la interfaz se recarga. Tus ajustes se guardan: lo puedes volver a poner desde aquí (Opciones > Módulos).")):format(r.title)
    if #also > 0 then text = text .. "\n\n" .. (L("También se quita %s, que funciona con él.")):format(table.concat(also, ", ")) end
    K.Notice(text, L("Quitar"), function()
        if r.remove then K.Safe("quitar " .. r.folder, r.remove) end
        SetAddOn(r.folder, false)
        for _, d in ipairs(DEPENDENTS[r.folder] or {}) do SetAddOn(d, false) end
        ReloadUI()
    end)
end

function K.RestoreModule(r)
    SetAddOn(r.folder, true)
    if NEEDS[r.folder] then SetAddOn(NEEDS[r.folder], true) end
    K.AskReload((L("%s activado.")):format(r.title))
end

local function BuildOptions(page)
    page.news = Check(page, "", function(on) K.db.opts.autoNews = on end)
    page.news:SetPoint("TOPLEFT", 0, -4)
    page.mini = Check(page, "", function(on)
        K.db.opts.minimap.hide = not on
        if K.minimapButton then K.minimapButton:SetShown(on) end
    end)
    page.mini:SetPoint("TOPLEFT", 0, -32)
    page.multi = Check(page, "", function(on) K.db.opts.multiWindow = on end)
    page.multi:SetPoint("TOPLEFT", 0, -60)
    Tip(page.multi, function()
        return L("Si lo marcas, abrir una ventana (Plan de Oficios, Plan de Misiones...) ya no cierra las demás: puedes tenerlas a la vez y moverlas a tu gusto. Las bienvenidas y el tutorial siguen esperando a que no haya ninguna abierta.")
    end)
    page.lang = K.Button(page, "", 200)
    page.lang:SetPoint("TOPLEFT", 4, -92)
    page.lang:SetScript("OnClick", function()
        local cur = K.db.lang
        local nextChoice = (cur == nil and "es") or (cur == "es" and "en") or "auto"
        K.SetLanguage(nextChoice)
        K.RefreshMain()
    end)
    page.tut = K.Button(page, "", 200)
    page.tut:SetPoint("TOPLEFT", 214, -92)
    page.tut:SetScript("OnClick", function() K.ShowTutorial(1) end)
    page.modsTitle = K.Text(page, 12, 0.83, 0.63, 0.09)
    page.modsTitle:SetPoint("TOPLEFT", 4, -128)
    page.mods = {}
    page.reload = K.Button(page, L("Recargar"), 120)
    page.reload:SetPoint("BOTTOMRIGHT", -4, 40)
    page.reload:SetScript("OnClick", function() ReloadUI() end)
    page.reloadText = K.Text(page, 12, 1, 0.6, 0.2)
    page.reloadText:SetPoint("RIGHT", page.reload, "LEFT", -8, 0)
    page.hist = K.Button(page, "", 300)
    page.hist:SetPoint("BOTTOMLEFT", 4, 4)
    page.hist:SetScript("OnClick", function() K.History.Check(false) end)
    page.histText = K.Text(page, 11, 0.7, 0.7, 0.7)
    page.histText:SetPoint("LEFT", page.hist, "RIGHT", 8, 0)
    page.histText:SetWidth(130)
end

local function PaintOptions(page)
    page.news:SetChecked(K.db.opts.autoNews)
    page.news.label:SetText(L("Mostrar las novedades al entrar con una versión nueva"))
    page.mini:SetChecked(not K.db.opts.minimap.hide)
    page.mini.label:SetText(L("Botón en el minimapa"))
    page.multi:SetChecked(K.MultiWindow())
    page.multi.label:SetText(L("Permitir varias ventanas abiertas a la vez"))
    page.lang:SetText((L("Idioma: %s")):format(K.db.lang or L("automático")))
    page.tut:SetText(L("Ver el tutorial"))
    page.modsTitle:SetText(L("Módulos: quita los que no uses"))
    page.hist:SetText(L("Comprobar el historial del chat de hermandad"))
    local rows = ModuleRows()
    for i, r in ipairs(rows) do
        local w = page.mods[i]
        if not w then
            w = { label = K.Text(page, 12), btn = K.Button(page, "", 110, 22) }
            w.label:SetPoint("TOPLEFT", 8, -150 - (i - 1) * 26)
            w.btn:SetPoint("TOPLEFT", CONTENT_W - 120, -146 - (i - 1) * 26)
            page.mods[i] = w
        end
        local off = r.state == "disabled"
        local note = r.loaded and K.Color("aaaaaa", r.version or "")
            or K.Color("ff9933", off and L("quitado") or L("no cargado"))
        w.label:SetText(("%s  %s"):format(off and K.Color("888888", r.title) or r.title, note))
        w.btn:SetText(off and L("Volver a poner") or K.Color("ff6060", L("Quitar")))
        w.btn:SetScript("OnClick", function() if off then K.RestoreModule(r) else K.RemoveModule(r) end end)
        Tip(w.btn, function()
            return off and L("Lo activa otra vez (con tus ajustes de antes) y recarga la interfaz.")
                or L("Lo desactiva y recarga la interfaz. Los archivos se quedan en la carpeta AddOns; mientras está quitado no se carga ni ocupa memoria.")
        end)
        w.label:Show(); w.btn:Show()
    end
    for j = #rows + 1, #page.mods do page.mods[j].label:Hide(); page.mods[j].btn:Hide() end
    page.reload:SetShown(changedModules)
    page.reloadText:SetText(changedModules and L("Hay cambios en los módulos: recarga para aplicarlos.") or "")
    local h = K.db.historyDiag
    page.histText:SetText(h and ((h.summary or "?") .. " · " .. K.Ago(h.t)) or "")
end

---------------------------------------------------------------------------
-- Ventana principal: barra de la izquierda + página
---------------------------------------------------------------------------
local FIXED = {
    news = { label = "Novedades", build = BuildNews, paint = PaintNews },
    versions = { label = "Versiones", build = BuildVersions, paint = PaintVersions },
    options = { label = "Opciones", build = BuildOptions, paint = PaintOptions },
}

-- Entradas de la barra: módulos instalados, módulos por venir y las páginas del núcleo
local function NavItems()
    local items = { { header = L("Módulos") } }
    local seen = {}
    for _, m in ipairs(K.Modules()) do
        if not m.core then
            items[#items + 1] = { key = "mod:" .. m.key, text = m.title }
            seen[m.key] = true
        end
    end
    for _, u in ipairs(K.UPCOMING) do
        if not seen[u.key] then items[#items + 1] = { key = "mod:" .. u.key, text = u.title, soon = true } end
    end
    items[#items + 1] = { header = "Kaballaddon" }
    items[#items + 1] = { key = "news", text = L("Novedades") }
    items[#items + 1] = { key = "versions", text = L("Versiones") }
    items[#items + 1] = { key = "options", text = L("Opciones") }
    return items
end

local function DefaultPage()
    for _, m in ipairs(K.Modules()) do if not m.core then return "mod:" .. m.key end end
    return "news"
end

local function BuildMain()
    main = K.Panel("KaballaddonMain", 640, 470)
    main:SetFrameStrata("HIGH")
    main:SetPoint("CENTER", 0, 40)
    main:EnableMouse(true)
    main:SetMovable(true)
    main:RegisterForDrag("LeftButton")
    main:SetScript("OnDragStart", function(self) if not InCombatLockdown() then self:StartMoving() end end)
    main:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
    main:Hide()
    tinsert(UISpecialFrames, "KaballaddonMain")
    main.logo = main:CreateTexture(nil, "ARTWORK")
    main.logo:SetSize(48, 24)
    main.logo:SetPoint("TOPLEFT", 10, -7)
    main.logo:SetTexture(K.MEDIA .. "logo_fish")
    main.title = K.Text(main, 16, 0.83, 0.63, 0.09)
    main.title:SetPoint("LEFT", main.logo, "RIGHT", 6, 0)
    main.sub = K.Text(main, 11, 0.6, 0.6, 0.6)
    main.sub:SetPoint("LEFT", main.title, "RIGHT", 8, -1)
    main.close = CreateFrame("Button", nil, main, "UIPanelCloseButton")
    main.close:SetPoint("TOPRIGHT", -2, -2)
    -- barra de la izquierda
    main.navBg = main:CreateTexture(nil, "BORDER")
    main.navBg:SetPoint("TOPLEFT", 8, -38)
    main.navBg:SetPoint("BOTTOMLEFT", 8, 8)
    main.navBg:SetWidth(158)
    main.navBg:SetColorTexture(1, 1, 1, 0.04)
    main.nav = {}
    -- páginas: las del núcleo y una de inicio para todos los módulos (se rellena según el módulo)
    for key, p in pairs(FIXED) do
        local page = CreateFrame("Frame", nil, main)
        page:SetPoint("TOPLEFT", 178, -40)
        page:SetPoint("BOTTOMRIGHT", -12, 10)
        page:Hide()
        p.build(page)
        pages[key] = page
    end
    local landing = CreateFrame("Frame", nil, main)
    landing:SetPoint("TOPLEFT", 178, -40)
    landing:SetPoint("BOTTOMRIGHT", -12, 10)
    landing:Hide()
    BuildLanding(landing)
    pages.landing = landing
    main:SetScript("OnHide", function()
        -- las novedades se dan por vistas al cerrar la ventana
        if main.newsShown then main.newsShown = false; K.MarkNewsSeen() end
        if main.moduleShown then K.MarkModuleSeen(main.moduleShown); main.moduleShown = nil end
        state.newsText, state.fresh = nil, nil
    end)
    K.RegisterWindow(main)
end

local NEW_DOT = "|TInterface\\COMMON\\Indicator-Green:10:10:0:0|t"

local function PaintNav()
    local y = -40
    local items = NavItems()
    local n = 0
    for _, it in ipairs(items) do
        n = n + 1
        local w = main.nav[n]
        if not w then
            w = { head = K.Text(main, 11, 0.6, 0.6, 0.6), btn = K.Button(main, "", 150, 24) }
            main.nav[n] = w
        end
        w.head:Hide(); w.btn:Hide()
        if it.header then
            w.head:ClearAllPoints()
            w.head:SetPoint("TOPLEFT", 16, y - 6)
            w.head:SetText(it.header)
            w.head:Show()
            y = y - 22
        else
            w.btn:ClearAllPoints()
            w.btn:SetPoint("TOPLEFT", 12, y)
            -- algo nuevo sin ver: un puntito verde delante del nombre (solo aquí, en los botones)
            local modKey = it.key:match("^mod:(.+)$")
            local isNew = (modKey and K.HasNews(modKey)) or (it.key == "news" and #K.PendingNews() > 0)
            local label = it.soon and (it.text .. " " .. K.Color("66ccff", "·")) or it.text
            w.btn:SetText(isNew and (NEW_DOT .. " " .. label) or label)
            w.btn:SetScript("OnClick", function() K.ShowMain(it.key) end)
            if it.key == state.page then w.btn:LockHighlight() else w.btn:UnlockHighlight() end
            w.btn:Show()
            y = y - 28
        end
    end
    for j = n + 1, #main.nav do
        main.nav[j].head:Hide(); main.nav[j].btn:Hide()
        if main.nav[j].tag then main.nav[j].tag:Hide() end
    end
end

function K.RefreshMain()
    if not (main and main:IsShown()) then return end
    main.title:SetText("Kaballaddon")
    main.sub:SetText((L("versión %s")):format(K.VERSION) .. " · Kaballabe")
    local modKey = state.page and state.page:match("^mod:(.+)$")
    -- al pulsar un botón con el puntito verde, el puntito se va; lo nuevo sigue resaltado mientras estés en esa página
    if state.page == "news" and not state.newsText and #K.PendingNews() > 0 then
        state.newsText = NewsText()
        K.MarkNewsSeen()
    end
    if modKey and K.HasNews(modKey) then
        local set = {}
        for _, e in ipairs(PendingEntries(K.Module(modKey)) or {}) do set[e.v] = true end
        state.fresh = { key = modKey, set = set }
        K.MarkModuleSeen(modKey)
    end
    PaintNav()
    for key, page in pairs(pages) do
        page:SetShown((modKey and key == "landing") or (not modKey and key == state.page))
    end
    if modKey then
        K.Safe("inicio " .. modKey, PaintLanding, pages.landing, modKey)
    elseif FIXED[state.page] then
        K.Safe("pestaña " .. state.page, FIXED[state.page].paint, pages[state.page])
    end
    if state.page == "news" then main.newsShown = true end
    if modKey and K.HasNews(modKey) then main.moduleShown = modKey end
end

-- K.ShowMain("news" | "versions" | "options" | "mod:oficios" | "oficios")
function K.ShowMain(page)
    if not main then BuildMain() end
    if page and not FIXED[page] and not page:find("^mod:") then page = "mod:" .. page end
    local target = page or state.page or DefaultPage()
    if main.moduleShown and target ~= "mod:" .. main.moduleShown then
        K.MarkModuleSeen(main.moduleShown)
        main.moduleShown = nil
    end
    if target ~= state.page then
        if target ~= "news" then state.newsText = nil end
        if not (state.fresh and target == "mod:" .. state.fresh.key) then state.fresh = nil end
    end
    state.page = target
    if state.page == "news" and #K.PendingNews() > 0 then state.news = "pending" end
    main:Show()
    K.RefreshMain()
    return main
end

function K.ToggleMain()
    if main and main:IsShown() then main:Hide() else K.ShowMain(state.page) end
end

-- Al entrar: si hay novedades sin ver, salen solas (si no se ha quitado la opción)
function K.ShowPendingNews()
    if #K.PendingNews() == 0 then return end
    if K.db.opts.autoNews then
        state.news = "pending"
        K.ShowMain("news")
    end
    K.UpdateBadge()
end

---------------------------------------------------------------------------
-- Botón del minimapa
---------------------------------------------------------------------------
local function Place(btn)
    local angle = math.rad(K.db.opts.minimap.angle or 205)
    local r = (Minimap:GetWidth() / 2) + 8
    btn:ClearAllPoints()
    btn:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * r, math.sin(angle) * r)
end

-- ¿Hay otro botón (de otro addon o del juego) en ese ángulo del minimapa?
local function Occupied(btn, angle)
    local r = (Minimap:GetWidth() / 2) + 8
    local x, y = math.cos(math.rad(angle)) * r, math.sin(math.rad(angle)) * r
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
                        if (cx - x) ^ 2 + (cy - y) ^ 2 < 22 ^ 2 then return true end
                    end
                end
            end
        end
    end
    return false
end

-- Si el botón cae encima de otro y no lo has movido tú, se busca un hueco libre en el borde
local function AvoidOverlap(btn)
    local o = K.db.opts.minimap
    if o.moved then return end
    local start = o.angle or 150
    if not K.Safe("minimapa", Occupied, btn, start) then return end
    for k = 1, 14 do
        local step = math.ceil(k / 2) * 24 * ((k % 2 == 1) and 1 or -1)
        local a = (start + step) % 360
        if not K.Safe("minimapa", Occupied, btn, a) then
            o.angle = a
            Place(btn)
            return
        end
    end
end

local function ModuleMenu(owner)
    local items = {}
    for _, m in ipairs(K.Modules()) do
        if not m.core then
            items[#items + 1] = { title = m.title }
            local key = m.key
            items[#items + 1] = { text = L("Página de inicio"), func = function() K.ShowMain("mod:" .. key) end }
            local extra = m.menu and K.Safe("menú " .. m.key, m.menu)
            if type(extra) == "table" then
                for _, it in ipairs(extra) do items[#items + 1] = it end
            end
        end
    end
    items[#items + 1] = { divider = true }
    items[#items + 1] = { text = L("Novedades"), func = function() K.ShowMain("news") end }
    items[#items + 1] = { text = L("Versiones"), func = function() K.ShowMain("versions") end }
    items[#items + 1] = { text = L("Opciones"), func = function() K.ShowMain("options") end }
    items[#items + 1] = { text = L("Tutorial"), func = function() K.ShowTutorial(1) end }
    if MenuUtil and MenuUtil.CreateContextMenu then
        MenuUtil.CreateContextMenu(owner, function(_, root)
            for _, it in ipairs(items) do
                if it.divider then root:CreateDivider()
                elseif it.title then root:CreateTitle(it.title)
                else root:CreateButton(it.text, function() K.Safe("menú", it.func) end) end
            end
        end)
    else
        K.ToggleMain()
    end
end

function K.UpdateBadge()
    local btn = K.minimapButton
    if not btn then return end
    local alert = next(K.newer) ~= nil or #K.PendingNews() > 0
    btn.badge:SetShown(alert)
end

function K.BuildMinimapButton()
    if K.minimapButton or not Minimap then return end
    local btn = CreateFrame("Button", "KaballaddonMinimapButton", Minimap)
    btn:SetSize(31, 31)
    btn:EnableMouse(true)
    btn:SetFrameStrata("MEDIUM")
    if btn.SetFixedFrameStrata then btn:SetFixedFrameStrata(true) end
    btn:SetFrameLevel(12)
    if btn.SetFixedFrameLevel then btn:SetFixedFrameLevel(true) end
    btn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    btn:RegisterForDrag("LeftButton")
    btn:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
    local icon = btn:CreateTexture(nil, "BACKGROUND")
    icon:SetSize(22, 22)
    icon:SetPoint("CENTER", 0, 1)
    icon:SetTexture(K.MEDIA .. "logo")
    -- fondo oscuro redondo detrás del icono: sin él se transparenta el mapa y casi no se ve
    local bg = btn:CreateTexture(nil, "BACKGROUND", nil, -8)
    bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
    bg:SetVertexColor(0.08, 0.08, 0.1, 1)
    bg:SetSize(25, 25)
    bg:SetPoint("CENTER", icon, "CENTER")
    local border = btn:CreateTexture(nil, "OVERLAY")
    border:SetSize(53, 53)
    border:SetPoint("TOPLEFT")
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    btn.badge = btn:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    btn.badge:SetPoint("TOPRIGHT", 2, 2)
    btn.badge:SetText("|cffff3333!|r")
    btn.badge:Hide()
    btn:SetScript("OnMouseDown", function() K.minimapDown = time() end)
    btn:SetScript("OnClick", function(self, button)
        K.minimapClick = time()
        if button == "RightButton" then K.Safe("menú del botón", ModuleMenu, self) else K.Safe("abrir", K.ToggleMain) end
    end)
    btn:SetScript("OnDragStart", function(self)
        self:SetScript("OnUpdate", function()
            local mx, my = Minimap:GetCenter()
            local cx, cy = GetCursorPosition()
            local scale = Minimap:GetEffectiveScale()
            cx, cy = cx / scale, cy / scale
            local atan2 = math.atan2 or math.atan
            K.db.opts.minimap.angle = math.deg(atan2(cy - my, cx - mx))
            Place(self)
        end)
    end)
    btn:SetScript("OnDragStop", function(self)
        self:SetScript("OnUpdate", nil)
        K.db.opts.minimap.moved = true
    end)
    btn:SetScript("OnEnter", function(self) K.Safe("cuadro del botón", function()
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:AddLine("Kaballaddon " .. K.VERSION, 0.83, 0.63, 0.09)
        for _, m in ipairs(K.Modules()) do
            if not m.core then GameTooltip:AddDoubleLine(m.title, m.version or "", 1, 1, 1, 0.6, 0.6, 0.6) end
        end
        if next(K.newer) then GameTooltip:AddLine(L("¡Hay una versión nueva!"), 1, 0.3, 0.3) end
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine(L("Clic: abrir Kaballaddon"), 0.7, 0.7, 0.7)
        GameTooltip:AddLine(L("Clic derecho: módulos"), 0.7, 0.7, 0.7)
        GameTooltip:Show()
    end) end)
    btn:SetScript("OnLeave", function() GameTooltip:Hide() end)
    K.minimapButton = btn
    -- la primera vez, arriba a la izquierda (205 grados lo suele ocupar otro addon)
    if not K.db.opts.minimap.moved and K.db.opts.minimap.angle == 205 then K.db.opts.minimap.angle = 150 end
    Place(btn)
    -- los botones de otros addons aparecen al entrar: se mira un poco después
    K.After(4, function() AvoidOverlap(btn) end)
    K.After(15, function() AvoidOverlap(btn) end)
    btn:SetShown(not K.db.opts.minimap.hide)
    K.UpdateBadge()
end
