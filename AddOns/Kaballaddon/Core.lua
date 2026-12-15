-- Kaballaddon: el núcleo. Lo comparten todos los módulos.
--   * Registro de módulos (cada módulo es su propia carpeta: Kaballaddon_Oficios, ...)
--   * Eventos, errores aislados, base de datos y avisos
--   * Comandos /kb y /kaballaddon
-- Los módulos usan la tabla global Kaballaddon. Nunca se toca ninguna tabla del juego.
local ADDON, K = ...

Kaballaddon = K
K.VERSION = "1.14.0"
K.DAY = 86400
K.modules = {}   -- [clave] = info
K.order = {}     -- claves en orden de registro (el núcleo primero)

---------------------------------------------------------------------------
-- Avisos y errores: un fallo en un módulo nunca para el resto, y queda apuntado
---------------------------------------------------------------------------
function K.Print(msg, who)
    -- "Plan de X" sale en el idioma de Kaballaddon
    for _, t in pairs(K.TITLES or {}) do
        if who == t[1] or who == t[2] then who = K.lang == "en" and t[2] or t[1]; break end
    end
    local head = who and ("|cffd4a017Kaballaddon · %s:|r "):format(who) or "|cffd4a017Kaballaddon:|r "
    DEFAULT_CHAT_FRAME:AddMessage(head .. tostring(msg))
end

