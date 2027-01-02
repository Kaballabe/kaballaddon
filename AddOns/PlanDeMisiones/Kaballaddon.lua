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
        local me = select(2, UnitClass("player"))
        return { QuestieLine(), IndexLine(),
            (T("Rol: %s · Lore Accurate: %s", "Role: %s · Lore Accurate: %s")):format(ns.RoleName(ns.ChosenRole(me), me), YesNo(ns.LoreOn())) }
    end,
    -- for other modules (Plan de Encargos): your role, as a group letter ("t" | "s" | "d") and as a key
    role = function() return ns.PlayerGroupRole(), ns.PlayerRole() end,
    actions = function()
        -- el rol y Lore Accurate se eligen dentro del plan (ya no van aquí)
        return {
            { text = T("Abrir Plan de Misiones", "Open Quest Plan"), func = function() OpenTab(ns.char.tab or "GEAR") end,
                tip = T("Las misiones que te convienen: equipo, reputación y recompensas raras.", "Quests that suit you: gear, reputation and rare rewards.") },
            { text = T("Mis misiones", "My quests"), func = function() OpenTab("MINE") end,
                tip = T("Qué hacer con cada misión de tu registro: entregar, hacer, dejar para más tarde o abandonar.", "What to do with each quest in your log: turn in, do, leave for later or abandon.") },
            { text = T("Libranzas del artesano", "Craftsman's Writs"), func = function() OpenTab("WRITS") end,
                tip = T("Cuáles te quedan por hacer (solo se hacen una vez), qué piden, qué dan y dónde se entregan.", "Which ones you still have to do (each can be done only once), what they ask for, what they give and where to hand them in.") },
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
            { text = T("Mis misiones", "My quests"), func = function() OpenTab("MINE") end },
            { text = T("Libranzas del artesano", "Craftsman's Writs"), func = function() OpenTab("WRITS") end },
        }
    end,
    changelog = {
        {
            v = "1.15.0", d = "2026-12-26",
            items = {
                { "N", "Las misiones que empiezan con un objeto ya te dicen de dónde sale: qué bicho lo suelta (con su nivel y, si se sabe, la probabilidad), quién lo vende, en qué cofre está, qué misión lo da o dentro de qué viene, con la zona y las coordenadas. Pasa el ratón por la misión para verlo, o haz clic y la flecha te lleva. Si ya llevas el objeto, te avisa.",
                    "Quests that start with an item now tell you where it comes from: which creature drops it (with its level and, when known, the chance), who sells it, which chest holds it, which quest gives it or what it comes inside, with zone and coordinates. Hover the quest to see it, or click and the arrow leads you there. If you already have the item, it tells you." },
                { "A", "Las misiones que llevan a otra pero no son obligatorias ya salen en su cadena, marcadas como «opcional». Por ejemplo, «Tabetha's Task» antes de «Tiara of the Deep» (Zul'Farrak).",
                    "Quests that lead to another one but aren't required now show in its chain, marked «optional». For example, «Tabetha's Task» before «Tiara of the Deep» (Zul'Farrak)." },
            },
        },
        {
            v = "1.14.0", d = "2026-12-26",
            items = {
                { "N", "Pestaña «Libranzas»: las 150 libranzas del artesano. Como cada una se hace una sola vez, ves cuáles has hecho ya y cuáles te quedan, qué pide cada una, cuánta reputación y dinero da y a quién se entrega. Clic, y la flecha te lleva. Se filtra por profesión y rango, y también se abre con /pdm libranzas. Si está hecha o no lo dice el propio juego, así que no tienes que marcar nada.",
                    "«Writs» tab: the 150 Craftsman's Writs. Since each can be done only once, you see which ones you have done and which are left, what each asks for, how much reputation and money it gives and who takes it. Click it and the arrow leads you there. Filter by profession and rank; /pdm writs opens it too. The game itself says whether it is done, so there is nothing to tick." },
                { "N", "Al pasar el ratón por una libranza en las bolsas, el banco o la subasta te dice si aún te sirve o ya la hiciste, antes de que la compres.",
                    "Hovering a writ in your bags, the bank or the Auction House tells you whether it is still of use to you or already done, before you buy it." },
            },
        },
        {
            v = "1.13.3", d = "2026-12-26",
            items = {
                { "A", "Abrir el mapa desde Plan de Misiones o Plan de Mazmorra ya no debería hacer que el juego bloquee después el uso de objetos de las bolsas («PlanDeMisiones has been blocked»).",
                    "Opening the map from Quest Plan or Dungeon Plan should no longer make the game block using items from your bags afterwards («PlanDeMisiones has been blocked»)." },
            },
        },
        {
            v = "1.13.2", d = "2026-12-15",
            items = {
                { "M", "En la lista de AddOns del juego sale dentro de Kaballaddon, junto a los demás módulos, en vez de suelto.",
                    "In the game's AddOn list it now shows under Kaballaddon, next to the other modules, instead of on its own." },
            },
        },
        {
            v = "1.13.1", d = "2026-12-14",
            items = {
                { "A", "Los puntos verdes, rojos y amarillos de los objetos de misión salen también en el banco (y en sus bolsas), y se actualizan al mover cosas. Así ves de un vistazo qué objetos de misiones ya hechas o abandonadas puedes tirar.",
                    "The green, red and yellow dots on quest items now also show in the bank (and its bags), and update as you move things. See at a glance which items from finished or abandoned quests you can throw away." },
            },
        },
        {
            v = "1.13.0", d = "2026-12-14",
            items = {
                { "N", "Nuevo rol «General», que sustituye a «Auto» y es el de siempre: cuenta la media de todos los roles de tu clase. Mientras subes de nivel un paladín valora el Aguante y la Defensa de tanque, pero también el Poder de ataque y el Crítico de DPS. Si eliges Tanque, Sanador o DPS cuentan solo las de ese rol. Si tenías «Auto», tus estadísticas marcadas se ajustan solas a General.",
                    "New «General» role, replacing «Auto» and the default: it counts the average of every role your class can play. While levelling a paladin values the tank's Stamina and Defense, but also DPS Attack Power and Crit. Pick Tank, Healer or DPS to count only that role's stats. If you had «Auto», your ticked stats switch to General on their own." },
                { "A", "Las stats de cada pieza se leen ahora en su unidad. Crítico, golpe, esquivar, parar y bloquear cuentan el % que dice la pieza: el juego lo da como un número mucho más grande y una capa con 0,5% de crítico contaba como 7%. El addon mide la equivalencia en tus propias piezas. Además, el Poder de ataque, el poder de hechizos o el maná que el juego da por duplicado ya no cuentan dos veces, y el valor de bloqueo de los escudos ya no cuenta como Defensa.",
                    "Each piece's stats are now read in their own unit. Crit, hit, dodge, parry and block count the % the piece says: the game gives it as a much bigger number, and a cloak with 0.5% crit counted as 7%. The addon measures the conversion on your own pieces. Also, Attack Power, spell power or mana the game reports twice no longer count twice, and shield block value no longer counts as Defense." },
            },
        },
        {
            v = "1.12.0", d = "2026-12-13",
            items = {
                { "M", "Al pasar el ratón por una recompensa ya no salen los puntos («puntos X · equipado Y»): si te mejora lo dice Plan de Equipo con su «+X%».",
                    "Hovering a reward no longer shows the score («score X · equipped Y»): Gear Plan tells you whether it's an upgrade with its «+X%»." },
                { "M", "La marca «MEJORA», «Solo mejoras sobre lo que llevo» y el empujón en «Hazlas» a las misiones cuya recompensa te mejora necesitan Plan de Equipo; sin él no salen.",
                    "The «UPGRADE» mark, «Only upgrades over what I wear» and the boost in «Do them» for quests whose reward is an upgrade need Gear Plan; without it they don't show." },
                { "M", "Al pasar el ratón por una misión, en «Recompensas» sale el dinero y los objetos (con el «+X%» de Plan de Equipo si lo tienes) y ya no la reputación.",
                    "Hovering a quest, «Rewards» shows the money and the items (with Gear Plan's «+X%» if you have it) and no longer the reputation." },
            },
        },
        {
            v = "1.11.1", d = "2026-12-13",
            items = {
                { "M", "Su página de Kaballaddon es más corta: el rol y Lore Accurate ya no están ahí, se eligen dentro de Plan de Misiones.",
                    "Its Kaballaddon page is shorter: role and Lore Accurate are no longer there, you pick them inside Quest Plan." },
            },
        },
        {
            v = "1.11.0", d = "2026-12-12",
            items = {
                { "A", "Arreglado: la lista se quedaba buscando sin parar con «cargando 1 objetos del servidor» cuando una recompensa no existe en el servidor. Ahora deja de pedirla.",
                    "Fixed: the list kept searching non-stop with «loading 1 items from server» when a reward doesn't exist on the server. It now stops asking for it." },
                { "M", "Ventana con el mismo aspecto que Plan de Oficios: título con el catalejo, pestañas doradas «Buscar misiones · Mis misiones» arriba a la izquierda y recuadros con borde dorado. Ya no hay botón de Plan de Mazmorra (tiene su calavera en el minimapa y en cada misión de mazmorra).",
                    "The window looks like Profession Plan: title with the spyglass, gold «Find quests · My quests» tabs at the top left and boxes with a gold edge. The Dungeon Plan button is gone (it has its skull on the minimap and on every dungeon quest)." },
                { "M", "Equipo, Reputación y Recompensas raras ya no son pestañas: en «Buscar misiones» eliges qué buscas con los tres botones del menú de la izquierda (Equipo | Reputación | Raras), justo encima de sus opciones. Se acuerda de lo que tenías elegido.",
                    "Gear, Reputation and Rare rewards are no longer tabs: in «Find quests» you pick what you're after with the three buttons in the left menu (Gear | Reputation | Rare), right above their options. It remembers what you had chosen." },
                { "M", "Lore Accurate, los puntos en las bolsas y Questie discreto van juntos y en pequeño arriba a la derecha (antes estaban repartidos por la ventana).",
                    "Lore Accurate, the bag dots and Quiet Questie sit together, small, at the top right (they used to be scattered around the window)." },
                { "M", "Botón del minimapa (el catalejo): clic abre Plan de Misiones y clic derecho, su página en Kaballaddon (antes abría Plan de Mazmorra, que tiene su propio botón). El cuadro de ayuda es igual que el de los demás planes.",
                    "Minimap button (the spyglass): click opens Quest Plan and right-click, its Kaballaddon page (it used to open Dungeon Plan, which has its own button). The tooltip matches the other plans." },
                { "M", "Sin TomTom, clic en una misión: pone la chincheta del mapa del juego (seguida en el minimapa) y abre el mapa en el sitio para que veas dónde es. Con TomTom sigue saliendo su flecha, como siempre.",
                    "Without TomTom, clicking a quest puts the game's map pin (tracked on the minimap) and opens the map on the spot so you see where it is. With TomTom you still get its arrow, as always." },
                { "A", "La chincheta ya no falla en silencio en cuevas o mapas que no la admiten: se pone en la zona de encima, en el mismo sitio. El aviso «TomTom no encontrado» sale una sola vez por sesión.",
                    "The map pin no longer fails silently in caves or maps that don't allow it: it goes on the zone above, at the same spot. The «TomTom not found» notice shows only once per session." },
            },
        },
        {
            v = "1.10.1", d = "2026-12-11",
            items = {
                { "A", "«Mis misiones»: la X ya abandona la misión, también si está bajo una zona plegada del registro. Si el juego no la deja abandonar, lo dice (y por qué) en vez de dar la misión por abandonada.",
                    "«My quests»: the X abandons the quest again, also when it's under a collapsed zone in the log. If the game won't let it, it says so (and why) instead of claiming it was abandoned." },
            },
        },
        {
            v = "1.10.0", d = "2026-12-10",
            items = {
                { "N", "Pestaña «Mis misiones»: las misiones de tu registro, ordenadas por lo que conviene hacer con cada una (entregar ya, hacerlas, solo si te pillan de paso, para más tarde o abandonar). Cuenta su color (nivel frente al tuyo), si la recompensa te mejora el equipo para tu clase y rol, la experiencia y el dinero. Pasa el ratón para ver por qué.",
                    "«My quests» tab: the quests in your log, sorted by what to do with each one (turn in now, do them, only if you pass by, leave for later or abandon). It counts their colour (level against yours), whether the reward improves your gear for your class and role, the experience and the money. Hover to see why." },
                { "N", "En «Mis misiones», la X de cada misión la abandona (te pregunta antes) y el clic pone la flecha en su siguiente paso.",
                    "In «My quests», the X on each quest abandons it (it asks first) and a click points the arrow at its next step." },
                { "N", "Plan de Oficios usa las misiones de aquí en su pestaña nueva «Oficio en Zona»: qué misiones puedes hacer en cada zona donde subes tus profesiones, y dónde están en el mapa.",
                    "Profession Plan uses the quests from here in its new «Profession in Zone» tab: which quests you can do in each zone where you level your professions, and where they are on the map." },
            },
        },
        {
            v = "1.9.0", d = "2026-12-08",
            items = {
                { "N", "Rol de tu build (al lado de la clase y en su página de Kaballaddon): Tanque, Sanador o DPS (cuerpo a cuerpo, a distancia o hechizos). El mejor equipo se busca para ese rol: un sacerdote de Sombras ya no recibe objetos de Espíritu y Sanación. En «Auto» lo deduce de tus talentos.",
                    "Your build's role (next to the class and on its Kaballaddon page): Tank, Healer or DPS (melee, ranged or spells). The best gear is chosen for that role: a Shadow priest no longer gets Spirit and Healing items. «Auto» works it out from your talents." },
                { "N", "Botón «Lore Accurate»: solo misiones que tienen sentido para tu raza, facción y clase (fuera las de la zona de inicio de otra raza) y primero las de tu propia historia, marcadas con una estrella. Lo comparte con Plan de Mazmorra.",
                    "«Lore Accurate» button: only quests that make sense for your race, faction and class (no quests from another race's starting zone), your own story first, marked with a star. Shared with Dungeon Plan." },
                { "M", "Las estadísticas marcadas se ajustan una vez al rol de cada clase. Puedes volver a marcarlas a mano cuando quieras.",
                    "The ticked stats are adjusted once to each class's role. You can tick them by hand again whenever you like." },
                { "M", "Las ventanas usan el mismo fondo de piedra oscura y el borde dorado que el resto de Kaballaddon.",
                    "The windows use the same dark stone background and gold border as the rest of Kaballaddon." },
                { "A", "Textos que salían en inglés con el juego en español: el consejero de botín, «Clásicas» y «Entrada (flecha)».",
                    "Texts that showed in English with the game in Spanish: the loot advisor, «Classic» and «Entrance (waypoint)»." },
            },
        },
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
