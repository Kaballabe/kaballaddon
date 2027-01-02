local ADDON = ...
local ns = PlanDeMisiones
local E = ns.Equipo

-- Plan de Equipo as its own Kaballaddon module. Only with Kaballaddon installed.
local K = rawget(_G, "Kaballaddon")
if type(K) ~= "table" or type(K.RegisterModule) ~= "function" then return end

local T = E.T
local function YesNo(v) return v and T("sí", "yes") or T("no", "no") end
local function Refresh() if K.RefreshMain then K.RefreshMain() end end

local function Marked()
    local list = E.Evaluate()
    local out = {}
    for _, e in ipairs(E.ordered or list) do
        if e.marked then out[#out + 1] = e end
    end
    return out
end

local function PieceText(e)
    local what = e.empty and T("vacía", "empty") or (e.name or "?")
    return E.SlotName(e.slot) .. " (" .. what .. ")"
end

local function Report()
    local s = E.Settings()
    local m = Marked()
    local names = {}
    for _, e in ipairs(m) do names[#names + 1] = PieceText(e) end
    K.Print((T("versión %s · modo: %s · punto lila: %s · por mejorar: %s",
        "version %s · mode: %s · purple dot: %s · to improve: %s")):format(ns.EQUIPO_VERSION,
        s.mode == "BELOW" and T("bajo la media", "below average") or T("la peor", "the worst"), YesNo(s.dots),
        #names > 0 and table.concat(names, ", ") or T("nada", "nothing")), "Plan de Equipo")
end

K.RegisterModule({
    key = "equipo", title = "Plan de Equipo", folder = ADDON, version = ns.EQUIPO_VERSION,
    icon = ns.EQUIPO_ICON,
    desc = {
        "Tu personaje con el % de cada pieza, una barra con cómo va tu equipo para tu nivel y, para cada pieza, dónde conseguir una mejora (misiones, mazmorras, drops de bichos y fabricado). Sigue las que quieras con la estrella.",
        "Your character with each piece's %, a bar with how good your gear is for your level and, for each piece, where to get an upgrade (quests, dungeons, mob drops and crafted). Follow the ones you want with the star.",
    },
    status = function()
        local m = Marked()
        local names = {}
        for _, e in ipairs(m) do names[#names + 1] = PieceText(e) end
        local s = E.Settings()
        return {
            (T("Por mejorar: %s", "To improve: %s")):format(#names > 0 and table.concat(names, ", ") or T("nada, vas bien", "nothing, you're fine")),
            (T("Modo: %s · punto lila en la ficha: %s", "Mode: %s · purple dot on the sheet: %s")):format(
                s.mode == "BELOW" and T("las que están bajo la media", "the ones below average") or T("solo la peor", "only the worst"), YesNo(s.dots)),
        }
    end,
    actions = function()
        local s = E.Settings()
        local list = {
            { text = T("Abrir Plan de Equipo", "Open Gear Plan"), func = function() E.Open() end },
        }
        list[#list + 1] = { text = T("Punto lila en la ficha: ", "Purple dot on the sheet: ") .. YesNo(s.dots), keepOpen = true,
            func = function()
                E.Settings().dots = not E.Settings().dots
                E.RefreshDots()
                Refresh()
            end }
        list[#list + 1] = { text = T("% de mejora al pasar el ratón: ", "% upgrade on hover: ") .. YesNo(s.tooltip), keepOpen = true,
            func = function()
                E.SetTooltipShown(not E.Settings().tooltip)
                Refresh()
            end }
        list[#list + 1] = { text = T("Botón en el minimapa: ", "Minimap button: ") .. YesNo(not E.MinimapSettings().hide), keepOpen = true,
            func = function()
                E.SetMinimapShown(E.MinimapSettings().hide and true or false)
                Refresh()
            end }
        return list
    end,
    open = function() E.Open() end,
    slash = function(msg) SlashCmdList.PLANDEEQUIPO(msg or "") end,
    report = Report,
    menu = function()
        return { { text = T("Plan de Equipo", "Gear Plan"), func = function() E.Open() end } }
    end,
    changelog = {
        {
            v = "1.9.0", d = "2026-12-26",
            items = {
                { "N", "Los abalorios ya se pueden mirar: haz clic en uno de sus dos huecos (o Ctrl+clic en la ficha de personaje) y salen los que puedes conseguir a tu nivel en misiones, mazmorras, drops y fabricado. Van sin %, porque lo que valen está en su efecto: pasa el ratón para leerlo y sigue con la estrella los que te gusten. Siguen sin contar en la barra ni marcarse para mejorar.",
                    "You can now look up trinkets: click either of their two slots (or Ctrl+click on the character sheet) to see the ones you can get at your level from quests, dungeons, drops and crafting. They show no %, because their worth is in their effect: hover to read it and follow the ones you like with the star. They still don't count in the bar and aren't marked to improve." },
                { "N", "Campana para élites y raros: junto a la estrella de los drops. Con un clic busca ese bicho cada 10 segundos, con otro cada 5 y con otro se apaga. Si está cerca, aunque no lo veas, suena y sale un aviso. No busca en combate ni en mazmorras. /equipo campana enseña las que tienes encendidas.",
                    "Bell for elites and rares: next to the star on drops. One click searches for that mob every 10 seconds, another every 5 and another turns it off. If it is nearby, even out of sight, it rings and shows a warning. It doesn't search in combat or in dungeons. /equipo bell lists the ones you have on." },
            },
        },
        {
            v = "1.8.1", d = "2026-12-15",
            items = {
                { "M", "En la lista de AddOns del juego sale dentro de Kaballaddon, junto a los demás módulos, en vez de suelto.",
                    "In the game's AddOn list it now shows under Kaballaddon, next to the other modules, instead of on its own." },
            },
        },
        {
            v = "1.8.0", d = "2026-12-14",
            items = {
                { "A", "El % de cada pieza en la ficha y la barra «Tu equipo» se calculan ahora con los mismos puntos que el «Plan de Equipo: +X%» del tooltip (las stats que cuentan para tu clase y rol, comparadas con una pieza normal a tu nivel). Antes iban por nivel de objeto y podía pasar que el tooltip dijera +58% y al ponértela el hueco bajara.",
                    "Each piece's % on the sheet and the «Your gear» bar now use the same score as the «Plan de Equipo: +X%» tooltip (the stats that count for your class and role, compared with a normal piece for your level). They used to go by item level, so the tooltip could say +58% and the slot would drop when you wore it." },
                { "A", "Al pasar el ratón por una pieza tuya en la ventana ya no sale al lado la misma pieza otra vez como «Equipado».",
                    "Hovering one of your pieces in the window no longer shows that same piece again next to it as «Equipped»." },
                { "M", "Con el nuevo rol «General» (Plan de Misiones 1.13.0), las piezas se valoran con la media de los roles de tu clase en vez de solo el de tus talentos.",
                    "With the new «General» role (Quest Plan 1.13.0), pieces are scored with the average of your class's roles instead of only your talents' one." },
                { "M", "El «+X%» (al pasar el ratón y en la lista de mejoras) dice ahora cuánto sube o baja ese hueco en la ventana: de 52% a 83% es +31%. Antes era relativo a la pieza que llevas, y si era floja cualquier cosa salía +400% o +800%.",
                    "The «+X%» (on hover and in the upgrade list) now says how much that slot goes up or down in the window: from 52% to 83% is +31%. It used to be relative to the piece you wear, so with a weak one anything showed +400% or +800%." },
            },
        },
        {
            v = "1.7.0", d = "2026-12-13",
            items = {
                { "M", "El % de cada mejora en la ventana es ahora el mismo que sale al pasar el ratón: cuánto mejora lo que llevas según las stats que cuentan para tu clase y rol (antes era por nivel de objeto).",
                    "Each upgrade's % in the window is now the same one shown on hover: how much it improves what you wear by the stats that count for your class and role (it used to go by item level)." },
                { "A", "A paladines y chamanes ya no les ofrece orbes ni libros para la mano izquierda salvo que su rol sea sanador o lanzador: con rol de tanque, melé o subiendo nivel salen escudos y armas.",
                    "Paladins and shamans are no longer offered orbs or books for the off hand unless their role is healer or caster: as tank, melee or levelling you get shields and weapons." },
                { "M", "Plan de Equipo es ahora quien decide si una pieza te mejora: la marca «MEJORA» de Plan de Misiones y Plan de Mazmorra, «Solo mejoras sobre lo que llevo» y el consejo de tiradas de botín salen de aquí. Sin Plan de Equipo instalado no aparecen.",
                    "Gear Plan now decides whether a piece is an upgrade: the «UPGRADE» mark in Quest Plan and Dungeon Plan, «Only upgrades over what I wear» and the loot roll advice come from here. Without Gear Plan installed they don't show." },
                { "A", "El «Plan de Equipo: +X%» al pasar el ratón por una pieza ahora usa los mismos puntos que Plan de Misiones («puntos X · equipado Y»): ya no dice que mejora una pieza que Plan de Misiones da por peor, ni al revés. Cuenta las stats que tienes marcadas para tu clase y rol.",
                    "The «Plan de Equipo: +X%» shown when hovering a piece now uses the same score as Quest Plan («score X · equipped Y»): it no longer calls a piece better when Quest Plan says it's worse, or the other way round. It counts the stats you have ticked for your class and role." },
            },
        },
        {
            v = "1.6.0", d = "2026-12-12",
            items = {
                { "M", "Ventana con el mismo aspecto que los demás planes: título con su icono a la izquierda y línea dorada, y recuadros con borde dorado para el personaje y las mejoras.",
                    "The window looks like the other plans: title with its icon on the left and a gold line, and boxes with a gold edge for the character and the upgrades." },
                { "M", "El cuadro del botón del minimapa ya no dice «Arrastrar: moverlo» (se sigue pudiendo mover): queda igual que el de los demás planes.",
                    "The minimap button's tooltip no longer says «Drag: move it» (you can still move it): it matches the other plans." },
            },
        },
        {
            v = "1.5.0", d = "2026-12-11",
            items = {
                { "N", "Al pasar el ratón por cualquier pieza que te puedes poner (bolsas, botín, vendedor, recompensas de misión) sale abajo del todo «Plan de Equipo: +12%»: cuánto sube o baja ese hueco si te la pones, el mismo % que en la ventana. |cff40ff40Verde|r si mejora, |cffff9933naranja|r si es más o menos igual y |cffff4040rojo|r si es peor.",
                    "Hovering any piece you can wear (bags, loot, vendor, quest rewards) shows «Plan de Equipo: +12%» at the very bottom: how much that slot goes up or down if you wear it, the same % as in the window. |cff40ff40Green|r if it's better, |cffff9933orange|r if it's about the same and |cffff4040red|r if it's worse." },
                { "M", "Se quita y se pone en la página de Plan de Equipo en Kaballaddon o con «/equipo info».",
                    "Turn it on or off on Gear Plan's page in Kaballaddon or with «/equipo info»." },
            },
        },
        {
            v = "1.4.0", d = "2026-12-10",
            items = {
                { "N", "«Fabricado»: las piezas que te puede hacer alguien de la hermandad llevan el icono de la hermandad en la esquina y debajo «Te la hace:» con hasta 3 nombres (verde si está conectado). El título dice cuántas son de la hermandad.",
                    "«Crafted»: pieces a guildmate can make for you have the guild icon in the corner and «Made by:» below with up to 3 names (green if online). The title says how many come from your guild." },
                { "N", "Clic en una de esas piezas: un menú con cada compañero que sabe hacerla para pedirle un encargo (Plan de Encargos, ya rellenado a su nombre) o susurrarle «¿Me puedes fabricar [objeto]?» (lo mandas tú con Intro), o un encargo para toda la hermandad. Mayús+clic susurra al primero.",
                    "Click one of those pieces: a menu with each guildmate who can make it to send them a request (Request Plan, already filled in with their name) or whisper them «Could you craft [item] for me?» (you send it with Enter), or a request for the whole guild. Shift+click whispers the first one." },
                { "M", "Lo mismo en «Siguiendo»: las piezas fabricadas que sigues dicen quién de la hermandad te las hace y se piden con el mismo clic.",
                    "Same under «Following»: crafted pieces you follow say which guildmate can make them and are requested with the same click." },
            },
        },
        {
            v = "1.3.0", d = "2026-12-10",
            items = {
                { "N", "Ventana nueva: tu personaje en el centro con todas las piezas alrededor, como en la ficha, y junto a cada una su % con los mismos colores que la barra (|cff9e9e9eFlojo|r, |cff1eff00Bien|r, |cff0070ddMuy bien|r, |cffff8000Dios|r); un |cff808080-|r gris si la casilla está vacía. El punto |cffb84dfflila|r sigue marcando lo que hay que mejorar. Clic en una pieza: sus mejoras a la derecha.",
                    "New window: your character in the middle with every piece around it, like the character sheet, and next to each one its % in the same colours as the bar (|cff9e9e9eUnder|r, |cff1eff00OK|r, |cff0070ddGreat|r, |cffff8000Godlike|r); a grey |cff808080-|r if the slot is empty. The |cffb84dffpurple|r dot still marks what to improve. Click a piece: its upgrades on the right." },
                { "N", "La ventana se puede hacer más grande: arrastra la esquina de abajo a la derecha (la lista de mejoras crece) y se acuerda del tamaño. Doble clic en la esquina la deja como estaba.",
                    "The window can be made bigger: drag the bottom right corner (the upgrade list grows) and it remembers the size. Double click the corner to put it back." },
                { "M", "El muñeco funciona como en la ficha de personaje: arrastra para girarlo, rueda para acercarlo y clic derecho arrastrando para moverlo (doble clic lo deja como estaba). Y queda centrado en su panel.",
                    "The model works like on the character sheet: drag to turn it, wheel to zoom and right drag to move it (double click resets it). And it sits centred in its panel." },
                { "A", "Mazmorras: el mismo objeto ya no sale repetido una vez por cada ala (Monasterio Escarlata).",
                    "Dungeons: the same item no longer shows once per wing (Scarlet Monastery)." },
                { "N", "Barrita «Tu equipo» arriba a la derecha con 4 tramos: |cff9e9e9eFlojo|r (menos del 70%), |cff1eff00Bien|r (70-90%), |cff0070ddMuy bien|r (90-105%) y |cffff8000Dios|r (105% o más). Compara tu equipo con lo normal a tu nivel (piezas verdes de tu nivel con stats de tu clase); las casillas vacías cuentan como 0.",
                    "Small «Your gear» bar at the top right with 4 parts: |cff9e9e9eUnder|r (below 70%), |cff1eff00OK|r (70-90%), |cff0070ddGreat|r (90-105%) and |cffff8000Godlike|r (105% or more). It compares your gear with what is normal at your level (green pieces of your level with stats for your class); empty slots count as 0." },
                { "N", "Nuevo apartado «Drops»: lo que sueltan los bichos fuera de las mazmorras y mejora esa pieza (las 15 mejores), con el bicho que más te conviene, su nivel, zona y probabilidad si se sabe. Clic: flecha al bicho.",
                    "New «Drops» section: what mobs outside dungeons drop that improves that piece (the best 15), with the mob that suits you best, its level, zone and drop chance if known. Click: waypoint to the mob." },
                { "N", "Estrella en cada mejora para seguirla: sale arriba en «Siguiendo», aunque mires otra pieza, y se guarda. Se quita sola cuando te la pones.",
                    "Star on every upgrade to follow it: it shows at the top under «Following», even while you look at another piece, and it's saved. It goes away by itself once you wear it." },
                { "M", "Misiones, Mazmorras, Drops y Fabricado se pliegan y despliegan con un clic en su título (se recuerda). Cada mejora ocupa dos líneas: el objeto con cuánto sube o baja ese hueco (+5%, -2%) y debajo de dónde sale. Las de mazmorra llevan un botón para abrirlas en Plan de Mazmorra.",
                    "Quests, Dungeons, Drops and Crafted fold and unfold with a click on their title (it's remembered). Each upgrade takes two lines: the item with how much it raises or lowers that slot (+5%, -2%) and below where it comes from. Dungeon ones have a button to open them in Dungeon Plan." },
                { "M", "En «Fabricado», las recetas de tus profesiones que aún no sabes salen como «Puedes aprender la receta», de dónde se saca (instructor, vendedor, botín, subasta...) y cuánta habilidad pide si te falta. Antes, si te faltaban más de 25 puntos salían como «Nadie aún».",
                    "In «Crafted», recipes of your professions you don't know yet show as «You can learn the recipe», where to get it (trainer, vendor, drop, auction house...) and the skill it needs if you're short. Before, if you were more than 25 points short they showed as «Nobody yet»." },
                { "M", "Los abalorios ya no cuentan: lo que valen está en su efecto de «Uso:» o «Equipar:», no en las stats, así que ni se marcan, ni bajan la barra, ni se buscan mejoras para ellos.",
                    "Trinkets no longer count: their worth is in their «Use:» or «Equip:» effect, not in stats, so they are not marked, do not lower the bar and no upgrades are searched for them." },
                { "A", "«Fabricado» no salía en algunos clientes (ni lo tuyo): ya se ven tus piezas, las de la hermandad y las que nadie sabe hacer aún. Si algo sigue sin salir, «/equipo diag» dice por qué.",
                    "«Crafted» was empty on some clients (even your own): your pieces, your guild's and the ones nobody can make yet show again. If something still doesn't show, «/equipo diag» says why." },
            },
        },
        {
            v = "1.2.0", d = "2026-12-08",
            items = {
                { "N", "Botón «Rol» arriba a la izquierda (Tanque, Sanador o DPS; el mismo que en Plan de Misiones): qué pieza conviene mejorar y las mejoras que propone se miran para ese rol. Antes, a un sacerdote de Sombras le proponía objetos de Espíritu y Sanación.",
                    "«Role» button at the top left (Tank, Healer or DPS; the same as in Quest Plan): which piece to improve and the upgrades it suggests follow that role. Before, a Shadow priest got Spirit and Healing items." },
                { "M", "Mismo fondo y borde que el resto de ventanas de Kaballaddon.", "Same background and border as the other Kaballaddon windows." },
                { "A", "Los nombres de las ranuras salen en el idioma elegido en Kaballaddon aunque el juego esté en otro.",
                    "Slot names follow the language chosen in Kaballaddon even if the game is in another one." },
            },
        },
        {
            v = "1.1.0", d = "2026-12-08",
            items = {
                { "N", "Nuevo apartado «Fabricado» en las mejoras de cada pieza: lo que puedes fabricar tú con tus profesiones (Plan de Oficios). Primero lo que ya sabes hacer (con lo que te falta), después lo que puedes aprender (instructor, vendedor, misión o subasta, y la habilidad que pide).",
                    "New \"Crafted\" section in each piece's upgrades: what you can craft yourself with your professions (Profession Plan). First what you already know how to make (with what you're missing), then what you can learn (trainer, vendor, quest or auction house, and the skill it needs)." },
                { "N", "Clic en una que ya sabes: abre Plan de Oficios. Clic en una por aprender: flecha a donde se aprende.",
                    "Click one you know: opens Profession Plan. Click one to learn: waypoint to where it's learnt." },
                { "N", "También lo que te puede hacer alguien de la hermandad (Hermandad: Ana): quién lo sabe hacer, si está en línea o cuándo se le vio. Clic: abre «Nuevo encargo» de Plan de Encargos ya rellenado; Mayús+clic: le susurras. Lo que se liga al recogerlo no sale, porque no te lo pueden dar.",
                    "Also what a guildmate can make for you (Guild: Ana): who knows it, whether they're online or when they were last seen. Click: opens Request Plan's «New request» already filled in; Shift+click: whisper them. Bind on pickup items don't show, as nobody can hand them to you." },
                { "N", "Y lo que se fabrica pero no sabe hacer nadie todavía (Nadie aún), con su precio en la subasta si se ha visto. Clic: lo pides en el Tablón de Plan de Encargos, por si alguien la aprende.",
                    "And what is crafted but nobody can make yet (Nobody yet), with its auction price if seen. Click: ask for it on Request Plan's board, in case someone learns it." },
                { "N", "Nueva columna a la izquierda de cada mejora: |cff40ff40^|r si sube el % de ese hueco, |cffff9933-|r si lo deja más o menos igual y |cff9d9d9dv|r si lo baja (el mismo % que ves a la izquierda). Con el ratón encima, el % que tendrías.",
                    "New column on the left of each upgrade: |cff40ff40^|r if it raises that slot's %, |cffff9933-|r if it stays about the same and |cff9d9d9dv|r if it lowers it (the same % shown on the left). Hover it for the % you'd get." },
                { "N", "Botón en el minimapa: clic abre Plan de Equipo con la pieza que más conviene mejorar; clic derecho, su página en Kaballaddon. Se quita desde esa página.",
                    "Minimap button: click opens Gear Plan on the piece most worth improving; right-click, its Kaballaddon page. Turn it off from that page." },
                { "N", "En la mano derecha, bajo «Mejoras para», eliges qué armas buscar: todas, de una mano o de dos manos. Se recuerda.",
                    "For the main hand, under «Upgrades for», pick which weapons to look for: all, one-handed or two-handed. It's remembered." },
            },
        },
        {
            v = "1.0.1", d = "2026-12-08",
            items = {
                { "A", "Con un arma a dos manos la mano izquierda vacía ya no se marca; con una de una mano sí.",
                    "With a two-handed weapon the empty off hand is no longer marked; with a one-hander it is." },
                { "A", "La información del Plan de Equipo al pasar el ratón por una pieza ya no desaparece al momento.",
                    "The Gear Plan info when hovering a piece no longer vanishes right away." },
            },
        },
        {
            v = "1.0.0", d = "2026-12-07",
            items = {
                { "N", "Llega Plan de Equipo: marca con un punto lila en la ficha de personaje la pieza más floja (o todas las que están por debajo de la media de tu equipo). Mira el nivel de objeto, la calidad y si los stats le van a tu clase.",
                    "Gear Plan arrives: a purple dot on the character sheet marks your weakest piece (or every piece below your gear's average). It looks at item level, quality and whether the stats suit your class." },
                { "N", "Ctrl+clic en una pieza de la ficha: dónde conseguir una mejora para esa casilla, con misiones (Plan de Misiones) y botín de las mazmorras de tu nivel (Plan de Mazmorra). Clic en una línea: flecha a la misión o ficha de la mazmorra.",
                    "Ctrl+click a piece on the sheet: where to get an upgrade for that slot, with quests (Quest Plan) and loot from dungeons for your level (Dungeon Plan). Click a line: waypoint to the quest or the dungeon's sheet." },
            },
        },
    },
})

if K.RegisterWindowName then K.RegisterWindowName("PlanDeEquipoFrame") end
