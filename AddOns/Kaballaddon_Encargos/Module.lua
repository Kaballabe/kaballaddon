-- Plan de Encargos: arranque y registro en Kaballaddon (página de inicio, menú, órdenes y novedades).
local ADDON, ns = ...
local K = Kaballaddon
local L = function(s) return ns.L(s) end

local function Counts()
    local forMe, mine, taken, open = 0, 0, 0, 0
    for _, r in pairs(ns.db.reqs) do
        local active = r.state == "ab" and ns.Status(r) ~= "caducado" and not r.gone
        if active then
            open = open + 1
            if ns.ForMe(r) and not ns.db.dismissed[r.code] then forMe = forMe + 1 end
            if ns.IsMine(r) then mine = mine + 1 end
            if ns.HasTaken(r, ns.Me()) then taken = taken + 1 end
        end
    end
    return forMe, mine, taken, open
end

local function Report()
    local forMe, mine, taken, open = Counts()
    local n = 0
    for _ in pairs(ns.db.reqs) do n = n + 1 end
    ns.Print((L("versión %s · encargos conocidos %d (abiertos %d) · para ti %d · tuyos %d · cogidos %d")):format(ns.VERSION, n, open, forMe, mine, taken))
    ns.Print((L("último repaso del calendario: %s · ventana emergente: %s · propinas pendientes: %d")):format(
        ns.db.lastSync and K.Ago(ns.db.lastSync) or L("nunca"), ns.db.opts.popup and L("sí") or L("no"), #ns.db.tips))
end

local function Slash(msg)
    local cmd = (msg or ""):lower():match("^(%S*)")
    if cmd == "" or cmd == "tablon" or cmd == "tablón" or cmd == "board" then ns.ToggleBoard()
    elseif cmd == "nuevo" or cmd == "new" then ns.ShowForm()
    elseif cmd == "repasar" or cmd == "sync" then
        ns.Print(L("repasando el calendario..."))
        ns.Sync(function(n) if n then ns.Print((L("calendario repasado: %d encargos.")):format(n)) end end)
    elseif cmd == "tutorial" then ns.ShowTutorial()
    elseif cmd == "informe" or cmd == "report" then Report()
    else ns.Print(L("/kb encargos · nuevo · repasar · tutorial · informe")) end
end

K.RegisterModule({
    key = "encargos", title = "Plan de Encargos", folder = ADDON, version = ns.VERSION,
    icon = "Interface\\Icons\\INV_Letter_15",
    desc = {
        "Tablón de la hermandad para pedir lo que haga falta (fabricar, materiales, ayuda). Va en el calendario: se ve aunque no estés.",
        "Guild board to ask for anything (crafting, materials, help). It lives in the guild calendar: it shows even when you're offline.",
    },
    status = function()
        local forMe, mine, taken, open = Counts()
        return {
            (L("Abiertos: %d · para ti: %d · tuyos: %d · cogidos por ti: %d")):format(open, forMe, mine, taken),
            (L("Último repaso del calendario: %s")):format(ns.db.lastSync and K.Ago(ns.db.lastSync) or L("nunca")),
        }
    end,
    actions = function()
        return {
            { text = L("Abrir el tablón"), func = function() ns.ShowBoard() end },
            { text = L("Tutorial de Plan de Encargos"), func = function() ns.ShowTutorial() end },
            { text = ns.db.opts.popup and L("Ventana emergente: sí") or L("Ventana emergente: no"), keepOpen = true,
                func = function()
                    ns.db.opts.popup = not ns.db.opts.popup
                    if K.RefreshMain then K.RefreshMain() end
                end,
                tip = L("Si sale una ventana cuando hay un encargo que puedes hacer tú. El aviso en el chat sale siempre.") },
        }
    end,
    tutorial = function() return ns.ShowTutorial() end,
    open = function() ns.ShowBoard() end,
    -- para otros módulos (Plan de Equipo): abre «Nuevo encargo» ya rellenado
    -- { type = "fab", item = id, label, prof = línea, target = nombre, note, slots = {t=, s=, d=}, lv = nivel }
    request = function(pre)
        pre = pre or {}
        ns.ShowForm(pre.type or "fab", pre)
    end,
    slash = Slash,
    report = Report,
    menu = function()
        return {
            { text = L("Tablón de encargos"), func = function() ns.ShowBoard() end },
            { text = L("Nuevo encargo"), func = function() ns.ShowForm() end },
        }
    end,
    changelog = {
        {
            v = "1.1.1", d = "2026-12-15",
            items = {
                { "M", "En la lista de AddOns sale como «Plan de Encargos», dentro de Kaballaddon, sin repetir «Kaballaddon ·» delante.", "In the AddOns list it shows as \"Request Plan\" under Kaballaddon, without repeating \"Kaballaddon ·\" in front." },
            },
        },
        {
            v = "1.1.0", d = "2026-12-08",
            items = {
                { "N", "Los encargos de grupo usan el rol de tu build (Plan de Misiones): la ventana emergente solo sale si queda plaza para tu rol, y al cogerlo tu rol va marcado en verde y los roles llenos salen apagados.",
                    "Group requests use your build's role (Quest Plan): the popup only shows if there's a free slot for your role, and when taking it your role is marked green and full roles are greyed out." },
                { "N", "Plan de Mazmorra puede abrir «Nuevo encargo» de grupo ya rellenado: mazmorra, nivel mínimo y plazas por rol.",
                    "Dungeon Plan can open a filled-in group «New request»: dungeon, minimum level and slots per role." },
            },
        },
        {
            v = "1.0.1", d = "2026-12-08",
            items = {
                { "A", "En inglés, el tutorial y la página se llaman Request Plan.",
                    "In Spanish, the tutorial and the page are called Plan de Encargos." },
            },
        },
        {
            v = "1.0.0", d = "2026-12-06",
            items = {
                { "N", "Plan de Encargos: el tablón de la hermandad. Pide que te fabriquen algo, conseguir materiales, o gente para una mazmorra o una misión, y cada encargo queda en el calendario de la hermandad.",
                    "Request Plan: the guild board. Ask for crafts, materials, or people for a dungeon or a quest, and each request stays in the guild calendar." },
                { "N", "Te sale una ventana solo con los encargos que puedes hacer tú (profesión, nivel o a tu nombre). El primero que lo coge se lo queda; los demás quedan en espera.",
                    "A window pops up only with requests you can do (profession, level or addressed to you). The first to take it gets it; the rest wait in line." },
                { "N", "Tutorial de 4 páginas con dibujos: el tablón, pedir, coger y entregar con propina. Se abre desde el tutorial de Kaballaddon o desde la página del módulo.",
                    "4-page tutorial with drawings: the board, asking, taking, and delivering with a tip. Opens from the Kaballaddon tutorial or the module page." },
                { "N", "Hecho, Recibido y propina: quien lo hizo avisa, quien lo pidió lo cierra y puede dar 1, 5, 10 de oro u otra cantidad por comercio o por correo.",
                    "Done, Received and tip: whoever did it says so, whoever asked closes it and can give 1, 5, 10 gold or another amount by trade or mail." },
            },
        },
    },
})

---------------------------------------------------------------------------
-- Arranque
---------------------------------------------------------------------------
local f = CreateFrame("Frame")
f:RegisterEvent("ADDON_LOADED")
f:RegisterEvent("PLAYER_LOGIN")
f:SetScript("OnEvent", function(_, event, name)
    if event == "ADDON_LOADED" and name == ADDON then
        K.Safe("encargos base", ns.InitDB)
    elseif event == "PLAYER_LOGIN" then
        if not ns.db then K.Safe("encargos base", ns.InitDB) end
        K.Safe("encargos red", ns.InitNet)
        K.Safe("encargos eventos", ns.InitEvents)
        SLASH_KBENCARGOS1 = "/encargos"
        SlashCmdList.KBENCARGOS = function(msg) K.Safe("encargos orden", Slash, msg) end
        -- al entrar: preguntar a los conectados y repasar el calendario; después, la ventana emergente
        K.After(6, function()
            if IsInGuild and IsInGuild() then K.Comm.Send("e", "Q", {}) end
        end)
        K.After(9, function()
            ns.Sync(function() K.After(1, function() ns.ShowPopupSoon() end) end)
        end)
        local function Every()
            K.After(600, function()
                local inside = false
                if IsInInstance then local ok, v = pcall(IsInInstance); inside = ok and v end
                if not inside then ns.Sync() end
                Every()
            end)
        end
        Every()
    end
end)