function K.Log(where, err)
    if not (KaballaddonDB and KaballaddonDB.errors) then return end
    local list = KaballaddonDB.errors
    local text = tostring(err)
    for _, e in ipairs(list) do
        if e.where == where and e.err == text then e.n = (e.n or 1) + 1; e.t = time(); return end
    end
    list[#list + 1] = { where = where, err = text, t = time(), n = 1, v = K.VERSION }
    while #list > 30 do table.remove(list, 1) end
end

function K.Safe(where, fn, ...)
    local res = { pcall(fn, ...) }
    if not res[1] then
        K.Log(where, res[2])
        return nil
    end
    return unpack(res, 2)
end

function K.After(delay, fn)
    if C_Timer and C_Timer.After then
        C_Timer.After(delay, function() K.Safe("temporizador", fn) end)
    end
end

function K.IsSecret(v)
    return issecretvalue ~= nil and issecretvalue(v) or false
end

---------------------------------------------------------------------------
-- Eventos
---------------------------------------------------------------------------
local handlers = {}
local frame = CreateFrame("Frame")
function K.On(event, fn)
    if not handlers[event] then
        handlers[event] = {}
        pcall(frame.RegisterEvent, frame, event)
    end
    table.insert(handlers[event], fn)
end
frame:SetScript("OnEvent", function(_, event, ...)
    for _, fn in ipairs(handlers[event] or {}) do
        K.Safe(event, fn, ...)
    end
end)

local function Blocked(kind)
    return function(addon, func)
        if addon == ADDON and KaballaddonDB then
            K.Log(kind, tostring(func))
            K.Print((K.L("el juego ha bloqueado %s. Queda apuntado en /kb informe.")):format(tostring(func)))
        end
    end
end
K.On("ADDON_ACTION_FORBIDDEN", Blocked("acción prohibida"))
K.On("ADDON_ACTION_BLOCKED", Blocked("acción bloqueada"))

-- Dónde descargar siempre la última versión publicada (la Release de GitHub lleva el zip con Instalar.bat)
K.DOWNLOAD_URL = "https://github.com/Kaballabe/kaballaddon/releases/latest"

---------------------------------------------------------------------------
-- Base de datos (cuenta)
---------------------------------------------------------------------------
local SCHEMA = 1
function K.InitDB()
    if type(KaballaddonDB) ~= "table" or KaballaddonDB.schema ~= SCHEMA then KaballaddonDB = { schema = SCHEMA } end
    local db = KaballaddonDB
    db.errors = db.errors or {}
    db.seen = db.seen or {}        -- [módulo] = última versión de la que se han visto las novedades
    db.peers = db.peers or {}      -- [remitente] = { seen, v = {[módulo] = versión}, nonce }
    db.netStats = db.netStats or {}
    db.opts = db.opts or {}
    if db.opts.autoNews == nil then db.opts.autoNews = true end
    db.opts.minimap = db.opts.minimap or { angle = 150, hide = false }
    K.db = db
    if db.lang then K.SetLanguage(db.lang) end
end

---------------------------------------------------------------------------
-- Utilidades
---------------------------------------------------------------------------
-- Compara versiones "1.10.2" > "1.9": devuelve -1, 0 o 1
function K.CompareVersions(a, b)
    local function Parts(v)
        local t = {}
        for n in tostring(v or "0"):gmatch("%d+") do t[#t + 1] = tonumber(n) end
        return t
    end
    local pa, pb = Parts(a), Parts(b)
    for i = 1, math.max(#pa, #pb) do
        local x, y = pa[i] or 0, pb[i] or 0
        if x ~= y then return x < y and -1 or 1 end
    end
    return 0
end

function K.Ago(t)
    if not t then return K.L("nunca") end
    local d = math.max(0, time() - t)
    if d < 90 then return K.L("ahora mismo") end
    if d < 3600 then return (K.L("hace %d min")):format(math.floor(d / 60)) end
    if d < 2 * K.DAY then return (K.L("hace %d h")):format(math.floor(d / 3600)) end
    return (K.L("hace %d días")):format(math.floor(d / K.DAY))
end

function K.Color(code, text) return "|cff" .. code .. text .. "|r" end

function K.AddOnLoaded(name)
    local fn = (C_AddOns and C_AddOns.IsAddOnLoaded) or IsAddOnLoaded
    if not fn then return false end
    local ok, a, b = pcall(fn, name)
    -- C_AddOns.IsAddOnLoaded devuelve (cargado, terminado)
    return ok and (a and true or false) or false
end

---------------------------------------------------------------------------
-- Módulos
---------------------------------------------------------------------------
-- info = {
--   key      "oficios" (para /kb oficios ...)
--   title    "Plan de Oficios"
--   folder   "Kaballaddon_Oficios" (para activarlo o desactivarlo)
--   version  "4.0.0"
--   icon     textura
--   changelog = { { v = "4.0.0", d = "2026-12-05", items = { {"N", "texto", "text"}, ... } }, ... }  (más nueva primero)
--   open     function()            abrir su ventana principal
--   slash    function(msg)         órdenes de /kb <key> ...
--   report   function()            su parte de /kb informe
--   menu     function() -> { {text=, func=}, ... }  entradas del clic derecho del botón
--   peers    function() -> { [remitente] = versión }  versiones de gente sin Kaballaddon (opcional)
-- }
-- El nombre de cada plan, en el idioma de Kaballaddon
K.TITLES = {
    misiones = { "Plan de Misiones", "Quest Plan" },
    mazmorra = { "Plan de Mazmorra", "Dungeon Plan" },
    equipo = { "Plan de Equipo", "Gear Plan" },
    oficios = { "Plan de Oficios", "Profession Plan" },
    encargos = { "Plan de Encargos", "Request Plan" },
    vuelo = { "Plan de Vuelo", "Flight Plan" },
}

function K.TitleOf(key, fallback)
    local t = K.TITLES[key]
    if not t then return fallback or key end
    return K.lang == "en" and t[2] or t[1]
end

-- m.title se lee siempre en el idioma de ahora (aunque se cambie sin recargar)
local function LiveTitle(m)
    if not (m.key and K.TITLES[m.key]) or getmetatable(m) then return m end
    local fallback = rawget(m, "title")
    rawset(m, "title", nil)
    return setmetatable(m, { __index = function(_, k)
        if k == "title" then return K.TitleOf(m.key, fallback) end
    end })
end

function K.RegisterModule(info)
    if type(info) ~= "table" or not info.key then return end
    info.key = info.key:lower()
    LiveTitle(info)
    if not K.modules[info.key] then K.order[#K.order + 1] = info.key end
    K.modules[info.key] = info
    return info
end

function K.Module(key) return K.modules[(key or ""):lower()] end

-- Lista ordenada de módulos (el núcleo primero)
function K.Modules()
    local out = {}
    for _, key in ipairs(K.order) do out[#out + 1] = K.modules[key] end
    return out
end

-- El núcleo también tiene sus novedades
K.RegisterModule({
    key = "kaballaddon", title = "Kaballaddon", core = true, folder = ADDON, version = K.VERSION,
    icon = "Interface\\AddOns\\Kaballaddon\\Media\\logo",
})

-- Módulos que aún no existen pero ya tienen su sitio (página de inicio "próximamente")
K.UPCOMING = {
    {
        key = "encargos", icon = "Interface\\Icons\\INV_Letter_15",
        desc = {
            "Tablón de la hermandad para pedir encargos (próximamente). Antes hay que comprobar que el calendario sirve en Forever.",
            "Guild request board (coming soon). First we need to check that the guild calendar works in Forever.",
        },
        status = function()
            local d = K.db and K.db.calendarDiag
            if not d then return { K.L("Calendario: aún sin comprobar.") } end
            return { (K.L("Última comprobación del calendario: %s (%s)")):format(d.summary or "?", K.Ago(d.t)) }
        end,
        actions = function()
            return {
                { text = K.L("Comprobar el calendario"), func = function() K.Calendar.Check() end, keepOpen = true,
                    tip = K.L("Lee los eventos de hermandad de los próximos 30 días y mira si el addon puede leer su título, su descripción y quién se ha apuntado.") },
                { text = K.L("Crear un evento de prueba"), func = function() K.Calendar.Test() end, keepOpen = true,
                    tip = K.L("Crea en el calendario de hermandad un evento \"[KB] Prueba Kaballaddon\" para mañana y lo vuelve a leer. Lo verá la hermandad hasta que lo borres.") },
                { text = K.L("Marcar la prueba como cogida"), func = function() K.Calendar.Edit() end, keepOpen = true,
                    tip = K.L("Prueba a editar el evento de prueba (añade \"cogido\" a su descripción). Va en dos clics: el primero lo abre y el segundo guarda.") },
                { text = K.L("Marcar la prueba como hecha (título)"), func = function() K.Calendar.Title() end, keepOpen = true,
                    tip = K.L("Prueba a cambiar el título del evento de prueba a \"[KB] (hecho) Prueba Kaballaddon\" (o a devolverlo). Va en dos clics: el primero lo abre y el segundo guarda.") },
                { text = K.L("Borrar un evento de prueba"), func = function() K.Calendar.Clean() end, keepOpen = true,
                    tip = K.L("Borra un evento \"[KB] Prueba\" que hayas creado tú. Va en dos clics: el primero lo abre y el segundo lo borra.") },
                { text = K.L("Tutorial (próximamente)"), disabled = true },
            }
        end,
    },
}

for _, u in ipairs(K.UPCOMING) do LiveTitle(u) end

-- Plan de Misiones (de un compañero de la hermandad): va en su propia carpeta, PlanDeMisiones, y necesita
-- Questie. Si no se ha cargado, su página dice por qué (no instalado, falta Questie, desactivado).
function K.AddOnState(name)
    local get = (C_AddOns and C_AddOns.GetAddOnInfo) or GetAddOnInfo
    if not get then return "missing" end
    local ok, aname, _, _, loadable, reason = pcall(get, name)
    if not ok or not aname or reason == "MISSING" then return "missing" end
    if reason == "DEP_MISSING" or reason == "DEP_DISABLED" or reason == "DEP_DEMAND_LOADED" or reason == "DEP_INCOMPATIBLE" then return "deps", reason end
    if reason == "DISABLED" then return "disabled", reason end
    if reason == "INTERFACE_VERSION" then return "outdated", reason end
    if loadable == false and reason then return "other", reason end
    return "ok"
end

-- Módulos en su propia carpeta que pueden no cargarse (Plan de Misiones y Plan de Mazmorra necesitan Questie):
-- si no se han cargado, su página dice por qué (no instalado, falta Questie, desactivado) y cómo arreglarlo.
local function InstallHelp(folder, title)
    local st = K.AddOnState(folder)
    if st == "deps" then
        K.Print((K.L("%s está instalado pero necesita Questie (y QuestieDB). Lo más fácil: cierra el juego y vuelve a ejecutar Instalar.bat de Kaballaddon; descarga Questie de su GitHub oficial y lo deja en modo discreto (sin iconos). También vale el de CurseForge o WowUp. Después vuelve a abrir el juego.")):format(title))
    elseif st == "disabled" then
        K.Print((K.L("%s está desactivado: pulsa «Activar» o actívalo en la lista de AddOns.")):format(title))
    elseif st == "outdated" then
        K.Print((K.L("%s sale como desactualizado: en la lista de AddOns marca «Cargar addons desactualizados».")):format(title))
    else
        K.Print((K.L("%s va en el zip de Kaballaddon (carpeta %s). Cierra el juego, ejecuta Instalar.bat de Kaballaddon y vuelve a abrirlo.")):format(title, folder))
    end
end

local function Optional(key, folder, icon, desc)
    local function title() return K.TitleOf(key) end
    K.UPCOMING[#K.UPCOMING + 1] = LiveTitle({
        key = key, icon = icon, desc = desc, folder = folder,
        atlas = (key == "mazmorra") and "Dungeon" or nil,   -- el icono de mazmorra del mapa del juego
        badge = function()
            local st = K.AddOnState(folder)
            if st == "deps" then return K.L("Falta Questie") end
            if st == "disabled" then return K.L("Desactivado") end
            if st == "outdated" then return K.L("Desactualizado") end
            if st == "missing" then return K.L("No instalado") end
            return K.L("No cargado")
        end,
        tutLabel = function()
            local st = K.AddOnState(folder)
            local why = st == "deps" and { "falta Questie", "Questie missing" } or { "no cargado", "not loaded" }
            local t = K.TITLES[key]
            return { "Tutorial de " .. t[1] .. " (" .. why[1] .. ")", t[2] .. " tutorial (" .. why[2] .. ")" }
        end,
        status = function()
            local st, reason = K.AddOnState(folder)
            if st == "deps" then return { K.L("Estado: instalado, pero falta Questie (o está desactivado).") } end
            if st == "disabled" then return { K.L("Estado: instalado pero desactivado.") } end
            if st == "outdated" then return { K.L("Estado: el juego lo marca como desactualizado.") } end
            if st == "missing" then return { K.L("Estado: no está instalado.") } end
            return { (K.L("Estado: no se ha cargado (%s).")):format(tostring(reason or "?")) }
        end,
        actions = function()
            local st = K.AddOnState(folder)
            local list = {
                { text = K.L("Cómo instalarlo"), func = function() InstallHelp(folder, title()) end, keepOpen = true,
                    tip = K.L("Te dice en el chat qué falta y cómo ponerlo.") },
            }
            if st == "disabled" then
                list[#list + 1] = { text = K.L("Activar"), keepOpen = true,
                    func = function()
                        local enable = (C_AddOns and C_AddOns.EnableAddOn) or EnableAddOn
                        if enable then
                            pcall(enable, folder)
                            -- Plan de Mazmorra necesita Plan de Misiones
                            if folder == "PlanDeMazmorra" or folder == "PlanDeEquipo" then pcall(enable, "PlanDeMisiones") end
                        end
                        K.AskReload((K.L("%s activado.")):format(title()))
                    end }
            end
            list[#list + 1] = { text = K.L("Tutorial (cuando se cargue)"), disabled = true }
            return list
        end,
    })
end

Optional("misiones", "PlanDeMisiones", "Interface\\Icons\\INV_Misc_Spyglass_02", {
    "Las misiones cuyas recompensas te convienen y los objetos de misión en las bolsas. Sin Questie no se carga.",
    "Quests whose rewards suit you and quest items in your bags. It doesn't load without Questie.",
})
Optional("mazmorra", "PlanDeMazmorra", "Interface\\Icons\\INV_Misc_Bone_HumanSkull_01", {
    "Mazmorras por nivel, sus misiones, la entrada y el botín. Sin Plan de Misiones y Questie no se carga.",
    "Dungeons by level, their quests, the entrance and the loot. It doesn't load without Quest Plan and Questie.",
})

Optional("equipo", "PlanDeEquipo", "Interface\\Icons\\INV_Chest_Plate06", {
    "Punto lila en la pieza que deberías mejorar y dónde conseguir una mejora. Sin Plan de Misiones y Questie no se carga.",
    "A purple dot on the piece you should improve and where to get an upgrade. It doesn't load without Quest Plan and Questie.",
})

---------------------------------------------------------------------------
-- Ventanas grandes: nunca dos a la vez
---------------------------------------------------------------------------
-- Las ventanas grandes (la de Kaballaddon, los tutoriales, el diario de Oficios...) se registran aquí.
-- Al abrirse una se cierran las demás, y las bienvenidas esperan a que no haya ninguna abierta.
local windows, windowNames = {}, {}
local SweepNames

-- Opción de /kb: dejar varias ventanas abiertas a la vez (de serie, al abrir una se cierran las demás)
function K.MultiWindow() return K.db and K.db.opts and K.db.opts.multiWindow and true or false end

local function HideOthers(shown)
    if SweepNames then SweepNames(true) end
    if shown and K.MultiWindow() then return end
    for f in pairs(windows) do
        if f ~= shown and f:IsShown() then f:Hide() end
    end
end

function K.RegisterWindow(frame)
    if not frame or windows[frame] then return end
    windows[frame] = true
    frame:HookScript("OnShow", function(self) K.Safe("ventanas", HideOthers, self) end)
end

-- Ventanas de los módulos que se crean más tarde: se registran por nombre en cuanto existen
function K.RegisterWindowName(name)
    windowNames[name] = true
    local f = _G[name]
    if f then K.RegisterWindow(f) end
end

-- Registra las ventanas de los módulos que ya existen. Devuelve la que acaba de aparecer abierta, si hay,
-- y cierra las demás (antes eso solo lo hacía el repaso de cada medio segundo: si otro repaso, por ejemplo
-- el de las bienvenidas o el de la ventana emergente de Encargos, la registraba antes, se quedaban las dos).
function SweepNames(noHide)
    local fresh
    for name in pairs(windowNames) do
        local f = _G[name]
        if f and not windows[f] then
            K.RegisterWindow(f)
            if f:IsShown() then fresh = f end
        end
        -- ya registrada: no hace falta volver a buscarla cada medio segundo
        if f and windows[f] then windowNames[name] = nil end
    end
    if fresh and not noHide and not K.MultiWindow() then
        for g in pairs(windows) do if g ~= fresh and g:IsShown() then g:Hide() end end
    end
    return fresh
end
K.SweepWindows = SweepNames

-- Cada medio segundo: si una ventana de un módulo se ha abierto antes de estar registrada, cierra las demás
local function Tick()
    SweepNames()
end

function K.AnyWindowShown()
    SweepNames()
    for f in pairs(windows) do if f:IsShown() then return f end end
    return nil
end

function K.CloseWindows()
    SweepNames()
    HideOthers(nil)
end

---------------------------------------------------------------------------
-- Ventana de aviso propia (nunca las del juego)
---------------------------------------------------------------------------
local BACKDROP = {
    bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = true, tileSize = 16, edgeSize = 12,
    insets = { left = 3, right = 3, top = 3, bottom = 3 },
}
K.BACKDROP = BACKDROP

-- Fondo de las ventanas: la piedra oscura de los cuadros de diálogo del juego, en mosaico, sobre una capa
-- oscura para que no se transparente el mundo por detrás del texto (antes era negro liso).
local DIALOG_BG = "Interface\\FrameGeneral\\UI-Background-Rock"
local DIALOG_BG_OLD = "Interface\\DialogFrame\\UI-DialogBox-Background"
function K.PanelBackground(f, inset)
    inset = inset or 3
    local base = f:CreateTexture(nil, "BACKGROUND", nil, 1)
    base:SetPoint("TOPLEFT", inset, -inset)
    base:SetPoint("BOTTOMRIGHT", -inset, inset)
    base:SetColorTexture(0.02, 0.02, 0.03, 0.55)
    local stone = f:CreateTexture(nil, "BACKGROUND", nil, 2)
    stone:SetPoint("TOPLEFT", inset, -inset)
    stone:SetPoint("BOTTOMRIGHT", -inset, inset)
    local ok, res = pcall(stone.SetTexture, stone, DIALOG_BG, "REPEAT", "REPEAT")
    if not ok or res == false then stone:SetTexture(DIALOG_BG_OLD, "REPEAT", "REPEAT") end
    if stone.SetHorizTile then pcall(stone.SetHorizTile, stone, true) end
    if stone.SetVertTile then pcall(stone.SetVertTile, stone, true) end
    -- más oscura que la del juego, para que el texto se lea bien
    stone:SetVertexColor(0.55, 0.52, 0.48)
    stone:SetAlpha(0.95)
    f.kbBackground = stone
    return stone
end

-- Ventanas hechas con plantillas del juego (BasicFrameTemplateWithInset, en Plan de Misiones, Mazmorra y
-- Equipo): se les quita el fondo y el marco grises del juego y llevan los mismos que K.Panel, para que
-- todas las ventanas de Kaballaddon se vean iguales. El título y la X de cerrar del juego se quedan.
local SKIN_EDGE = {
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    edgeSize = 12,
    insets = { left = 3, right = 3, top = 3, bottom = 3 },
}
function K.SkinFrame(f)
    if not f or f.kbSkinned then return end
    f.kbSkinned = true
    -- fondo, barra del título y marco de la plantilla: todas sus texturas, en cualquier capa (se llama justo
    -- al crear la ventana, así que aún no hay ninguna textura propia que se pudiera quitar sin querer)
    for _, region in ipairs({ f:GetRegions() }) do
        if region.GetObjectType and region:GetObjectType() == "Texture" then
            region:Hide()
            if region.SetAlpha then region:SetAlpha(0) end
        end
    end
    for _, key in ipairs({ "NineSlice", "Inset", "TopTileStreaks", "TitleBg", "Bg" }) do
        local part = f[key]
        if type(part) == "table" and part.Hide then part:Hide() end
    end
    K.PanelBackground(f)
    local edge = CreateFrame("Frame", nil, f, BackdropTemplateMixin and "BackdropTemplate" or nil)
    edge:SetAllPoints()
    if edge.SetBackdrop then
        edge:SetBackdrop(SKIN_EDGE)
        edge:SetBackdropBorderColor(0.83, 0.63, 0.09, 0.95)
    end
    -- el borde no tapa los botones de la ventana
    edge:SetFrameLevel(math.max(0, f:GetFrameLevel()))
    if edge.EnableMouse then edge:EnableMouse(false) end
    f.kbEdge = edge
    -- la X de cerrar del juego, arriba a la derecha como en las demás
    local close = f.CloseButton
    if type(close) == "table" and close.ClearAllPoints then
        close:ClearAllPoints()
        close:SetPoint("TOPRIGHT", -2, -2)
    end
end

function K.Panel(name, w, h, parent)
    local f = CreateFrame("Frame", name, parent or UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    f:SetSize(w, h)
    if f.SetBackdrop then
        f:SetBackdrop(BACKDROP)
        f:SetBackdropColor(0.04, 0.04, 0.06, 0.92)
        f:SetBackdropBorderColor(0.83, 0.63, 0.09, 0.95)
    end
    -- fondo que no deja ver el mundo por detrás del texto, con la textura oscura del juego
    K.PanelBackground(f)
    f:SetClampedToScreen(true)
    return f
end

function K.Text(parent, size, r, g, b, layer)
    local t = parent:CreateFontString(nil, layer or "OVERLAY", "GameFontNormal")
    local font = t:GetFont()
    t:SetFont(font, size or 12, "")
    t:SetTextColor(r or 1, g or 1, b or 1)
    t:SetJustifyH("LEFT")
    t:SetJustifyV("TOP")
    return t
end

function K.Button(parent, label, w, h)
    local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    b:SetSize(w or 110, h or 22)
    b:SetText(label)
    return b
end

local notice
-- K.Notice(texto, textoBoton, funcion): ventana sencilla con dos botones
function K.Notice(text, okText, onOk)
    if not notice then
        notice = K.Panel("KaballaddonNotice", 360, 130)
        notice:SetFrameStrata("DIALOG")
        notice:SetPoint("CENTER", 0, 180)
        notice:EnableMouse(true)
        notice:Hide()
        tinsert(UISpecialFrames, "KaballaddonNotice")
        notice.title = K.Text(notice, 13, 0.83, 0.63, 0.09)
        notice.title:SetPoint("TOPLEFT", 14, -12)
        notice.title:SetText("Kaballaddon")
        notice.text = K.Text(notice, 12)
        notice.text:SetPoint("TOPLEFT", 14, -32)
        notice.text:SetWidth(332)
        notice.ok = K.Button(notice, "", 130)
        notice.ok:SetPoint("BOTTOMRIGHT", notice, "BOTTOM", -4, 12)
        notice.cancel = K.Button(notice, "", 130)
        notice.cancel:SetPoint("BOTTOMLEFT", notice, "BOTTOM", 4, 12)
        notice.cancel:SetScript("OnClick", function() notice:Hide() end)
    end
    notice.text:SetText(text)
    notice:SetHeight(math.max(110, (notice.text:GetStringHeight() or 40) + 80))
    if okText and onOk then
        notice.ok:SetText(okText)
        notice.ok:SetScript("OnClick", function() notice:Hide(); onOk() end)
        notice.ok:Show()
        notice.cancel:SetText(K.L("Más tarde"))
    else
        notice.ok:Hide()
        notice.cancel:SetText(K.L("Vale"))
    end
    notice:Show()
end

-- Aviso de recarga (lo usan los módulos cuando hace falta)
function K.AskReload(text)
    K.Notice((text and (text .. "\n\n") or "") .. K.L("Hay que recargar la interfaz para terminar el cambio."),
        K.L("Recargar ahora"), function() ReloadUI() end)
end

---------------------------------------------------------------------------
-- Comandos
---------------------------------------------------------------------------
local function ModuleKeys()
    local keys = {}
    for _, m in ipairs(K.Modules()) do if not m.core then keys[#keys + 1] = m.key end end
    return table.concat(keys, ", ")
end

local function Report()
    local names = {}
    for _, m in ipairs(K.Modules()) do names[#names + 1] = ("%s %s"):format(m.title, m.version or "?") end
    K.Print((K.L("Kaballaddon %s · idioma %s · módulos: %s")):format(K.VERSION, K.lang, table.concat(names, ", ")))
    if K.Versions then
        local online, seen = K.Versions.Counts()
        K.Print((K.L("compañeros con el addon: %d conectados, %d vistos en 14 días.")):format(online, seen))
    end
    local s = K.db.netStats
    K.Print((K.L("mensajes enviados %d, recibidos %d, en cola %d.")):format(s.sent or 0, s.recv or 0, K.Comm and K.Comm.QueueSize() or 0))
    local b = K.minimapButton
    if b then
        local x, y = b:GetCenter()
        K.Print(("botón del minimapa: %s, ángulo %d, ratón %s, nivel %s/%s, pulsado %s, clic %s"):format(
            b:IsVisible() and "visible" or "oculto", K.db.opts.minimap.angle or 0, tostring(b:IsMouseEnabled()),
            tostring(b:GetFrameStrata()), tostring(b:GetFrameLevel()),
            K.minimapDown and K.Ago(K.minimapDown) or "nunca", K.minimapClick and K.Ago(K.minimapClick) or "nunca"))
    end
    local h = K.db.historyDiag
    if h then K.Print((K.L("último historial: %s")):format(h.summary or "?") .. " (" .. K.Ago(h.t) .. ")") end
    local errs = K.db.errors
    if #errs == 0 then K.Print(K.L("sin errores."))
    else
        K.Print((K.L("errores (%d):")):format(#errs))
        for i = math.max(1, #errs - 4), #errs do
            local e = errs[i]
            K.Print(("  [%s] %s x%d · %s"):format(e.where, e.err, e.n or 1, K.Ago(e.t)))
        end
    end
    for _, m in ipairs(K.Modules()) do
        if m.report then K.Safe("informe " .. m.key, m.report) end
    end
end
K.Report = Report

local ALIAS = { news = "novedades", novedad = "novedades", versions = "versiones", version = "versiones",
    options = "opciones", config = "opciones", history = "historial", report = "informe",
    guide = "tutorial", guia = "tutorial", ["guía"] = "tutorial",
    language = "idioma", lang = "idioma", help = "ayuda", reload = "recargar" }

function K.Slash(msg)
    if not K.db then return end
    msg = (msg or ""):gsub("^%s+", ""):gsub("%s+$", "")
    local cmd, arg = msg:match("^(%S*)%s*(.-)$")
    local low = (cmd or ""):lower()
    low = ALIAS[low] or low
    if low == "" then K.ToggleMain()
    elseif low == "novedades" then K.ShowMain("news")
    elseif low == "versiones" then K.ShowMain("versions"); K.Versions.Ask(true)
    elseif low == "opciones" then K.ShowMain("options")
    elseif low == "tutorial" then K.ShowTutorial(1)
    elseif low == "historial" then K.History.Check(arg:lower() == "prueba" or arg:lower() == "test")
    elseif low == "calendario" or low == "calendar" then
        local a = arg:lower()
        if a == "prueba" or a == "test" then K.Calendar.Test()
        elseif a == "borrar" or a == "clean" then K.Calendar.Clean()
        elseif a == "editar" or a == "edit" then K.Calendar.Edit()
        elseif a == "titulo" or a == "título" or a == "title" then K.Calendar.Title()
        else K.Calendar.Check() end
    elseif low == "informe" then K.Safe("informe", Report)
    elseif low == "recargar" then ReloadUI()
    elseif low == "raton" or low == "ratón" then
        -- diagnóstico: dónde está el ratón para el juego y qué hay debajo
        local x, y = GetCursorPosition()
        local s = UIParent:GetEffectiveScale()
        local names = {}
        local foci = (GetMouseFoci and GetMouseFoci()) or (GetMouseFocus and { GetMouseFocus() }) or {}
        for _, f in ipairs(foci) do names[#names + 1] = (f.GetName and f:GetName()) or tostring(f) end
        K.Print(("ratón: %.0f, %.0f (pantalla %.0f x %.0f, escala %.2f) · debajo: %s"):format(
            x / s, y / s, GetScreenWidth(), GetScreenHeight(), s, #names > 0 and table.concat(names, ", ") or "nada"))
        local b = K.minimapButton
        if b then
            local bx, by = b:GetCenter()
            local bs = b:GetEffectiveScale() / s
            K.Print(("botón de la caballa: %.0f, %.0f"):format((bx or 0) * bs, (by or 0) * bs))
        end
    elseif low == "idioma" then
        local a = arg:lower()
        local choice = (a == "es" or a == "español") and "es" or ((a == "en" or a == "english") and "en") or "auto"
        K.SetLanguage(choice)
        K.Print((K.L("idioma: %s.")):format(choice == "auto" and (K.lang .. " (auto)") or choice))
        if K.RefreshMain then K.RefreshMain() end
    elseif low == "ayuda" then
        K.Print(K.L("/kb · tutorial · novedades · versiones · opciones · calendario [prueba|editar|titulo|borrar] · historial · informe · idioma es|en|auto · <módulo> <orden>"))
    else
        local m = K.Module(low)
        if m and not m.core then
            if arg == "" then K.ShowMain("mod:" .. m.key)
            elseif m.slash then K.Safe("orden " .. m.key, m.slash, arg)
            elseif m.open then K.Safe("abrir " .. m.key, m.open) end
        else
            local upcoming
            for _, u in ipairs(K.UPCOMING) do if u.key == low then upcoming = u end end
            if upcoming then K.ShowMain("mod:" .. upcoming.key); return end
            K.Print((K.L("no conozco el módulo \"%s\". Módulos: %s")):format(cmd, ModuleKeys()))
        end
    end
end

SLASH_KABALLADDON1 = "/kb"
SLASH_KABALLADDON2 = "/kaballaddon"
SlashCmdList.KABALLADDON = function(msg) K.Safe("orden", K.Slash, msg) end

---------------------------------------------------------------------------
-- Arranque
---------------------------------------------------------------------------
K.On("ADDON_LOADED", function(name)
    if name == ADDON then K.InitDB() end
end)

K.On("PLAYER_LOGIN", function()
    if not K.db then K.InitDB() end
    K.Safe("red", K.Comm.Init)
    K.Safe("versiones", K.Versions.Init)
    K.Safe("botón", K.BuildMinimapButton)
    K.Print((K.L("v%s cargado. /kb para abrirlo.")):format(K.VERSION))
    -- tutorial, novedades y bienvenidas de los módulos, de una en una
    K.After(3, function() K.Safe("bienvenidas", K.StartIntros) end)
    -- las ventanas de los módulos se crean al abrirlas: se registran en cuanto existen
    if C_Timer and C_Timer.NewTicker then C_Timer.NewTicker(0.5, function() K.Safe("ventanas", Tick) end) end
end)
