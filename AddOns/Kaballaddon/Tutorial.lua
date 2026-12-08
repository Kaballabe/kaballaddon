-- Kaballaddon: el tutorial y el orden de las ventanas al entrar.
--   * Tutorial de 7 páginas, con dibujos (Media\tut_<página>_<es|en>.tga). Sale al entrar hasta que
--     se marca "No volver a mostrar" (para toda la cuenta). /kb tutorial lo vuelve a abrir.
--   * Ventanas de bienvenida en fila (K.Intro): primero el tutorial de Kaballaddon, después las
--     novedades y después lo de cada módulo (por ejemplo, el tutorial de Plan de Oficios).
--     Cada una sale cuando se cierra la anterior, así nunca salen varias a la vez.
local ADDON, K = ...
local L = function(s) return K.L(s) end

local MEDIA = "Interface\\AddOns\\Kaballaddon\\Media\\"
K.MEDIA = MEDIA

---------------------------------------------------------------------------
-- Ventanas de bienvenida en fila
---------------------------------------------------------------------------
local intros, started = {}, false

-- K.Intro(prioridad, fn): fn enseña su ventana y la devuelve (o nil si no hay nada que enseñar)
function K.Intro(priority, fn)
    intros[#intros + 1] = { p = priority, fn = fn }
end

local function RunNext()
    -- si hay una ventana grande abierta (por ejemplo, la has abierto tú), se espera a que se cierre
    if K.introHold or K.AnyWindowShown() then K.After(1, RunNext) return end
    table.sort(intros, function(a, b) return a.p < b.p end)
    while #intros > 0 do
        local it = table.remove(intros, 1)
        local frame = K.Safe("bienvenida", it.fn)
        if frame and frame.IsShown and frame:IsShown() then
            local done = false
            frame:HookScript("OnHide", function()
                if done then return end
                done = true
                K.After(0.4, RunNext)
            end)
            return
        end
    end
end

function K.StartIntros()
    if started then return end
    started = true
    RunNext()
end

---------------------------------------------------------------------------
-- Páginas
---------------------------------------------------------------------------
local PAGES = {
    {
        img = "welcome",
        title = { "Bienvenido a Kaballaddon", "Welcome to Kaballaddon" },
        text = {
            "Es el addon de la hermandad Kaballabe: un solo addon con todo lo que vamos haciendo para la hermandad.\n\nCada apartado es un módulo. Trae Plan de Oficios (profesiones, nodos, precios), Plan de Encargos (el tablón de la hermandad), Plan de Misiones y Plan de Mazmorra (misiones y mazmorras que te convienen; necesitan Questie). Al final de este tutorial puedes abrir el tutorial de cada módulo.",
            "It's the Kaballabe guild addon: one addon with everything we build for the guild.\n\nEach feature is a module. It has Profession Plan (professions, nodes, prices), Request Plan (the guild board), Quest Plan and Dungeon Plan (quests and dungeons that suit you; need Questie). At the end of this tutorial you can open each module's own tutorial.",
        },
    },
    {
        img = "button",
        title = { "El botón de la caballa", "The mackerel button" },
        text = {
            "En el borde del minimapa está la caballa. |cffffd100Clic|r: abre Kaballaddon. |cffffd100Clic derecho|r: el menú de los módulos (por ejemplo, abrir el plan de Plan de Oficios). |cffffd100Arrástrala|r para moverla.\n\nSi lleva una |cffff3333!|r roja, hay novedades sin ver o alguien tiene una versión más nueva. Se puede ocultar en Opciones.",
            "The mackerel sits on the edge of the minimap. |cffffd100Click|r: opens Kaballaddon. |cffffd100Right-click|r: the modules menu (for example, opening the Profession Plan plan). |cffffd100Drag|r it to move it.\n\nA red |cffff3333!|r means there's news you haven't seen or someone has a newer version. You can hide it in Options.",
        },
    },
    {
        img = "news",
        title = { "Novedades", "What's new" },
        text = {
            "Cada vez que entres con una versión nueva, sale sola esta ventana con lo que ha cambiado en cada módulo: |cff33ff99Nuevo|r, |cff66ccffMejora|r y |cffff9933Arreglo|r.\n\nSiempre puedes volver a verlas con |cffffd100/kb novedades|r. Si no quieres que salga sola, márcalo en la ventana o en Opciones.",
            "Every time you log in with a new version, this window shows up by itself with what changed in each module: |cff33ff99New|r, |cff66ccffImproved|r and |cffff9933Fixed|r.\n\nYou can always see it again with |cffffd100/kb news|r. If you don't want it to pop up, tick it in the window or in Options.",
        },
    },
    {
        img = "versions",
        title = { "Versiones", "Versions" },
        text = {
            "Al entrar, el addon compara versiones con el resto de la hermandad. Si alguien tiene una más nueva, te avisa en el chat: pídesela a quien reparte el addon.\n\nEn la pestaña |cffffd100Versiones|r ves quién tiene qué. En rojo, lo que va atrasado; también sale quien sigue con el Plan de Oficios antiguo.",
            "On login the addon compares versions with the rest of the guild. If someone has a newer one, you get a message in chat: ask whoever shares the addon.\n\nThe |cffffd100Versions|r tab shows who has what. Red means out of date; it also lists anyone still on the old Profession Plan.",
        },
    },
    {
        img = "modules",
        title = { "Cada módulo, su página", "A page for each module" },
        text = {
            "A la izquierda de la ventana de Kaballaddon está cada módulo. Su página tiene lo básico: abrirlo, su tutorial, si sale su botón en el minimapa y sus ajustes de sí o no. Lo demás está dentro de cada plan.\n\nEn |cffffd100Opciones|r activas o desactivas módulos y cambias el idioma. Si algo falla, |cffffd100/kb informe|r dice qué ha pasado.",
            "Each module is listed on the left of the Kaballaddon window. Its page has the basics: open it, its tutorial, whether its minimap button shows and its yes/no settings. Everything else lives inside each plan.\n\nIn |cffffd100Options|r you turn modules on or off and change the language. If something breaks, |cffffd100/kb report|r says what happened.",
        },
    },
    {
        img = "requests",
        title = { "Plan de Encargos", "Request Plan" },
        text = {
            "Un tablón de la hermandad para pedir lo que haga falta: fabricar algo, conseguir materiales o ayuda en una mazmorra o una misión (/kb encargos).\n\nLe sale solo a quien puede hacerlo, el primero que lo coge se lo queda y, al recibirlo, puedes darle propina. Se guarda en el calendario de la hermandad, así se ve aunque quien lo pidió no esté conectado.",
            "A guild board to ask for whatever you need: crafting something, getting materials or help in a dungeon or a quest (/kb encargos).\n\nIt only pops up for whoever can do it, the first to take it gets it and, when you receive it, you can give a tip. It's stored in the guild calendar, so it shows up even when whoever asked is offline.",
        },
    },
    {
        final = true,
        title = { "¡Listo! Elige cómo empezar", "All set! Choose how to start" },
        text = {
            "Abajo tienes el tutorial de cada módulo: al cerrarlo vuelves aquí.\n\nEste tutorial sale al entrar hasta que marques |cffffd100No volver a mostrar|r; |cffffd100/kb tutorial|r lo vuelve a abrir. La caballa del minimapa (o |cffffd100/kb|r) abre todo.",
            "Below is each module's tutorial: when you close it you come back here.\n\nThis tutorial shows on login until you tick |cffffd100Don't show again|r; |cffffd100/kb tutorial|r opens it again. The minimap mackerel (or |cffffd100/kb|r) opens everything.",
        },
    },
}
K.TUTORIAL_PAGES = #PAGES

local function Pick(pair) return (K.lang == "es") and pair[1] or (pair[2] or pair[1]) end

---------------------------------------------------------------------------
-- Ventana
---------------------------------------------------------------------------
local tut

local function Build()
    local f = K.Panel("KaballaddonTutorial", 480, 500)
    f:SetFrameStrata("DIALOG")
    f:SetPoint("CENTER", 0, 30)
    f:EnableMouse(true)
    f:SetMovable(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", function(self) if not InCombatLockdown() then self:StartMoving() end end)
    f:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
    f:Hide()
    tinsert(UISpecialFrames, "KaballaddonTutorial")
    f.logo = f:CreateTexture(nil, "ARTWORK")
    f.logo:SetSize(48, 24)
    f.logo:SetPoint("TOPLEFT", 12, -9)
    f.logo:SetTexture(MEDIA .. "logo_fish")
    f.head = K.Text(f, 14, 0.83, 0.63, 0.09)
    f.head:SetPoint("LEFT", f.logo, "RIGHT", 6, 0)
    f.count = K.Text(f, 11, 0.6, 0.6, 0.6)
    f.count:SetPoint("TOPRIGHT", -34, -14)
    f.close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    f.close:SetPoint("TOPRIGHT", -2, -2)
    f.img = f:CreateTexture(nil, "ARTWORK")
    f.img:SetSize(448, 224)
    f.img:SetPoint("TOP", 0, -40)
    f.title = K.Text(f, 15, 1, 0.82, 0.1)
    f.text = K.Text(f, 12, 0.92, 0.92, 0.92)
    f.text:SetWidth(448)
    f.text:SetSpacing(2)
    f.hide = CreateFrame("CheckButton", nil, f, "UICheckButtonTemplate")
    f.hide:SetSize(24, 24)
    f.hide:SetPoint("BOTTOMLEFT", 12, 10)
    f.hide.label = K.Text(f, 11, 0.8, 0.8, 0.8)
    f.hide.label:SetPoint("LEFT", f.hide, "RIGHT", 2, 0)
    f.hide:SetScript("OnClick", function(self) K.db.tutorialHide = self:GetChecked() and true or false end)
    f.prev = K.Button(f, "", 100)
    f.prev:SetPoint("BOTTOMRIGHT", -118, 12)
    f.prev:SetScript("OnClick", function() K.ShowTutorial(f.page - 1) end)
    f.next = K.Button(f, "", 100)
    f.next:SetPoint("BOTTOMRIGHT", -12, 12)
    f.next:SetScript("OnClick", function()
        if f.page >= #PAGES then f:Hide() else K.ShowTutorial(f.page + 1) end
    end)
    -- botones de la última página (se rellenan al enseñarla)
    f.choices = {}
    f:SetScript("OnHide", function() K.db.tutorialSeen = true end)
    K.RegisterWindow(f)
    tut = f
end

-- Abre el tutorial de un módulo; al cerrarlo se vuelve a la última página de este
local returning = {}
function K.OpenModuleTutorial(key)
    local m = K.Module(key)
    if not (m and m.tutorial) then return end
    local f = K.Safe("tutorial " .. key, m.tutorial)
    if not (f and f.HookScript) then return end
    K.RegisterWindow(f)
    if tut and tut:IsShown() then tut:Hide() end
    K.introHold = true
    if not returning[f] then
        returning[f] = { active = false }
        f:HookScript("OnHide", function()
            local r = returning[f]
            if r.active then
                r.active = false
                K.After(0.3, function()
                    K.introHold = false
                    -- solo si no se ha abierto otra ventana mientras tanto
                    if not K.AnyWindowShown() then K.ShowTutorial(#PAGES) end
                end)
            end
        end)
    end
    returning[f].active = true
end

-- Lista de botones de la última página
local function Choices()
    local list = {}
    local seen = {}
    for _, m in ipairs(K.Modules()) do
        if not m.core and m.tutorial then
            local key = m.key
            local t = K.TITLES[m.key] or { m.title, m.title }
            list[#list + 1] = { label = { "Tutorial de " .. t[1], t[2] .. " tutorial" }, func = function() K.OpenModuleTutorial(key) end }
            seen[m.key] = true
        end
    end
    for _, u in ipairs(K.UPCOMING) do
        if not seen[u.key] then
            local label = u.tutLabel and K.Safe("tutorial " .. u.key, u.tutLabel) or { "Tutorial de " .. (K.TITLES[u.key] or { u.title })[1] .. " (pronto)", (K.TITLES[u.key] or { u.title, u.title })[2] .. " tutorial (soon)" }
            list[#list + 1] = { label = label, disabled = true }
        end
    end
    list[#list + 1] = { label = { "Ver las novedades", "See what's new" }, func = function() K.ShowMain("news") end }
    list[#list + 1] = { label = { "Empezar a jugar", "Start playing" }, func = function() tut:Hide() end }
    return list
end

function K.ShowTutorial(page)
    if not tut then Build() end
    page = math.max(1, math.min(#PAGES, page or 1))
    local f, pg = tut, PAGES[page]
    f.page = page
    f.head:SetText("Kaballaddon · " .. (K.lang == "es" and "Tutorial" or "Tutorial"))
    f.count:SetText(("%d / %d"):format(page, #PAGES))
    f.title:ClearAllPoints()
    if pg.img then
        f.img:SetTexture(MEDIA .. ("tut_%s_%s"):format(pg.img, K.lang == "es" and "es" or "en"))
        f.img:Show()
        f.title:SetPoint("TOPLEFT", 16, -274)
    else
        f.img:Hide()
        f.title:SetPoint("TOPLEFT", 16, -48)
    end
    f.title:SetText(Pick(pg.title))
    f.text:ClearAllPoints()
    f.text:SetPoint("TOPLEFT", f.title, "BOTTOMLEFT", 0, -8)
    f.text:SetText(Pick(pg.text))
    local list = pg.final and Choices() or {}
    -- los botones de elegir van debajo del texto
    local y = -48 - 30 - (f.text:GetStringHeight() or 60) - 24
    for i, c in ipairs(list) do
        local b = f.choices[i]
        if not b then
            b = K.Button(f, "", 300, 28)
            f.choices[i] = b
        end
        b:ClearAllPoints()
        b:SetPoint("TOP", 0, y - (i - 1) * 36)
        b:SetText(Pick(c.label))
        b:SetEnabled(not c.disabled)
        b:SetScript("OnClick", function() if c.func then K.Safe("tutorial", c.func) end end)
        b:Show()
    end
    for i = #list + 1, #f.choices do f.choices[i]:Hide() end
    f.hide:SetChecked(K.db.tutorialHide and true or false)
    f.hide.label:SetText(L("No volver a mostrar"))
    f.prev:SetText(L("Anterior"))
    f.prev:SetEnabled(page > 1)
    f.next:SetText(page >= #PAGES and L("Cerrar") or L("Siguiente"))
    f:Show()
    return f
end

-- Al entrar: el tutorial va el primero, y después las novedades
K.Intro(10, function()
    if K.db.tutorialHide then return nil end
    return K.ShowTutorial(1)
end)

K.Intro(20, function()
    if #K.PendingNews() == 0 then return nil end
    K.UpdateBadge()
    if not K.db.opts.autoNews then return nil end
    K.ShowMain("news")
    return KaballaddonMain
end)
