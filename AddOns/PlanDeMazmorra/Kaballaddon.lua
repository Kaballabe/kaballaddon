local ADDON = ...
local ns = PlanDeMisiones
local L = ns.L

-- Plan de Mazmorra as its own Kaballaddon module (the Kaballabe guild hub). Only with Kaballaddon installed.
local K = rawget(_G, "Kaballaddon")
if type(K) ~= "table" or type(K.RegisterModule) ~= "function" then return end

local function Es() return ns.GetLang() == "esES" end
local function T(es, en) return Es() and es or en end
local function YesNo(v) return v and T("sí", "yes") or T("no", "no") end
local function Refresh() if K.RefreshMain then K.RefreshMain() end end

local function OpenDungeons(d)
    if d and ns.OpenDungeonPlan then ns.OpenDungeonPlan(d) return end
    if not (ns.DungeonUI and ns.DungeonUI:IsShown()) then ns.ToggleDungeonPlan() end
end

-- Dungeons that fit your level right now (names in the game's language)
local function DungeonsForLevel(level)
    local list, seen = {}, {}
    for _, d in ipairs(ns.Dungeons or {}) do
        if not d.soon and level >= d.min and level <= d.max then
            local name = ns.DungeonName(d)
            if not seen[name] then
                seen[name] = true
                list[#list + 1] = d
            end
        end
    end
    return list
end

local function Helper() return ns.HelperSettings and ns.HelperSettings() or {} end

local function Report()
    local h = Helper()
    local m = PlanDeMisionesDB.minimapDungeon or {}
    K.Print((T("versión %s · consejo en tiradas: %s (mejora >= %d%%, respeta al grupo: %s) · calavera: %s (ángulo %d%s) · tutorial visto: %s",
        "version %s · roll advice: %s (upgrade >= %d%%, respects the group: %s) · skull: %s (angle %d%s) · tutorial seen: %s")):format(
        ns.DUNGEON_VERSION, YesNo(h.enabled), h.minPct or 0, YesNo(h.party), YesNo(not m.hide), math.floor(m.angle or 0),
        m.moved and T(", movida", ", moved") or "", YesNo(PlanDeMisionesDB.tutorialDungeonSeen)), "Plan de Mazmorra")
end

K.RegisterModule({
    key = "mazmorra", title = "Plan de Mazmorra", folder = ADDON, version = ns.DUNGEON_VERSION,
    icon = "Interface\\Icons\\INV_Misc_Bone_HumanSkull_01",
    atlas = "Dungeon",
    desc = {
        "Mazmorras por nivel: si tu grupo encaja, sus misiones, la entrada y el botín que te sirve. Aconseja en las tiradas de botín.",
        "Dungeons by level: whether your party fits, their quests, the entrance and the loot that suits you. Advice on loot rolls.",
    },
    status = function()
        local level = UnitLevel("player") or 1
        local d = DungeonsForLevel(level)
        local names = {}
        local loreOn = ns.LoreOn and ns.LoreOn()
        for _, x in ipairs(d) do
            if not (loreOn and ns.DungeonLore(x) == 0) then names[#names + 1] = ns.DungeonName(x) end
        end
        local h = Helper()
        return {
            (T("Para tu nivel (%d): %s", "For your level (%d): %s")):format(level, #names > 0 and table.concat(names, ", ") or T("ninguna", "none")),
            (T("Consejo en tiradas de botín: %s", "Loot roll advice: %s")):format(h.enabled and
                ((T("sí, Necesidad si mejora %d%% o más", "yes, Need if it improves %d%% or more")):format(h.minPct or 0)) or T("no", "no")),
        }
    end,
    actions = function()
        local h = Helper()
        local list = {
            { text = T("Abrir Plan de Mazmorra", "Open Dungeon Plan"), func = function() OpenDungeons() end },
            { text = T("Tutorial de Plan de Mazmorra", "Dungeon Plan tutorial"), func = function() ns.ShowDungeonTutorial(1) end },
        }
        -- Lore Accurate se elige dentro del plan (ya no va aquí)
        list[#list + 1] = { text = T("Consejo en tiradas: ", "Roll advice: ") .. YesNo(h.enabled), keepOpen = true,
            func = function()
                Helper().enabled = not Helper().enabled
                Refresh()
            end,
            tip = T("Pone NECESIDAD, CODICIA o PASAR encima de la ventana de tirada de botín. Solo aconseja.",
                "Labels the loot roll window NEED, GREED or PASS. Advice only.") }
        list[#list + 1] = { text = T("Botón en el minimapa: ", "Minimap button: ") .. YesNo(not (PlanDeMisionesDB.minimapDungeon or {}).hide), keepOpen = true,
            func = function()
                ns.SetDungeonMinimapShown((PlanDeMisionesDB.minimapDungeon or {}).hide and true or false)
                Refresh()
            end }
        return list
    end,
    tutorial = function() return ns.ShowDungeonTutorial(1) end,
    open = function() OpenDungeons() end,
    slash = function(msg) SlashCmdList.PLANDEMISIONES("mazmorra " .. (msg or "")) end,
    report = Report,
    menu = function()
        return { { text = T("Plan de Mazmorra", "Dungeon Plan"), func = function() OpenDungeons() end } }
    end,
    changelog = {
        {
            v = "1.10.2", d = "2026-12-28",
            items = {
                { "A", "Las misiones que llevan a una de la mazmorra sin ser obligatorias ya salen encima de ella, marcadas como «opcional». En Zul'Farrak, «Tabetha's Task» y «Tiara of the Deep» ya se ven como cadena.",
                    "Quests that lead to a dungeon quest without being required now show above it, marked «optional». In Zul'Farrak, «Tabetha's Task» and «Tiara of the Deep» now show as a chain." },
            },
        },
        {
            v = "1.10.1", d = "2026-12-15",
            items = {
                { "M", "En la lista de AddOns del juego sale dentro de Kaballaddon, junto a los demás módulos, en vez de suelto.",
                    "In the game's AddOn list it now shows under Kaballaddon, next to the other modules, instead of on its own." },
            },
        },
        {
            v = "1.10.0", d = "2026-12-13",
            items = {
                { "M", "La marca «MEJORA» del botín y el consejo de tiradas «te mejora un X%» usan Plan de Equipo; sin él no salen y el consejo solo mira si la pieza es para ti.",
                    "The loot «UPGRADE» mark and the roll advice «X% upgrade» use Gear Plan; without it they don't show and the advice only checks whether the piece is for you." },
            },
        },
        {
            v = "1.9.1", d = "2026-12-13",
            items = {
                { "M", "Su página de Kaballaddon es más corta: Lore Accurate ya no está ahí, se elige dentro de Plan de Mazmorra.",
                    "Its Kaballaddon page is shorter: Lore Accurate is no longer there, you pick it inside Dungeon Plan." },
            },
        },
        {
            v = "1.9.0", d = "2026-12-12",
            items = {
                { "M", "Más sencillo: el gráfico se ve siempre (ya no hay «Ocultar gráfica») y no hay botón «Entrada»: el punto de mapa del nombre hace lo mismo. El nivel recomendado va junto al nombre, [29-38], en rojo si te queda muy alto, naranja si un poco, verde si es tu nivel y gris si ya te queda bajo.",
                    "Simpler: the chart is always shown (no more «Hide chart») and there is no «Entrance» button: the map pin by the name does the same. The recommended level sits by the name, [29-38], red if it's far above you, orange if a bit, green if it's your level and grey if you outlevel it." },
                { "M", "El Consejero de botín es ahora un botón arriba, al lado de «Pedir grupo», con su estado (SÍ/NO): clic para configurarlo. Ya no ocupa una línea en la lista.",
                    "The Interesting Drop Helper is now a button at the top, next to «Ask group», with its state (ON/OFF): click to set it up. It no longer takes a line in the list." },
                { "M", "El nombre de la mazmorra lleva un icono de punto de mapa: al pulsarlo (el icono o el nombre) se abre el mapa en la entrada, con su punto o la flecha de TomTom. Justo debajo, dónde está la entrada; y en otra línea, más fácil de leer, el nivel recomendado y el de los bichos.",
                    "The dungeon's name has a map pin icon: click it (the icon or the name) to open the map on the entrance, with its pin or the TomTom arrow. Right below, where the entrance is; and on another line, easier to read, the recommended level and the mobs' level." },
                { "A", "El nivel de los bichos ya no sale como «25-9999» por criaturas especiales de los datos del juego.",
                    "The mobs' level no longer shows as «25-9999» because of special creatures in the game data." },
                { "M", "Ventana con el mismo aspecto que los demás planes: título con el círculo de mazmorra a la izquierda y línea dorada, «Pedir grupo» como botón dorado y recuadros con borde dorado. La ventana de ayuda del botín, igual.",
                    "The window looks like the other plans: title with the dungeon circle on the left and a gold line, «Ask group» as a gold button and boxes with a gold edge. The loot helper window too." },
                { "M", "Botón del minimapa (la calavera): clic abre Plan de Mazmorra y clic derecho, su página en Kaballaddon (antes abría Plan de Misiones). El cuadro de ayuda es igual que el de los demás planes.",
                    "Minimap button (the skull): click opens Dungeon Plan and right-click, its Kaballaddon page (it used to open Quest Plan). The tooltip matches the other plans." },
            },
        },
        {
            v = "1.8.1", d = "2026-12-10",
            items = {
                { "M", "«Pedir grupo» pasa a la barra de arriba, junto a «? Tutorial», más pequeño y con el texto más corto.",
                    "«Ask group» moves to the top bar, next to «? Tutorial», smaller and with a shorter label." },
                { "A", "Monasterio Escarlata: cada jefe sale solo en su ala (Houndmaster Loksey y Arcanist Doan en la Biblioteca, Herod en la Armería…). Antes, por nivel, algunos salían en las cuatro alas con su botín repetido.",
                    "Scarlet Monastery: each boss shows only in its own wing (Houndmaster Loksey and Arcanist Doan in the Library, Herod in the Armory…). Before, going by level, some showed in all four wings with their loot repeated." },
            },
        },
        {
            v = "1.8.0", d = "2026-12-08",
            items = {
                { "N", "Botón «Lore Accurate» (arriba a la izquierda): oculta las mazmorras de la otra facción (Sima Ígnea, Las Mazmorras) y marca con una estrella las ligadas a la historia de tu raza o tu clase. Lo comparte con Plan de Misiones.",
                    "«Lore Accurate» button (top left): hides the other faction's dungeons (Ragefire Chasm, the Stockade) and stars the ones tied to your race's or class's story. Shared with Quest Plan." },
                { "N", "«Pedir grupo a la hermandad»: abre un encargo de grupo en Plan de Encargos con la mazmorra, el nivel mínimo y los roles (1 tanque, 1 sanador, 3 de daño, menos el tuyo).",
                    "«Ask the guild for a group»: opens a group request in Request Plan with the dungeon, minimum level and roles (1 tank, 1 healer, 3 damage, minus yours)." },
                { "M", "El botín y el consejero de tiradas usan el rol de tu build (Plan de Misiones): un sacerdote de Sombras ya no pide objetos de sanador.",
                    "Loot and the roll advisor use your build's role (Quest Plan): a Shadow priest no longer asks for healer items." },
                { "M", "Mismo fondo y borde que el resto de ventanas de Kaballaddon.", "Same background and border as the other Kaballaddon windows." },
                { "A", "Los nombres de las mazmorras salen en el idioma elegido en Kaballaddon aunque el juego esté en otro.",
                    "Dungeon names follow the language chosen in Kaballaddon even if the game is in another one." },
            },
        },
        {
            v = "1.7.5", d = "2026-12-08",
            items = {
                { "M", "Las cadenas de misiones ya no llevan línea de título: cada paso va debajo del anterior, con sangría, y se entiende solo con verlo.",
                    "Quest chains no longer have a title line: each step sits below the previous one, indented, and it reads at a glance." },
            },
        },
        {
            v = "1.7.4", d = "2026-12-08",
            items = {
                { "M", "Las misiones de una cadena salen juntas: una línea «Cadena de N misiones · faltan M» y debajo cada paso en orden, con sangría. También los pasos de antes que se hacen fuera de la mazmorra y aún no has hecho («antes de la mazmorra»).",
                    "Quests of a chain show together: a «Chain of N quests · M left» line and each step below it in order, indented. Also the earlier steps done outside the dungeon that you haven't done yet («before the dungeon»)." },
            },
        },
        {
            v = "1.7.3", d = "2026-12-08",
            items = {
                { "M", "En su página de Kaballaddon, \"Calavera del minimapa\" pasa a llamarse \"Botón en el minimapa\".",
                    "On its Kaballaddon page, \"Minimap skull\" is now \"Minimap button\"." },
            },
        },
        {
            v = "1.7.2", d = "2026-12-08",
            items = {
                { "M", "Usa el icono de mazmorra del mapa del juego (en su botón del minimapa, la ventana y Kaballaddon).",
                    "Uses the game's map dungeon icon (on its minimap button, its window and Kaballaddon)." },
            },
        },
        {
            v = "1.7.1", d = "2026-12-07",
            items = {
                { "M", "Plan de Equipo usa su botín para decirte qué mazmorra de tu nivel mejora una pieza; clic en la línea abre aquí la mazmorra.",
                    "Gear Plan uses its loot to tell you which dungeon for your level improves a piece; clicking the line opens the dungeon here." },
            },
        },
        {
            v = "1.7.0", d = "2026-12-07",
            items = {
                { "N", "Plan de Mazmorra es un módulo propio de Kaballaddon (carpeta PlanDeMazmorra): su página (/kb mazmorra) con las mazmorras de tu nivel y accesos directos, su calavera en el minimapa y /mazmorra. Usa Plan de Misiones por debajo.",
                    "Dungeon Plan is now its own Kaballaddon module (PlanDeMazmorra folder): its page (/kb mazmorra) with the dungeons for your level and shortcuts, its minimap skull and /mazmorra. It builds on Quest Plan." },
                { "N", "Tutorial de 3 páginas con dibujos: el gráfico, misiones y botín de cada mazmorra, y el Interesting Drop Helper. Sale una vez al entrar; después, con «? Tutorial» o /mazmorra tutorial.",
                    "3-page illustrated tutorial: the chart, each dungeon's quests and loot, and the Interesting Drop Helper. Shows once on login; then from «? Tutorial» or /mazmorra tutorial." },
                { "A", "La calavera del minimapa ya no se pone encima de otros botones: busca un hueco hasta que la muevas tú.",
                    "The minimap skull no longer sits on top of other buttons: it looks for a free spot until you move it." },
            },
        },
        {
            v = "1.6.1",
            items = {
                { "N", "Interesting Drop Helper: en las tiradas de botín de grupo aconseja Necesidad, Codicia o Pasar con el motivo y resalta el botón (solo aconseja).",
                    "Interesting Drop Helper: on group loot rolls it advises Need, Greed or Pass with the reason and highlights the button (advice only)." },
                { "N", "El botín dice de dónde sale: jefe, bicho o misión, con su % cuando se conoce. «Ocultar gráfica» deja solo la ficha de la mazmorra.",
                    "Loot says where it comes from: boss, mob or quest, with its % when known. «Hide chart» leaves only the dungeon's sheet." },
                { "N", "Su propia calavera en el minimapa.", "Its own skull on the minimap." },
            },
        },
    },
})

-- Its window joins the "never two big windows at once" rule (the loot advice settings stay beside it).
if K.RegisterWindowName then K.RegisterWindowName("PlanDeMisionesDungeonFrame") end
