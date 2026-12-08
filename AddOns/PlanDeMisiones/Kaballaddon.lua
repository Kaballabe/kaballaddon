local ADDON, ns = ...
local L = ns.L

-- Plan de Misiones as a Kaballaddon module (the Kaballabe guild hub). Plan de Mazmorra registers itself
-- as a second module from its own folder (PlanDeMazmorra\Kaballaddon.lua).
-- Only does something when Kaballaddon is installed; without it the addon works exactly as before.
--   * Its page in the Kaballaddon window (/kb misiones) with shortcuts and status
--   * Entries in the mackerel's right-click menu, release notes, versions shared with the guild
--   * Its windows join Kaballaddon's "never two big windows at once" rule
--   * Its tutorial is offered at the end of the Kaballaddon tutorial

local K = rawget(_G, "Kaballaddon")
if type(K) ~= "table" or type(K.RegisterModule) ~= "function" then return end
ns.K = K

local function Es() return ns.GetLang() == "esES" end
local function T(es, en) return Es() and es or en end
local function YesNo(v) return v and T("sí", "yes") or T("no", "no") end
local function Refresh() if K.RefreshMain then K.RefreshMain() end end

local function OpenTab(tab)
    ns.char.tab = tab
    local ui = ns.CreateUI()
    if ui:IsShown() then
        ui:SyncWidgets()
        ns.Refresh()
    else
        ui:Show()
    end
end

local function QuestieLine()
    if not ns.HasQuestie() then
        return T("|cffff6060Questie: sin datos|r (falta Questie o QuestieDB, o aún no ha cargado)",
            "|cffff6060Questie: no data|r (Questie or QuestieDB missing, or not loaded yet)")
    end
    return T("Questie: cargado", "Questie: loaded") .. " · " ..
        (ns.IsQuestieQuiet() and T("discreto (sin iconos)", "quiet (no icons)") or T("normal", "normal"))
end

local function IndexLine()
    if ns.index.ready then
        local n = 0
        for _ in pairs(ns.index.rewardsByQuest) do n = n + 1 end
        return (T("Base de datos lista: %d misiones con recompensa", "Database ready: %d quests with rewards")):format(n)
    end
    return (T("Leyendo la base de datos de Questie... %d%%", "Reading Questie's database... %d%%")):format(math.floor((ns.index.progress or 0) * 100))
end

local function Report()
    local tomtom = rawget(_G, "TomTom") and true or false
    local p = function(s) K.Print(s, "Plan de Misiones") end
    p((T("versión %s · %s", "version %s · %s")):format(ns.VERSION, QuestieLine()))
    p(IndexLine())
    p((T("puntos en bolsas: %s · flecha: %s · catalejo: %s (ángulo %d%s) · tutorial visto: %s",
        "bag dots: %s · arrow: %s · spyglass: %s (angle %d%s) · tutorial seen: %s")):format(
        YesNo(PlanDeMisionesDB.bagDots), tomtom and "TomTom" or T("chincheta del mapa", "map pin"),
        YesNo(not PlanDeMisionesDB.minimap.hide), math.floor(PlanDeMisionesDB.minimap.angle or 0),
        PlanDeMisionesDB.minimap.moved and T(", movido", ", moved") or "", YesNo(PlanDeMisionesDB.tutorialSeen)))
end

