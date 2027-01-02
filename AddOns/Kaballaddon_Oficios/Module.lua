-- Kaballaddon · Plan de Oficios: se presenta al núcleo de Kaballaddon (novedades, versiones, menú y /kb oficios).
local ADDON, ns = ...
local K = Kaballaddon
if not K then return end

local function Open()
    if ns.oldRunning then K.AskReload() return end
    if ns.ToggleJournal then ns.ToggleJournal() end
end

K.RegisterModule({
    key = "oficios",
    title = "Plan de Oficios",
    folder = ADDON,
    version = ns.VERSION,
    icon = "Interface\\Icons\\Trade_BlackSmithing",
    atlas = "UI-HUD-MicroMenu-Professions-Up", -- el icono del botón de Profesiones del juego (si no existe, el de arriba)
    open = Open,
    -- para otros módulos (Plan de Encargos, Plan de Equipo): mis profesiones, si sé hacer un objeto y
    -- qué piezas de equipo puedo fabricar o aprender
    gear = function(accept) return ns.GearRecipes(accept) end,
    -- y qué piezas de equipo sabe hacer alguien de la hermandad (y quién)
    guildGear = function(accept) return ns.GuildGear(accept) end,
    guildCrafters = function(id) return ns.GuildCrafters(id) end,
    -- y todas las que se fabrican en el juego (con su precio en la subasta)
    allGear = function(accept) return ns.AllGearRecipes(accept) end,
    -- y, por zona, lo que dan para subir Minería, Herboristería, Desuello y Pesca (pestaña «Oficio en Zona»)
    levelZones = function(lines) return ns.LevelZones(lines) end,
    profs = function()
        local t = {}
        for line, p in pairs(ns.profs or {}) do t[line] = p.rank or 0 end
        return t
    end,
    knows = function(line, name)
        local book = ns.char and ns.char.recipes and ns.char.recipes[line]
        if not book or not next(book) or not name then return nil end
        if book[name] then return true end
        local low = name:lower()
        for recipe in pairs(book) do if type(recipe) == "string" and recipe:lower() == low then return true end end
        return false
    end,
    desc = {
        "Qué hacer en cada profesión para subirla o ganar oro: dónde recoger, qué fabricar y qué vender, con nodos y ruta en el mapa.",
        "What to do in each profession to level it or make gold: where to gather, what to craft and sell, with nodes and a route on the map.",
    },
    status = function()
        if ns.oldRunning or not ns.char then return { ns.L("El Plan de Oficios antiguo sigue activo en esta sesión: recarga para usar el módulo.") } end
        local lines = {}
        lines[#lines + 1] = ns.L("Objetivo y zonas: ") .. ns.ModeText()
        lines[#lines + 1] = ns.L("Objetivo de oro: ") .. (ns.char.goal and ns.Money(ns.char.goal) or ns.L("sin objetivo"))
        local profs = {}
        for _, p in pairs(ns.profs or {}) do
            if p.name then profs[#profs + 1] = ("%s %s"):format(p.name, tostring(p.rank or "?")) end
        end
        table.sort(profs)
        if #profs > 0 then lines[#lines + 1] = ns.L("Profesiones: ") .. table.concat(profs, " · ") end
        local n = ns.GuildCraftCount and ns.GuildCraftCount() or 0
        if n > 0 then lines[#lines + 1] = (ns.L("Recetas de equipo de la hermandad: de %d compañeros")):format(n) end
        return lines
    end,
    actions = function()
        if ns.oldRunning or not ns.char then return {} end
        return {
            { text = ns.L("Abrir el plan"), func = function() ns.ShowWindow("plan") end,
                tip = ns.L("Una tarjeta por profesión con lo que toca ahora y sus botones (lo mismo que /oficios).") },
            { text = ns.L("Oficio en Zona"), func = function() ns.ShowWindow("zonas") end,
                tip = ns.L("Zonas donde subir Minería, Herboristería, Desuello y Pesca, con el mapa y las misiones que puedes hacer allí.") },
            { text = ns.L("Tutorial de Plan de Oficios"), func = function() ns.ShowTutorial(1) end },
            { text = ns.L("Mostrar u ocultar el recuadro"), keepOpen = true, func = function() ns.ToggleTracker() end },
            { text = ns.MinimapButtonShown() and ns.L("Botón en el minimapa: sí") or ns.L("Botón en el minimapa: no"), keepOpen = true,
                func = function() ns.ToggleMinimapButton(); K.RefreshMain() end },
            { text = ns.SellButtonShown() and ns.L("¿Vendo o espero?: minimapa: sí") or ns.L("¿Vendo o espero?: minimapa: no"), keepOpen = true,
                tip = ns.L("Un botón con una moneda en el minimapa que abre «¿Vendo o espero?»."),
                func = function() ns.ToggleSellButton(); K.RefreshMain() end },
        }
    end,
    tutorial = function()
        if ns.oldRunning or not ns.char then return nil end
        ns.ShowTutorial(1)
        return _G.KbOficiosTutorial
    end,
    slash = function(msg)
        if ns.oldRunning then K.AskReload() return end
        if SlashCmdList.KBOFICIOS then SlashCmdList.KBOFICIOS(msg or "") end
    end,
    report = function()
        if ns.oldRunning then
            K.Print(ns.L("El Plan de Oficios antiguo sigue activo en esta sesión: recarga para usar el módulo."), "Oficios")
        elseif ns.Report then
            ns.Report()
        end
    end,
    menu = function()
        if ns.oldRunning or not ns.char then return nil end
        return {
            { text = ns.L("Abrir el plan"), func = function() ns.ShowWindow("plan") end },
            { text = ns.L("Oficio en Zona"), func = function() ns.ShowWindow("zonas") end },
            { text = ns.L("Opciones"), func = function() ns.ShowWindow("opciones") end },
            { text = ns.L("Mostrar u ocultar el recuadro"), func = function() ns.ToggleTracker() end },
            { text = ns.L("Tutorial"), func = function() ns.ShowTutorial(1) end },
            { text = ns.L("Filtro de recolección (mapa y minimapa)..."), func = function() ns.FilterMenu() end },
        }
    end,
    -- Quien sigue con Plan de Oficios 3.x sin Kaballaddon (para la pestaña Versiones)
    peers = function()
        local out = {}
        if not (ns.db and ns.db.peers) then return out end
        for name, p in pairs(ns.db.peers) do
            if p.v and K.CompareVersions(p.v, "4.0.0") < 0 then
                out[name] = { v = p.v, seen = p.seen, title = K.TitleOf and K.TitleOf("oficios") or "Plan de Oficios" }
            end
        end
        return out
    end,
    changelog = {
        {
            v = "4.15.1", d = "2027-01-02",
            items = {
                { "A", "«¿Vendo o espero?»: el escaneo ya no se queda clavado en el 99% cuando aún falta media subasta (pasaba después de escanear una subasta neutral). Si hay más objetos de los esperados, dice cuántos lleva leídos.",
                    "«Sell or wait?»: the scan no longer sits at 99% with half the auction house still to go (it happened after scanning a neutral auction house). If there is more than expected, it says how many it has read." },
            },
        },
        {
            v = "4.15.0", d = "2027-01-02",
            items = {
                { "N", "En la ventana de profesiones, debajo de cada receta: lo que cuestan los materiales y lo que ganas vendiéndola, con los precios de «¿Vendo o espero?» y de cuándo son. Pasa el ratón por encima para ver la cuenta entera.",
                    "In the profession window, under each recipe: what the materials cost and what you make selling it, with the prices from «Sell or wait?» and how old they are. Hover it to see the full breakdown." },
                { "M", "Las casillas de las Opciones de «¿Vendo o espero?» (tu bando, neutral y Auctionator) valen también para las recetas. El coste y beneficio de Auctionator se apaga para no salir repetido; si marcas su casilla, vuelve.",
                    "The checkboxes in the Options of «Sell or wait?» (your faction, neutral and Auctionator) now apply to recipes too. Auctionator's cost and profit is turned off so it doesn't show twice; tick its box to bring it back." },
            },
        },
        {
            v = "4.14.1", d = "2027-01-02",
            items = {
                { "A", "Vuelve a verse quién de la hermandad te puede fabricar una pieza (en Plan de Equipo): desde la 4.8.0 se perdía lo que contaban los compañeros. También se pierde menos del ritmo de recolección que comparten.",
                    "You can again see who in the guild can craft a piece for you (in Gear Plan): since 4.8.0, what guildmates shared was being lost. Less of the gathering pace they share is lost too." },
            },
        },
        {
            v = "4.14.0", d = "2027-01-02",
            items = {
                { "N", "«¿Vendo o espero?» nueva, con el aspecto de los demás planes y una pestaña por subasta: la de tu bando y la neutral. En Opciones puedes separar la lista en grupos que se pliegan con un clic en su título. Si abres una subasta neutral, sale directamente la suya.",
                    "New «Sell or wait?», with the look of the other plans and one tab per auction house: your faction's and the neutral one. In Options you can split the list into groups you can fold by clicking their title. If you open a neutral auction house, its tab shows straight away." },
                { "M", "Si tienes Auctionator, su precio al pasar el ratón viene apagado, porque no dice de qué subasta es. Lo enciendes en las Opciones de «¿Vendo o espero?»; comprar y vender con Auctionator sigue igual.",
                    "If you have Auctionator, its price on hover is off by default, because it does not say which auction house it is from. Turn it on in the Options of «Sell or wait?»; buying and selling with Auctionator is unchanged." },
                { "N", "Botón de «¿Vendo o espero?» en el minimapa, con una moneda. Viene apagado: se enciende en la página de Plan de Oficios en Kaballaddon o en sus Opciones.",
                    "«Sell or wait?» button on the minimap, with a coin. It is off by default: turn it on in Profession Plan's Kaballaddon page or in its Options." },
                { "N", "Precio de subasta al pasar el ratón por un objeto, diciendo de qué subasta es y de cuándo. En las Opciones de «¿Vendo o espero?» eliges cuáles salen: la de tu bando (encendida) y la neutral (apagada hasta que la marques).",
                    "Auction price when you hover an item, saying which auction house it is from and how old it is. In the Options of «Sell or wait?» you choose which ones show: your faction's (on) and the neutral one (off until you tick it)." },
                { "A", "Escanear en las subastas neutrales (Gadgetzan, Bahía del Botín y Vista Eterna) ya funciona. Como tienen menos objetos, el escaneo no contaba como completo y sus precios se mezclaban con los de tu bando. Ahora van aparte: en una subasta neutral, «¿Vendo o espero?» enseña los precios de allí, y no se comparten con la hermandad. Si habías escaneado en una, escanea otra vez la de tu bando para ponerla al día.",
                    "Scanning at the neutral auction houses (Gadgetzan, Booty Bay and Everlook) now works. As they have fewer items, the scan did not count as complete and its prices got mixed with your faction's. They are now kept apart: at a neutral auction house, «Sell or wait?» shows the prices there, and they are not shared with the guild. If you had scanned at one, scan your faction's again to bring it up to date." },
            },
        },
        {
            v = "4.13.0", d = "2026-12-26",
            items = {
                { "N", "Rutas propias: el botón nuevo del mapa grande (un mapa, en los iconos de la izquierda) abre las rutas de la zona. Pulsa «Crear ruta» y haz clic en los nodos o las huellas de desuello que quieras unir; con «Trazo libre» pones puntos donde quieras, para rodear una montaña. Ponle nombre y color, y edítala cuando quieras.",
                    "Your own routes: the new button on the world map (a map, among the icons on the left) opens the zone's routes. Press «Create route» and click the nodes or skinning paw prints you want to join; with «Free draw» you put points anywhere, to go around a mountain. Give it a name and a colour, and edit it whenever you like." },
                { "N", "Rutas de la hermandad: comparte una ruta tuya con un botón y les sale a todos con tu nombre, aunque no estéis conectados a la vez. Solo su autor puede cambiarla; los demás pueden copiarla y editar su copia.",
                    "Guild routes: share one of your routes with a button and everyone sees it with your name, even if you are not online at the same time. Only its author can change it; others can copy it and edit their copy." },
                { "N", "Cada ruta lleva el icono de su profesión (Minería, Herboristería, Desuello o Pesca; puede llevar varias). Sale solo según los nodos que unas y lo puedes cambiar. En la lista, enciende solo las profesiones que te interesen.",
                    "Each route carries its profession's icon (Mining, Herbalism, Skinning or Fishing; it can have several). It is set from the nodes you join and you can change it. In the list, turn on only the professions you care about." },
                { "N", "Di qué se encuentra en tu ruta: los nodos que unes se apuntan solos y, con el botón «Qué se encuentra», marcas a mano menas, hierbas o cueros. En la lista se ven sus iconos y, con el ratón encima, el detalle.",
                    "Say what you find on your route: the nodes you join are noted by themselves and, with the «What's here» button, you mark ores, herbs or leather by hand. The list shows their icons and, on mouseover, the detail." },
                { "N", "La ruta que cargas en cada zona (la automática, una tuya o una de la hermandad) se ve en el mapa y el minimapa, y la flecha del plan la sigue.",
                    "The route you load in each zone (the automatic one, yours or a guild one) shows on the map and minimap, and the plan's arrow follows it." },
            },
        },
        {
            v = "4.12.1", d = "2026-12-17",
            items = {
                { "A", "Oficio en Zona: las zonas de tu nivel que son en parte de más nivel (Tanaris o Tierras del Interior con nivel 40) ya no desaparecen de la lista en modo Seguro: salen con su aviso. Y las zonas que ya te quedan muy bajas (las de inicio, o las capitales para pescar) bajan en la lista en vez de taparlas.",
                    "Profession in Zone: zones of your level that are partly higher (Tanaris or The Hinterlands at level 40) no longer vanish from the list in Safe mode: they show up with their warning. And zones that are already far too low for you (starting zones, or capital cities for fishing) go down the list instead of hiding them." },
                { "A", "Artesano de Pesca, Cocina y Primeros auxilios: el libro de la tarjeta ya no se pone verde («¡Ya puedes entrenarlo!») hasta que tienes 225. Con 224 Dirge Quikcleave, Nat Pagle o los doctores aún no te dan la misión; ahora te dice que llegues a 225 primero.",
                    "Artisan Fishing, Cooking and First Aid: the card's book no longer turns green («You can train it now!») until you have 225. At 224 Dirge Quikcleave, Nat Pagle or the doctors won't give you the quest yet; now it tells you to reach 225 first." },
                { "A", "Al usar un objeto de las bolsas (por ejemplo, aprender una receta con clic derecho) ya no debería salir «Kaballaddon_Oficios has been blocked». Podía pasar después de abrir el mapa o elegir una receta desde Plan de Oficios.",
                    "Using an item from your bags (for example, right-clicking a recipe to learn it) should no longer show «Kaballaddon_Oficios has been blocked». It could happen after opening the map or picking a recipe from Profession Plan." },
            },
        },
        {
            v = "4.12.0", d = "2026-12-16",
            items = {
                { "N", "Varias zonas para recoger, despellejar y pescar, por si en la mejor hay mucha gente: al pasar el ratón por la línea de la profesión sale «Otras zonas» (hasta 3 más, con su nivel y lo que dan por hora). Gira la rueda encima de la línea (o Ctrl+clic) para ir a otra; la flecha, el mapa y el plan cambian con ella. En el diario, botón «Otra zona». Tu elección dura 3 horas y luego vuelve sola a la mejor.",
                    "Several zones to gather, skin and fish in, in case the best one is crowded: hover the profession line to see «Other zones» (up to 3 more, with their level and what they give per hour). Scroll the wheel over the line (or Ctrl+click) to switch; the arrow, the map and the plan follow. In the journal, «Other zone» button. Your choice lasts 3 hours and then goes back to the best one by itself." },
            },
        },
        {
            v = "4.11.0", d = "2026-12-15",
            items = {
                { "N", "En la ventana de profesiones, pon el ratón encima de «Crear» o «Crear todo» y te dice cuánto vas a tardar (por ejemplo, las 3 barras de oro). Mientras fabricas varias seguidas, encima de «Crear todo» sale cuánto falta.",
                    "In the profession window, hover «Create» or «Create All» to see how long it will take (for example, all 3 gold bars). While crafting several in a row, the time left shows above «Create All»." },
                { "A", "«¿Vendo o espero?» vuelve a mostrar los cobres (2s 70c en vez de 2s) en las columnas Ahora y Normal y en la línea «normal» de la gráfica: antes se cortaban y el precio parecía más bajo de lo que es.",
                    "«Sell or wait?» shows copper again (2s 70c instead of 2s) in the Now and Normal columns and on the chart's «normal» line: it used to be cut off, making prices look lower than they are." },
                { "A", "Lo que llevas en la bolsa de componentes ya cuenta: sale en «¿Vendo o espero?» y en los consejos del plan.",
                    "Items in your reagent bag now count: they show in «Sell or wait?» and in the plan's advice." },
                { "M", "En la lista de AddOns sale como «Plan de Oficios», dentro de Kaballaddon, sin repetir «Kaballaddon ·» delante.", "In the AddOns list it shows as \"Profession Plan\" under Kaballaddon, without repeating \"Kaballaddon ·\" in front." },
            },
        },
        {
            v = "4.10.0", d = "2026-12-15",
            items = {
                { "N", "En la ventana de profesiones, al lado de cada receta con la flechita verde sale en pequeño la probabilidad de subir un punto al fabricarla (100% las naranjas; baja en las amarillas y las verdes). Con el ratón encima: cuántas veces hay que fabricarla de media por punto y a qué nivel deja de dar puntos. Se quita en Opciones → Plan.",
                    "In the profession window, next to each recipe with the little green arrow, you now see in small print the chance of a skill point when you craft it (100% for orange; lower for yellow and green). Hover it: how many crafts per point on average and at what level it stops giving points. Turn it off in Options → Plan." },
            },
        },
        {
            v = "4.9.3", d = "2026-12-14",
            items = {
                { "M", "Cuando un compañero comparte precios, el aviso del chat solo cuenta los que son más nuevos que los tuyos (los que cambian tu lista). Si ninguno lo es, no sale aviso.",
                    "When a guildmate shares prices, the chat notice only counts the ones newer than yours (the ones that change your list). If none are, there is no notice." },
                { "M", "«¿Vendo o espero?»: arriba sale cuándo fue el último escaneo completo de la subasta (tuyo o de Auctionator), para que sepas lo al día que está la lista. Si un escaneo se para antes de acabar (al ir a Vender, cerrar la subasta o tardar demasiado), no cuenta y en el chat sale «Escaneo parcial».",
                    "«Sell or wait?»: the top shows when the last complete auction house scan was (yours or Auctionator's), so you know how up to date the list is. If a scan stops before it finishes (going to Sell, closing the auction house or taking too long), it doesn't count and the chat says «Partially Scanned»." },
            },
        },
        {
            v = "4.9.2", d = "2026-12-14",
            items = {
                { "A", "«¿Vendo o espero?» enseñaba en AHORA el precio del último escaneo que tenía ese objeto, aunque fuera de ayer, y no el de la subasta que tenías delante. Ahora, al mirar un objeto en la subasta (para comprar o para vender), su precio pasa a ser el de ahora mismo.",
                    "«Sell or wait?» showed under NOW the price from the last scan that had that item, even if it was from yesterday, instead of the auction house in front of you. Now, when you look at an item at the auction house (to buy or to sell), its price becomes the current one." },
            },
        },
        {
            v = "4.9.1", d = "2026-12-13",
            items = {
                { "A", "Al abrir Plan de Oficios justo después de entrar o de /reload (o en combate) a veces decía «Aún no veo tus profesiones» aunque las tuvieras: ahora calcula el plan al abrirlo y, en combate, avisa de que sale al terminar.",
                    "Opening Profession Plan right after logging in or /reload (or in combat) sometimes said «I can't see your professions yet» even though you had them: it now works out the plan when opened and, in combat, says it shows when combat ends." },
            },
        },
        {
            v = "4.9.0", d = "2026-12-13",
            items = {
                { "A", "Rango Experto de Primeros auxilios, Cocina y Pesca: el libro de instructor y el aviso de tope ya no te mandan a tu instructor (no lo enseña), sino a quien vende el libro, y en su sitio de verdad (Deneb Walker en Stromgarde, Tierras Altas de Arathi).",
                    "Expert First Aid, Cooking and Fishing: the trainer book and the cap warning no longer send you to your trainer (who can't teach it) but to whoever sells the book, at their real spot (Deneb Walker in Stromgarde, Arathi Highlands)." },
                { "M", "«¿Vendo o espero?» nueva: con la moneda del Plan de Oficios, filas más claras con una barrita del color del consejo y una gráfica de líneas del precio de las 2 últimas semanas con el día de la semana y el mejor día para vender (pincha un objeto para ver la suya). La lista se desplaza con la rueda del ratón y la ventana se estira por la esquina.",
                    "New «Sell or wait?»: with the Profession Plan coin, clearer rows with a bar in the advice colour and a line chart of the last 2 weeks with the day of the week and the best day to sell (click an item to see its own). The list scrolls with the mouse wheel and the window resizes from the corner." },
                { "M", "En la subasta, el botón ahora dice «¿Vendo o espero?» con la moneda y abre esa ventana. Mayús+clic escanea; también con «Escanear subasta» dentro de la ventana, que sale en gris si la subasta no está abierta.",
                    "At the auction house the button now says «Sell or wait?» with the coin and opens that window. Shift+click scans; so does «Scan auction house» inside the window, greyed out when the auction house is closed." },
                { "M", "Fichas del recuadro nuevas, cortas y fáciles de leer: el icono y el nivel arriba (162 / 225), qué hacer en una línea, los avisos con su icono, los datos clave en dos columnas (Ritmo, Coste, Beneficio...), lo que recoger, vender o te falta en una lista con su icono y su precio, y qué hace cada clic abajo. Fuera lo que ya sabes (nodos conocidos, de dónde salen las medidas...).",
                    "New tracker tooltips, short and easy to read: icon and level at the top (162 / 225), what to do in one line, warnings with their icon, key facts in two columns (Pace, Cost, Profit...), what to gather, sell or what you're missing as a list with icons and prices, and what each click does at the bottom. Gone is what you already know (known nodes, where measurements come from...)." },
                { "A", "Al pulsar una profesión del recuadro (o su tarjeta) ya se elige la receta aconsejada: antes solo se abría la ventana. Si la profesión ya estaba abierta, ya no se cierra: elige la receta. También en Encantamiento.",
                    "Clicking a profession in the tracker (or its card) now selects the suggested recipe: before, it only opened the window. If the profession was already open, it no longer closes: it selects the recipe. Enchanting too." },
            },
        },
        {
            v = "4.8.0", d = "2026-12-12",
            items = {
                { "N", "Recolección por HORA: el plan ya no cuenta como si todos los nodos estuvieran siempre ahí. Mide lo que recoges de verdad en cada zona (minutos recogiendo y nodos de cada tipo) y elige la zona por oro por hora o puntos por hora. Así, 15 nodos de Invernalia que siempre hay le ganan a 5 de Gromsanguina que casi nunca salen, aunque cada una valga más.",
                    "Gathering per HOUR: the plan no longer assumes every node is always up. It measures what you really gather in each zone (minutes gathering and nodes of each kind) and picks the zone by gold per hour or points per hour. So 15 Wintersbite nodes that are always there beat 5 Gromsblood nodes that hardly ever spawn, even if each one is worth more." },
                { "N", "El ritmo se comparte con la hermandad: lo que mide cada uno ayuda a todos. Lo reciente pesa más (lo de hace dos semanas cuenta la mitad), porque la competencia cambia.",
                    "The pace is shared with the guild: what each one measures helps everyone. Recent data weighs more (two weeks old counts half), since competition changes." },
                { "M", "En el recuadro, la línea «Ritmo»: oro por hora o puntos por hora, y si está medido (cuántas horas) o estimado por los puntos conocidos de la zona. El tiempo en grifo, muerto o fuera de la zona no cuenta. /oficios informe dice cuántas zonas hay medidas.",
                    "In the tracker, the «Pace» line: gold or points per hour, and whether it's measured (how many hours) or estimated from the zone's known spots. Time on a flight, dead or outside the zone doesn't count. /oficios informe says how many zones are measured." },
            },
        },
        {
            v = "4.7.1", d = "2026-12-12",
            items = {
                { "A", "Zonas «seguras» que no lo eran: solo se miraba que la zona empezara cerca de tu nivel, no hasta dónde llega. Con nivel 39 te mandaba a Tierras del Interior (40-50), con leones de 47. Ahora una zona es segura si ni su parte más alta pasa de 4 niveles por encima de ti (recolección, pesca, oro y la pestaña de zonas para subir).",
                    "«Safe» zones that weren't: only the zone's lowest level was checked, not how high it goes. At level 39 it sent you to the Hinterlands (40-50), with level 47 lions. Now a zone is safe only if not even its highest part is more than 4 levels above you (gathering, fishing, gold and the zones-to-level tab)." },
                { "M", "Desuello en modo seguro: las zonas con partes de mucho más nivel van al final, y avisa si alrededor de tus bichos hay otros más fuertes.",
                    "Skinning in safe mode: zones with much higher parts go last, and it warns if there are stronger mobs around yours." },
                { "M", "Si no hay ninguna zona segura para lo que buscas, lo dice claramente en vez de mandarte sin avisar.",
                    "If there's no safe zone for what you need, it says so plainly instead of sending you there without warning." },
            },
        },
        {
            v = "4.7.0", d = "2026-12-12",
            items = {
                { "M", "Las pestañas Plan y Oficio en Zona van debajo del título, a la izquierda, como en Plan de Misiones, y Opciones arriba a la derecha, junto a la X; Objetivo y Zonas pasan a la derecha. Sus opciones ya no son puntos redondos: son botones dorados unidos, el elegido con borde dorado (también en Opciones).",
                    "The Plan and Profession in Zone tabs sit under the title, on the left, like in Quest Plan, and Options at the top right, next to the X; Goal and Zones move to the right. Their choices are no longer round dots: they are joined gold buttons, the chosen one with a gold edge (in Options too)." },
                { "M", "Oficio en Zona: pulsar cualquier marca del mapa (misión, mena, hierba o bicho) te pone la flecha de TomTom o, si no lo tienes, un punto en el mapa del juego.",
                    "Profession in Zone: clicking any mark on the map (quest, ore, herb or mob) gives you a TomTom arrow or, if you don't have it, a pin on the game map." },
                { "M", "Oficio en Zona: el filtro de debajo del mapa va por secciones (Menas, Hierbas, Desuello y Misiones) con su icono. Cada sección se despliega y enseña lo que hay en ese mapa, con cuántos hay, para quitar uno a uno los nodos, bichos o misiones que no te interesan.",
                    "Profession in Zone: the filter under the map is now split into sections (Ores, Herbs, Skinning and Quests) with their icon. Each section unfolds to show what's on that map, and how many, so you can hide the nodes, mobs or quests you don't care about one by one." },
                { "A", "Oficio en Zona: al desmarcar un oficio ya no cambia la misión elegida ni la zona que estabas viendo.",
                    "Profession in Zone: unticking a profession no longer changes the chosen quest or the zone you were looking at." },
                { "M", "Oficio en Zona más ordenado: las profesiones que cuentan van arriba en pequeño (solo las que tienes) y el mapa gana el sitio de la columna de ajustes. Cada zona tiene sus secciones «Oficios» y «Misiones», que se pliegan y despliegan, y cada profesión dice entre qué habilidades conviene esa zona (en verde si estás dentro), por ejemplo «Minería [125-225]».",
                    "Profession in Zone is tidier: the professions that count sit small at the top (only the ones you have) and the map takes the settings column's space. Each zone has «Professions» and «Quests» sections that fold and unfold, and each profession says between which skills the zone is worth it (green if you're inside), e.g. «Mining [125-225]»." },
                { "N", "Casilla «Ocultar grises» encima de la lista de zonas (viene desmarcada): quita las misiones grises (las que salen en gris en la lista), también del mapa. Si una cadena tiene algún paso que no es gris, se queda entera.",
                    "«Hide grey» box above the zone list (unticked by default): it hides grey quests (the ones shown in grey in the list), from the map too. If a chain has any step that isn't grey, it stays whole." },
                { "N", "Oficio en Zona: ya puedes ver todas las misiones de cada zona («... y N misiones más» se pulsa para verlas). Cada línea lleva sus recompensas a la derecha (pasa el ratón para ver el objeto), una calavera si es de mazmorra y «(cadena)» si es parte de una; los pasos de una misma cadena salen anidados debajo del anterior.",
                    "Profession in Zone: you can now see every quest of each zone (click «... and N more quests» to see them). Each line shows its rewards on the right (hover to see the item), a skull if it's a dungeon quest and «(chain)» if it belongs to one; the steps of a chain are nested under the previous one." },
                { "N", "Libro de instructor a la derecha de la barra de cada profesión en la pestaña Plan (los números del rango pasan encima de la barra): al pasar el ratón te dice el siguiente rango, quién lo enseña y dónde (instructor, libro o misión), cuánto cuesta y qué te pide (nivel y habilidad, en verde si ya lo cumples). Clic: flecha y mapa abierto en el sitio.",
                    "Trainer book to the right of each profession's bar on the Plan tab (the rank numbers move above the bar): hover it to see the next rank, who teaches it and where (trainer, book or quest), how much it costs and what it requires (level and skill, green if you already meet it). Click: arrow and the map opened on the spot." },
                { "N", "El libro lleva una flecha verde cuando ya conviene ir al instructor (te falta poco para el tope y tienes el nivel). Por eso la tarjeta ya no repite «Instructor más cercano»; al tope sigue avisando en rojo.",
                    "The book shows a green arrow when it's time to visit the trainer (you're close to the cap and have the level). So the card no longer repeats «Nearest trainer»; at the cap it still warns in red." },
                { "N", "En el texto de las tarjetas: detrás de cada sitio sale un botoncito de mapa que lo abre y lo marca (con TomTom, su flecha; sin TomTom, la chincheta del juego), y al pasar el ratón por un objeto ves su ficha (Mayús+clic lo pega en el chat).",
                    "In the card text: each place gets a small map button that opens and marks it (with TomTom, its arrow; without TomTom, the game's map pin), and hovering an item shows its tooltip (Shift+click links it in chat)." },
                { "N", "En la línea «Zona:» de las tarjetas, la chincheta, el nombre de la zona y su nivel se pueden pulsar: abren el mapa del juego en esa zona.",
                    "On the cards' «Zone:» line, the pin, the zone name and its level are clickable: they open the game map on that zone." },
                { "M", "El recuadro ya no abre las opciones con el clic derecho: están en la tuerca de su cabecera.",
                    "The tracker no longer opens the options with right-click: they're on the gear in its header." },
                { "M", "El botón del minimapa lleva un fondo oscuro detrás del icono para que se distinga bien sobre el mapa.",
                    "The minimap button has a dark background behind the icon so it stands out on the map." },
                { "M", "Plan de Oficios usa ahora el icono del botón de Profesiones del juego (martillo y pico) en el minimapa, en su ventana, en /kb y en la lista de addons.",
                    "Profession Plan now uses the game's Professions button icon (hammer and pick) on the minimap, in its window, in /kb and in the addon list." },
                { "A", "Después de pulsar «Plan: escanear» la subasta ya no dice que la estás usando demasiado al «Crear subasta»: el escaneo pide los resultados con calma y se para solo en cuanto te pones a vender.",
                    "After pressing «Plan: scan», the auction house no longer says you're using it too much when you «Create auction»: the scan asks for results calmly and stops by itself as soon as you start selling." },
                { "M", "Botón del minimapa: clic abre Plan de Oficios en la pestaña Plan (antes, en Opciones) y clic derecho, su página en Kaballaddon (el recuadro se muestra u oculta desde esa página). El cuadro de ayuda es igual que el de los demás planes.",
                    "Minimap button: click opens Profession Plan on the Plan tab (it used to open Options) and right-click, its Kaballaddon page (show or hide the tracker from that page). The tooltip matches the other plans." },
            },
        },
        {
            v = "4.6.0", d = "2026-12-10",
            items = {
                { "N", "Pestaña nueva «Oficio en Zona»: las zonas donde subir Minería, Herboristería, Desuello y Pesca con tu habilidad de ahora, y las misiones que puedes hacer allí a la vez (con Plan de Misiones y Questie).",
                    "New «Profession in Zone» tab: the zones where you can level Mining, Herbalism, Skinning and Fishing with your current skill, and the quests you can do there at the same time (with Quest Plan and Questie)." },
                { "N", "En el centro, el mapa de la zona con las menas, hierbas y bichos que te dan puntos (pequeños y medio transparentes) y las misiones; debajo eliges qué se ve. Clic en una misión: se marca en el mapa, aunque esté en otra zona. Clic derecho: punto en TomTom.",
                    "In the middle, the zone map with the ores, herbs and mobs that give you points (small and semi-transparent) and the quests; below, you choose what shows. Click a quest: it is marked on the map, even if it is in another zone. Right-click: TomTom waypoint." },
                { "N", "Cada zona se despliega o se pliega con un clic, y los ajustes de la izquierda se pueden esconder para dejar sitio.",
                    "Each zone expands or collapses with a click, and the settings on the left can be hidden to make room." },
                { "M", "La ventana es nueva: las tres pestañas (Plan, Oficio en Zona y Opciones) tienen el mismo tamaño y aspecto, se estira por la esquina (doble clic: tamaño normal) y siempre abre en Plan. Con la ventana ancha, las tarjetas del Plan y las Opciones van en columnas.",
                    "New window: the three tabs (Plan, Profession in Zone and Options) share size and look, it stretches from the corner (double click: normal size) and always opens on Plan. With a wide window, the Plan cards and the Options go in columns." },
            },
        },
        {
            v = "4.5.1", d = "2026-12-10",
            items = {
                { "A", "Plan de Equipo vuelve a ver las piezas que se pueden fabricar (las tuyas, las de la hermandad y las que nadie sabe hacer aún): en algunos clientes no salía ninguna.",
                    "Gear Plan sees craftable pieces again (yours, your guild's and the ones nobody can make yet): on some clients none showed up." },
                { "M", "Plan de Equipo te avisa de todas las recetas de equipo de tus profesiones que puedes aprender, aunque aún te falte mucha habilidad (antes solo hasta 25 puntos por encima).",
                    "Gear Plan tells you about every gear recipe of your professions you can learn, even if you still need a lot of skill (before, only up to 25 points above yours)." },
            },
        },
        {
            v = "4.5.0", d = "2026-12-08",
            items = {
                { "N", "Pesca en el plan: en Subir te dice en qué zona pescar para tu nivel de Pesca (la más cercana que te venga bien), con el cebo y la flecha; en Oro, el pescado que más vale en tu subasta de lo que ya pescas bien (Pez Desviado, Bocanegra aceitosa, Anguila escamapiedra, Pargo aleta de noche...) y dónde sale. Antes la Pesca no salía en el plan.",
                    "Fishing in the plan: in Level it tells you which zone to fish in for your Fishing skill (the closest one that suits you), with the lure and the arrow; in Gold, the most valuable fish at your auction house among those you already catch well (Deviate Fish, Oily Blackmouth, Stonescale Eel, Nightfin Snapper...) and where it is. Before, Fishing didn't show in the plan." },
                { "A", "El idioma sigue al de Kaballaddon (/kb idioma): el botón del minimapa, el recuadro y el diario ya no se quedan en el idioma anterior. /oficios idioma lo cambia para todos los módulos.",
                    "The language follows Kaballaddon's (/kb idioma): the minimap button, tracker and journal no longer stay in the old language. /oficios idioma changes it for every module." },
                { "M", "Menos trabajo para el ordenador: el plan ya no se rehace cada 3 segundos en combate ni con el recuadro y el diario cerrados (como mucho cada 9 s; lo importante, como cambios en bolsas o de zona, sigue siendo al momento).",
                    "Less work for your computer: the plan is no longer rebuilt every 3 seconds in combat or with the tracker and journal closed (at most every 9 s; what matters, like bag or zone changes, is still instant)." },
                { "M", "Las ventanas grandes llevan el mismo borde dorado que las de Kaballaddon.", "Big windows have the same gold border as Kaballaddon's." },
            },
        },
        {
            v = "4.4.0", d = "2026-12-08",
            items = {
                { "N", "Encantadores: ¿desencanto o vendo? Para cada arma o armadura verde, azul o morada de tus bolsas compara lo que suele salir al desencantarla (polvo, esencia o fragmento × su precio en la subasta) con lo que te dan al venderla. Lo ves al pasar el ratón por la pieza, en la tarjeta de Encantamiento y en «¿Vendo o espero?» (DESENCANTA).",
                    "Enchanters: disenchant or sell? For each green, blue or purple weapon or armor in your bags it compares what disenchanting usually gives (dust, essence or shard × its auction price) with what selling it gets you. You see it when hovering the piece, on the Enchanting card and in «Sell or wait?» (DISENCHANT)." },
                { "M", "Desencantar tiene que ganar por más de un 15% (lo que sale va a suerte). Lo ligado solo se compara con el vendedor, si no llegas a la habilidad te dice cuánta hace falta y, si lo que sale te falta para subir, cuenta lo que te costaría comprarlo.",
                    "Disenchanting has to win by more than 15% (what you get is random). Bound items are only compared with the vendor, if your skill is too low it tells you how much you need and, if what comes out is what you need to level up, it counts what buying it would cost." },
                { "M", "La tarjeta de Oro ya no te aconseja vender lo que conviene desencantar.",
                    "The Gold card no longer tells you to sell what is worth disenchanting." },
                { "N", "Plan de Equipo usa tus recetas: qué piezas de equipo de tus profesiones sabes hacer o puedes aprender (con dónde y cuánto cuesta).",
                    "Gear Plan uses your recipes: which gear pieces from your professions you can make or learn (with where and how much)." },
                { "N", "Cada uno cuenta a la hermandad las piezas de equipo que sabe fabricar (al entrar y al abrir la ventana de su profesión). Se guarda, así que cuentan también los que no están: Plan de Equipo te dice quién te puede hacer cada mejora.",
                    "Everyone tells the guild which gear pieces they can craft (on login and when opening their profession window). It's saved, so offline members count too: Gear Plan tells you who can make each upgrade for you." },
            },
        },
        {
            v = "4.3.2", d = "2026-12-08",
            items = {
                { "M", "Fuera el botón \"Otra opción\" y la rueda del ratón en el recuadro: el plan te dice una sola cosa, la mejor.",
                    "The \"Another option\" button and the mouse wheel on the tracker are gone: the plan tells you one thing, the best one." },
                { "M", "Para abrir la profesión, pulsa el icono de su tarjeta (ya no hay botón \"Abrir la profesión\").",
                    "To open the profession, click its card's icon (no more \"Open the profession\" button)." },
                { "A", "El título de la ventana, el botón del minimapa y los menús dicen Profession Plan en inglés.",
                    "The window title, the minimap button and the menus say Plan de Oficios in Spanish." },
            },
        },
        {
            v = "4.3.1", d = "2026-12-08",
            items = {
                { "M", "Objetivo y zonas se eligen con un punto, como en las opciones del juego: \"Objetivo: (o) Subir ( ) Oro\" y \"Zonas: (o) Seguras ( ) Máximo\". Se ve de un vistazo cuál está puesto.",
                    "Goal and zones are picked with a dot, like the game's own options: \"Goal: (o) Level up ( ) Gold\" and \"Zones: (o) Safe ( ) Max\". You can tell at a glance which one is on." },
                { "A", "Ya no sale \"acción bloqueada\" con la ventana: el botón de abrir la profesión ya no la protege (va por encima y se esconde en combate).",
                    "No more \"action blocked\" with the window: the open-profession button no longer makes it protected (it sits on top and hides in combat)." },
                { "A", "Cerrar la subasta a mitad de escaneo ya no se apunta como error, ni una ventana de profesión que aún no ha cargado su nombre.",
                    "Closing the auction house mid-scan is no longer logged as an error, nor a profession window that hasn't loaded its name yet." },
            },
        },
        {
            v = "4.3.0", d = "2026-12-08",
            items = {
                { "N", "Ventana nueva con dos pestañas. Plan: una tarjeta por profesión con su rango, una barra de progreso, qué hacer ahora en grande, el detalle debajo y sus botones (flecha, otra opción, abrir la profesión, buscar en el mapa). Si llegas al tope, la tarjeta se marca en naranja.",
                    "New window with two tabs. Plan: one card per profession with its rank, a progress bar, what to do now in big letters, the detail below and its buttons (arrow, another option, open the profession, search the map). If you hit the cap, the card turns orange." },
                { "N", "Opciones: todo lo que estaba en el menú del clic derecho, en un panel con casillas y secciones (objetivo, recuadro, mapa y minimapa, hermandad y layer, herramientas, comandos).",
                    "Options: everything from the right-click menu, in a panel with checkboxes and sections (goal, box, map and minimap, guild and layer, tools, commands)." },
                { "M", "El botón del minimapa, el engranaje del recuadro y el clic derecho en el recuadro abren la pestaña Opciones; /oficios abre la pestaña Plan. La lupa sigue siendo el filtro rápido.",
                    "The minimap button, the box's gear and right-clicking the box open the Options tab; /oficios opens the Plan tab. The magnifier is still the quick filter." },
            },
        },
        {
            v = "4.2.0", d = "2026-12-08",
            items = {
                { "N", "Lupa en el recuadro: eliges qué profesiones salen y qué nodos se ven en el mapa y el minimapa.",
                    "Magnifier on the box: choose which professions it lists and which nodes show on the map and minimap." },
                { "N", "Botón en el minimapa con el icono de profesiones: clic abre las opciones, clic derecho muestra u oculta el recuadro. Se quita desde las opciones.",
                    "Minimap button with the professions icon: click opens the options, right-click shows or hides the box. Turn it off in the options." },
                { "M", "Las opciones del recuadro van en un engranaje (antes un papel) y el botón de cambiar de layer lleva el logo de Layer-Swap si lo tienes.",
                    "The box options use a gear (it was a paper) and the change-layer button shows the Layer-Swap logo if you have it." },
            },
        },
        {
            v = "4.1.3", d = "2026-12-08",
            items = {
                { "N", "Eliges qué profesiones salen en el recuadro: clic derecho > Profesiones en el recuadro (también la línea de oro). Se guarda por personaje.",
                    "Choose which professions the box lists: right-click > Professions in the box (the gold line too). Saved per character." },
            },
        },
        {
            v = "4.1.2", d = "2026-12-07",
            items = {
                { "A", "«¿Vendo o espero?» y los consejos de oro ya no cuentan los objetos ligados (no se pueden vender en la subasta).",
                    "«Sell or wait?» and the gold advice no longer count soulbound items (they can't go to the auction house)." },
                { "A", "Aviso de tope de Pesca, Cocina y Primeros auxilios: «Marcar en el mapa» lleva al vendedor del libro de Experto o a quien da la misión de Artesano (antes salía desactivado).",
                    "Cap warning for Fishing, Cooking and First Aid: «Mark on the map» leads to the vendor of the Expert book or to the giver of the Artisan quest (it used to be disabled)." },
            },
        },
        {
            v = "4.1.1", d = "2026-12-06",
            items = {
                { "A", "Minimapa: la línea de la ruta ya no entra hasta el centro de cada nodo (parecía que en todos había el punto amarillo del juego). Ahora se para en el borde del aro y el centro queda vacío: si ves ahí el punto del rastreo, la planta o la veta está de verdad.",
                    "Minimap: the route line no longer reaches the centre of each node (it looked like the game's yellow dot was on every one). It now stops at the ring's edge and the centre stays empty: if you see the tracking dot there, the herb or vein is really there." },
                { "M", "Minimapa: los puntos posibles (que nadie ha recogido aún) son un aro discontinuo y tenue, sin icono, y los aros son más finos para dejar más sitio al punto del juego. Al pasar el ratón te lo recuerda.",
                    "Minimap: possible spots (nobody has gathered them yet) are a faint dashed ring with no icon, and rings are thinner to leave more room for the game's dot. The tooltip reminds you." },
                { "M", "Instructor más cercano: si está en el otro continente lo dice («en Kalimdor»), cuenta también los instructores que has visitado (y qué rango enseñan) y conoce a Edward Egan (Herboristería Artesano, Alterac), que la base clásica no trae. /oficios distancia enseña cómo se calcula.",
                    "Nearest trainer: if it's on the other continent it says so (\"in Kalimdor\"), it also counts trainers you've visited (and the rank they teach) and knows Edward Egan (Artisan Herbalism, Alterac), missing from the classic database. /oficios distancia shows how it's worked out." },
            },
        },
        {
            v = "4.1.0", d = "2026-12-06",
            items = {
                { "N", "Al llegar al tope de una profesión te avisa (en el centro de la pantalla y en una ventana) con el instructor más cercano de tu bando que enseña el siguiente rango, su zona, la distancia y lo que cuesta. Botón «Marcar en el mapa» y, en el recuadro, clic en la línea: flecha al instructor.",
                    "When a profession hits its cap you get a warning (mid-screen and in a window) with the nearest trainer of your faction for the next rank, the zone, the distance and the cost. \"Mark on the map\" button and, in the tracker, click the line: waypoint to the trainer." },
                { "N", "Ganar oro fabricando: te dice la mejor receta que tienes y la mejor que puedes tener entre todas las de la profesión para tu nivel, con dónde se aprende (instructor, vendedor, misión, subasta o botín). La línea marca «+ mejor por aprender»; con la rueda la eliges y el clic pone la flecha donde se aprende. Para subir la profesión también cuenta con las recetas que aún no sabes.",
                    "Making gold by crafting: it tells you the best recipe you have and the best one you can get among all of the profession's recipes for your level, with where to learn it (trainer, vendor, quest, auction house or drop). The line says \"+ better to learn\"; pick it with the mouse wheel and click for a waypoint to where it's learnt. Levelling up also considers recipes you don't know yet." },
                { "N", "Escaneo de la subasta: el botón y la ventana «¿Vendo o espero?» enseñan el % que lleva.",
                    "Auction scan: the button and the \"Sell or wait?\" window show the progress %." },
                { "N", "Botón de la caballa en el mapa grande y en el borde del minimapa: filtro de recolección. Para cada uno: ver todo, solo lo descubierto, solo lo que puedes recoger, solo lo que te interesa o nada. Además: tipos, ocultar lo recogido, tamaño de los iconos y ruta.",
                    "Mackerel button on the world map and on the minimap edge: gathering filter. For each: show everything, only discovered, only what you can gather, only what you're after, or nothing. Plus: types, hide gathered, icon size and route." },
                { "M", "Iconos de menas propios, con transparencia (sin el cuadro negro), y las hierbas recortadas en círculo.",
                    "Custom ore icons with transparency (no black square), and herbs cropped to a circle." },
                { "M", "En el minimapa los nodos salen como anillos con el centro vacío: se ve debajo el punto amarillo del juego y su cuadro, para saber si de verdad hay algo. Se puede volver a los iconos enteros en el filtro.",
                    "On the minimap nodes are drawn as hollow rings: you can see the game's yellow dot and its tooltip underneath, to know whether something is really there. You can switch back to full icons in the filter." },
                { "M", "Rutas más cortas: se quitan los cruces y los zigzags, y los nodos sueltos que obligaban a un desvío enorme quedan fuera (el detalle dice cuántos).",
                    "Shorter routes: crossings and zigzags are removed, and stray nodes that forced a huge detour are left out (the detail says how many)." },
            },
        },
        {
            v = "4.0.6", d = "2026-12-06",
            items = {
                { "M", "Plan de Encargos usa tus profesiones y recetas de Plan de Oficios: solo te salen los encargos que sabes hacer.",
                    "Request Plan uses your Profession Plan professions and recipes: you only get requests you know how to make." },
            },
        },
        {
            v = "4.0.5", d = "2026-12-05",
            items = {
                { "A", "Clic en la línea de una profesión que fabrica: abre la ventana con el nombre que tu juego da al hechizo, y si la ventana es de una profesión que no reconoce, lo dice (y sale en /oficios informe) en vez de no hacer nada.",
                    "Clicking a crafting profession line opens the window using your game's spell name, and if the window belongs to a profession it doesn't recognise, it says so (and shows it in /oficios informe) instead of doing nothing." },
            },
        },
        {
            v = "4.0.4", d = "2026-12-05",
            items = {
                { "A", "Sastrería ya funciona si tu juego la llama Costura (y Desuello si la llama Desollar). Ahora reconoce cada profesión aunque cambie el nombre, las tildes o las mayúsculas.",
                    "Tailoring now works if your game calls it Costura (and Skinning if it calls it Desollar). Each profession is now recognised whatever its name, accents or capitals." },
            },
        },
        {
            v = "4.0.3", d = "2026-12-05",
            items = {
                { "M", "Con precios de hace más de 3 días ya no sale \"Precio viejo\": sigue diciendo si vender o esperar, marcado con un asterisco, y al pasar el ratón te dice de cuándo es el precio y de quién (tuyo, de un compañero o de referencia).",
                    "Prices older than 3 days no longer just say \"Old price\": you still get sell or wait, marked with an asterisk, and the tooltip says how old the price is and whose it is (yours, a guildmate's or reference)." },
                { "M", "El último escaneo compartido dice quién lo hizo.",
                    "The last shared scan says who did it." },
            },
        },
        {
            v = "4.0.2", d = "2026-12-05",
            items = {
                { "N", "Página de Plan de Oficios en la ventana de Kaballaddon: diario completo, objetivo, zonas, objetivo de oro, recuadro, qué vender, tutorial e informe, a un clic.",
                    "Profession Plan page in the Kaballaddon window: full journal, goal, zones, gold target, tracker, what to sell, tutorial and report, one click away." },
                { "M", "El tutorial de Plan de Oficios se abre desde el de Kaballaddon (al cerrarlo vuelves) o desde su página. Al entrar solo sale, en un personaje nuevo, la página de elegir objetivo y zonas.",
                    "The Profession Plan tutorial opens from the Kaballaddon one (closing it takes you back) or from its page. On login, only new characters get the page to choose goal and zones." },
                { "M", "El diario, el tutorial y la ventana de qué vender no se abren encima de otras ventanas de Kaballaddon: al abrir una se cierra la otra.",
                    "The journal, the tutorial and the what-to-sell window no longer open on top of other Kaballaddon windows: opening one closes the other." },
                { "M", "El diario, el tutorial y la ventana de qué vender tienen el fondo opaco: ya no se transparenta el juego por detrás del texto.",
                    "The journal, the tutorial and the what-to-sell window have a solid background: the game no longer shows through behind the text." },
            },
        },
        {
            v = "4.0.1", d = "2026-12-05",
            items = {
                { "M", "El tutorial de Plan de Oficios sale en su turno, después del de Kaballaddon y de las novedades, y no todos a la vez.",
                    "The Profession Plan tutorial shows up in turn, after the Kaballaddon one and the release notes, not all at once." },
            },
        },
        {
            v = "4.0.0", d = "2026-12-05",
            items = {
                { "N", "Plan de Oficios pasa a ser un módulo de Kaballaddon, el addon de la hermandad. Hace lo mismo que la 3.9.1 y sigue entendiéndose con quien tenga Plan de Oficios 3.x.",
                    "Profession Plan becomes a module of Kaballaddon, the guild addon. It does the same as 3.9.1 and still talks to anyone on Profession Plan 3.x." },
                { "N", "Tus datos (nodos, precios, recetas, objetivo y ventanas) pasan solos al módulo nuevo la primera vez que entras.",
                    "Your data (nodes, prices, recipes, goal and windows) moves to the new module by itself the first time you log in." },
                { "N", "Si el Plan de Oficios antiguo sigue activo, se desactiva solo y te pide recargar.",
                    "If the old Profession Plan is still enabled, it gets disabled and you're asked to reload." },
                { "N", "Desde el botón de Kaballaddon en el minimapa (clic derecho) se abre el diario, el recuadro o el tutorial. /oficios y /kb oficios siguen funcionando.",
                    "Right-click the Kaballaddon minimap button to open the journal, the tracker or the tutorial. /oficios and /kb oficios still work." },
            },
        },
        {
            v = "3.9.1", d = "2026-12-05",
            items = {
                { "A", "Sastrería, Alquimia y las demás profesiones que fabrican ya leen tus recetas con la ventana de profesiones de Forever. Antes \"abre su ventana una vez\" no cambiaba nunca.",
                    "Tailoring, Alchemy and the other crafting professions now read your recipes with Forever's profession window. Before, \"open its window once\" never went away." },
                { "N", "La primera vez, clic en la línea de la profesión para leer las recetas: sale \"leídas N recetas\" en el chat. Después, el clic abre la profesión con la receta recomendada ya elegida.",
                    "The first time, click the profession's line to read its recipes: \"read N recipes\" shows in chat. After that, the click opens the profession with the recommended recipe selected." },
                { "N", "Página nueva en el tutorial sobre las profesiones que fabrican, y /oficios informe dice cuántas recetas se han leído.",
                    "New tutorial page about crafting professions, and /oficios report shows how many recipes have been read." },
            },
        },
        {
            v = "3.9", d = "2026-12-03",
            items = {
                { "N", "De dónde sale lo que te falta: barras (de qué mena), hierbas, menas, telas (qué bichos las sueltan), cueros y materiales de encantamiento (qué desencantar), con la mejor zona.",
                    "Where your missing materials come from: bars (which ore), herbs, ores, cloth (which mobs drop it), leather and enchanting materials (what to disenchant), with the best zone." },
                { "N", "Encantamiento: qué nivel de verdes desencantar, las 3 zonas donde más caen y su precio en la subasta.",
                    "Enchanting: which level of greens to disenchant, the 3 zones where they drop most and their auction price." },
                { "N", "Mayús+clic en una profesión que fabrica: busca en el mapa lo que falta y pone la flecha al sitio más cercano.",
                    "Shift+click a crafting profession: searches the map for what's missing and points the arrow to the nearest spot." },
                { "N", "El buscador del mapa encuentra telas, materiales de encantamiento y \"verdes 25\".",
                    "The map search finds cloth, enchanting materials and \"greens 25\"." },
            },
        },
        {
            v = "3.8", d = "2026-12-03",
            items = {
                { "M", "El tutorial lleva ilustraciones en español y en inglés.", "The tutorial has illustrations in Spanish and English." },
            },
        },
        {
            v = "3.7", d = "2026-12-03",
            items = {
                { "N", "Buscador en el mapa: escribe una hierba, una mena, un cuero o un bicho y te dice las mejores zonas, lo resalta en el mapa y pone la flecha.",
                    "Map search: type a herb, ore, leather or mob and it shows the best zones, highlights it on the map and sets the arrow." },
            },
        },
        {
            v = "3.6", d = "2026-12-03",
            items = {
                { "N", "Objetivo (subir la profesión u oro) y zonas (seguro o maximizado), por personaje.",
                    "Goal (level up or gold) and zones (safe or maximized), per character." },
                { "N", "Desuello en el mapa: qué bichos despellejar, dónde y cuántos hay.", "Skinning on the map: which mobs to skin, where and how many." },
                { "N", "Tutorial al entrar, hasta que marques \"No volver a mostrar\".", "Tutorial on login, until you tick \"Don't show again\"." },
            },
        },
        {
            v = "3.5", d = "2026-12-03",
            items = {
                { "A", "Los puntos posibles ya se ven en las zonas exploradas del todo (Elwynn, Páramos de Poniente...).",
                    "Possible spots now show in fully explored zones (Elwynn, Westfall...)." },
                { "N", "Cuadro al pasar el ratón por un nodo: qué es, qué nivel pide, quién lo descubrió y cuándo.",
                    "Tooltip on node hover: what it is, the skill it needs, who found it and when." },
            },
        },
        {
            v = "3.4", d = "2026-12-03",
            items = {
                { "N", "Miles de puntos posibles de hierbas y menas desde el primer día, de la base libre de CMaNGOS.",
                    "Thousands of possible herb and ore spots from day one, from the free CMaNGOS database." },
            },
        },
        {
            v = "3.3",
            items = {
                { "N", "Base de nodos común: los nodos que recoge cualquiera se pasan a todos, también los de gente que no está conectada.",
                    "Shared node database: nodes anyone gathers are passed on to everyone, even from people who are offline." },
            },
        },
        {
            v = "3.2.1",
            items = {
                { "A", "Ya no sale el aviso de \"acción bloqueada\" al salir del juego.", "No more \"action blocked\" warning when logging out." },
            },
        },
        {
            v = "3.2",
            items = {
                { "N", "Cambio de layer con un clic: avisa a los compañeros de tu zona y te invitan con un botón.",
                    "One-click layer change: it tells guildmates in your zone and they invite you with one button." },
            },
        },
        {
            v = "3.1",
            items = {
                { "N", "En español o en inglés, según el idioma del juego.", "In Spanish or English, following the game language." },
            },
        },
        {
            v = "3.0",
            items = {
                { "N", "Un solo addon para cualquier profesión, que sustituye a Plan de Oro y Plan de Forja.",
                    "One addon for any profession, replacing Plan de Oro and Plan de Forja." },
            },
        },
    },
})

-- Ventanas grandes del módulo: nunca encima de otras de Kaballaddon
if K.RegisterWindowName then
    for _, name in ipairs({ "KbOficiosJournal", "KbOficiosTutorial", "KbOficiosVentas" }) do K.RegisterWindowName(name) end
end