K.RegisterModule({
    key = "misiones", title = "Plan de Misiones", folder = ADDON, version = ns.VERSION,
    -- Kaballaddon > Opciones > Quitar: Questie vuelve a enseñar sus iconos
    remove = function() ns.PrepareRemoval() end,
    icon = "Interface\\Icons\\INV_Misc_Spyglass_02",
    desc = {
        "Las misiones cuyas recompensas te convienen (equipo para tu clase, reputación, rarezas) y los pasos de las cadenas. Usa Questie.",
        "Quests whose rewards suit you (gear for your class, reputation, rare items) and the steps of quest chains. Uses Questie.",
    },
    status = function()
        return { QuestieLine(), IndexLine() }
    end,
    actions = function()
        return {
            { text = T("Abrir Plan de Misiones", "Open Quest Plan"), func = function() OpenTab(ns.char.tab or "GEAR") end,
                tip = T("Las misiones que te convienen: equipo, reputación y recompensas raras.", "Quests that suit you: gear, reputation and rare rewards.") },
            { text = T("Tutorial de Plan de Misiones", "Quest Plan tutorial"), func = function() ns.ShowTutorial(1) end },
            { text = T("Puntos en las bolsas: ", "Bag dots: ") .. YesNo(PlanDeMisionesDB.bagDots), keepOpen = true,
                func = function()
                    PlanDeMisionesDB.bagDots = not PlanDeMisionesDB.bagDots
                    if ns.Bags then ns.Bags.Update() end
                    if ns.UI and ns.UI.SyncWidgets then ns.UI:SyncWidgets() end
                    Refresh()
                end,
                tip = T("Verde: tienes su misión. Rojo: objeto de misión sin misión activa. Amarillo: empieza una misión.",
                    "Green: you have its quest. Red: quest item with no active quest. Yellow: starts a quest.") },
            { text = T("Questie discreto: ", "Quiet Questie: ") .. YesNo(ns.IsQuestieQuiet()), keepOpen = true,
                disabled = not ns.HasQuestie(),
                func = function()
                    ns.ToggleQuietQuestie()
                    if ns.UI and ns.UI.SyncWidgets then ns.UI:SyncWidgets() end
                    Refresh()
                end,
                tip = T("Deja Questie solo como base de datos: sin iconos en el mapa, rastreador ni botón. Pide recargar la interfaz.",
                    "Keeps Questie only as a database: no map icons, tracker or button. Asks to reload the interface.") },
            { text = T("Botón en el minimapa: ", "Minimap button: ") .. YesNo(not PlanDeMisionesDB.minimap.hide), keepOpen = true,
                func = function()
                    ns.SetMinimapShown(PlanDeMisionesDB.minimap.hide and true or false)
                    Refresh()
                end,
                tip = T("Con Kaballaddon puedes abrirlo todo desde la caballa y quitar este botón.",
                    "With Kaballaddon you can open everything from the mackerel and hide this button.") },
        }
    end,
    tutorial = function() return ns.ShowTutorial(1) end,
    open = function() ns.ToggleUI() end,
    slash = function(msg)
        if SlashCmdList.PLANDEMISIONES then SlashCmdList.PLANDEMISIONES(msg or "") end
    end,
    report = Report,
    menu = function()
        return {
            { text = T("Misiones que te convienen", "Quests that suit you"), func = function() OpenTab(ns.char.tab or "GEAR") end },
        }
    end,
    changelog = {
        {
            v = "1.8.3", d = "2026-12-08",
            items = {
                { "M", "En su página de Kaballaddon, \"Catalejo del minimapa\" pasa a llamarse \"Botón en el minimapa\".",
                    "On its Kaballaddon page, \"Minimap spyglass\" is now \"Minimap button\"." },
            },
        },
        {
            v = "1.8.2", d = "2026-12-08",
            items = {
                { "M", "En las cadenas, el detalle ya no repite \"Siguiente:\" abajo: el paso que toca ya va marcado en la lista de la cadena.",
                    "In chains, the tooltip no longer repeats \"Next:\" at the bottom: the current step is already marked in the chain list." },
            },
        },
        {
            v = "1.8.1", d = "2026-12-08",
            items = {
                { "A", "El icono de mazmorra del botón del minimapa (Plan de Mazmorra) ocupa todo el botón.",
                    "The dungeon icon on the minimap button (Dungeon Plan) fills the whole button." },
            },
        },
        {
            v = "1.8.0", d = "2026-12-08",
            items = {
                { "N", "Eliges el nivel para el que buscar misiones con - / + junto a «Nivel» (Mayús: de 5 en 5); «Mi nivel» vuelve al tuyo.",
                    "Pick the level to search quests for with - / + next to «Level» (Shift: 5 at a time); «My level» goes back to yours." },
            },
        },
        {
            v = "1.7.3", d = "2026-12-08",
            items = {
                { "M", "El idioma se elige solo en Kaballaddon (Opciones o /kb idioma): fuera el botón ES | EN de la ventana.",
                    "The language is chosen only in Kaballaddon (Options or /kb idioma): the window's ES | EN button is gone." },
                { "M", "El botón Desinstalar se va de la ventana: ahora se quita desde Kaballaddon > Opciones > Módulos (Questie recupera sus iconos).",
                    "The Uninstall button leaves the window: remove it from Kaballaddon > Options > Modules (Questie gets its icons back)." },
            },
        },
        {
            v = "1.7.2", d = "2026-12-08",
            items = {
                { "M", "Clic en una misión: el TomTom va al siguiente paso que te toca. En una cadena, al paso en el que vas (no al principio): a quien lo da si aún no lo tienes, a sus objetivos si ya está en tu registro, o a la entrega si ya está completa. El chat te dice qué paso es (por ejemplo «Paso 12/15: coger ...»). Clic derecho: la entrega de la misión de la lista, como antes.",
                    "Click a quest: TomTom goes to the next step you have to do. In a chain, the step you are on (not the start): its giver if you don't have it yet, its objectives if it's in your log, or the turn-in if it's complete. Chat says which step it is (e.g. «Step 12/15: pick up ...»). Right-click: the listed quest's turn-in, as before." },
                { "M", "Al pasar el ratón por una cadena, el paso siguiente sale marcado («<< siguiente») y los que tienes en el registro dicen «en registro».",
                    "Hovering a chain marks the next step («<< next») and the ones in your log say «in log»." },
            },
        },
        {
            v = "1.7.1", d = "2026-12-07",
            items = {
                { "A", "Faltaba el druida en la lista de clases.", "The druid was missing from the class list." },
                { "M", "Plan de Equipo usa su búsqueda para encontrar misiones que mejoran una casilla concreta.",
                    "Gear Plan uses its search to find quests that improve one slot." },
            },
        },
        {
            v = "1.7.0", d = "2026-12-07",
            items = {
                { "N", "Plan de Misiones es un módulo de Kaballaddon: tiene su página (/kb misiones) con accesos directos, sale en el clic derecho de la caballa y en Versiones. Sin Kaballaddon funciona igual.",
                    "Quest Plan is a Kaballaddon module: it has its page (/kb misiones) with shortcuts and shows up in the mackerel's right-click menu and in Versions. Without Kaballaddon it works the same." },
                { "M", "Plan de Mazmorra pasa a ser un módulo aparte (carpeta PlanDeMazmorra, con su página, su tutorial y sus novedades). Se apoya en Plan de Misiones, que sigue siendo quien lleva los filtros de clase, armadura y stats.",
                    "Dungeon Plan becomes a separate module (PlanDeMazmorra folder, with its own page, tutorial and release notes). It builds on Quest Plan, which still holds the class, armor and stats filters." },
                { "N", "Tutorial de 4 páginas con dibujos: misiones, equipo, reputación y recompensas raras, y bolsas, flecha y Questie. Sale una vez al entrar; después, con el botón «? Tutorial», /pdm tutorial o el tutorial de Kaballaddon.",
                    "4-page illustrated tutorial: quests, gear, reputation and rare rewards, and bags, arrow and Questie. Shows once on login; then from the «? Tutorial» button, /pdm tutorial or the Kaballaddon tutorial." },
                { "A", "El catalejo (y la calavera) del minimapa ya no se ponen encima de otros botones (salían a 200° y 225°, donde suele estar el de Spoken): buscan un hueco hasta que los muevas tú. /pdm minimapa los oculta o los vuelve a sacar.",
                    "The minimap spyglass (and skull) no longer sit on top of other buttons (they were at 200° and 225°, where Spoken's usually is): they look for a free spot until you move them. /pdm minimap hides them or brings them back." },
                { "A", "El título de la ventana no cambiaba al cambiar de idioma.", "The window title didn't change when switching language." },
                { "M", "Con Kaballaddon el idioma sigue al de /kb idioma y sus ventanas no se pisan con las de los demás módulos.",
                    "With Kaballaddon the language follows /kb idioma and its windows don't overlap other modules' windows." },
            },
        },
        {
            v = "1.6.1",
            items = {
                { "N", "Cadenas de misiones: al pasar el ratón por una misión se ven todos sus pasos y cuántos faltan.",
                    "Quest chains: hovering a quest lists all its steps and how many are left." },
                { "N", "Calavera en la segunda columna para las misiones de mazmorra; clic abre Plan de Mazmorra con esa mazmorra.",
                    "Skull in the second column for dungeon quests; click it to open the Dungeon Plan on that dungeon." },
            },
        },
        {
            v = "1.3.0",
            items = {
                { "N", "Antes se llamaba QuestRadar: el instalador borra la versión vieja y conserva el modo discreto de Questie.",
                    "It used to be called QuestRadar: the installer removes the old version and keeps Questie's quiet mode." },
            },
        },
    },
})

-- Its windows join the "never two big windows at once" rule (they are created on first use).
if K.RegisterWindowName then
    K.RegisterWindowName("PlanDeMisionesFrame")
end

-- Language: when Plan de Misiones is on "auto", follow Kaballaddon's /kb idioma.
if type(K.SetLanguage) == "function" then
    hooksecurefunc(K, "SetLanguage", function()
        if ns.UI and ns.UI.ApplyLanguage then ns.UI:ApplyLanguage() end
        if ns.DungeonUI and ns.DungeonUI.ApplyLanguage then ns.DungeonUI:ApplyLanguage() end
        local helper = ns.HelperPanel and ns.HelperPanel()
        if helper then helper:ApplyLanguage() end
        if ns.Equipo and ns.Equipo.UI and ns.Equipo.UI.ApplyLanguage then ns.Equipo.UI:ApplyLanguage() end
    end)
end
