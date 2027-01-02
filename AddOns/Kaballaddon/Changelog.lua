-- Kaballaddon: novedades del núcleo (la más nueva primero).
-- Cada línea: { "N" (nuevo) | "M" (mejora) | "A" (arreglo), "texto en español", "text in English" }
local ADDON, K = ...

K.modules.kaballaddon.changelog = {
    {
        v = "1.19.1", d = "2027-01-02",
        items = {
            { "A", "Viene con Plan de Oficios 4.15.1: al escanear la subasta en «¿Vendo o espero?», el porcentaje ya no se queda clavado en el 99% cuando aún falta media subasta. Si hay más objetos de los esperados, dice cuántos lleva leídos.",
                "Comes with Profession Plan 4.15.1: when scanning the auction house in «Sell or wait?», the percentage no longer sits at 99% with half the auction house still to go. If there is more than expected, it says how many it has read." },
        },
    },
    {
        v = "1.19.0", d = "2027-01-02",
        items = {
            { "N", "Viene con Plan de Oficios 4.15.0: en la ventana de profesiones, debajo de cada receta, ves lo que cuestan los materiales y lo que ganas vendiéndola, con los precios de «¿Vendo o espero?» y de cuándo son. Las casillas de sus Opciones (tu bando, neutral y Auctionator) valen también para las recetas; el coste y beneficio de Auctionator se apaga para no salir repetido.",
                "Comes with Profession Plan 4.15.0: in the profession window, under each recipe, you see what the materials cost and what you make selling it, with the prices from «Sell or wait?» and how old they are. The checkboxes in its Options (your faction, neutral and Auctionator) apply to recipes too; Auctionator's cost and profit is turned off so it doesn't show twice." },
        },
    },
    {
        v = "1.18.1", d = "2027-01-02",
        items = {
            { "A", "Viene con Plan de Oficios 4.14.1: vuelve a verse en Plan de Equipo quién de la hermandad te puede fabricar una pieza. Actualiza para volver a verlo; los nombres irán saliendo según se conecten los compañeros.",
                "Comes with Profession Plan 4.14.1: Gear Plan shows again who in the guild can craft a piece for you. Update to see it again; names will appear as guildmates come online." },
        },
    },
    {
        v = "1.18.0", d = "2027-01-02",
        items = {
            { "N", "Viene con Plan de Oficios 4.14.0: las subastas neutrales (Gadgetzan, Bahía del Botín y Vista Eterna) van aparte de la de tu bando, y «¿Vendo o espero?» es nueva, con una pestaña por subasta, sus opciones y, si quieres, un botón en el minimapa. Al pasar el ratón por un objeto ves su precio de subasta, de cuál es y de cuándo. Si tienes Auctionator, su línea de precio se apaga una vez; se enciende en las Opciones de la ventana.",
                "Comes with Profession Plan 4.14.0: neutral auction houses (Gadgetzan, Booty Bay and Everlook) are kept apart from your faction's, and «Sell or wait?» is new, with one tab per auction house, its own options and, if you like, a minimap button. Hovering an item shows its auction price, which auction house it is from and how old it is. If you have Auctionator, its price line is turned off once; turn it on in the window's Options." },
            { "N", "Viene con Plan de Equipo 1.9.0: ya puedes mirar qué abalorios puedes conseguir a tu nivel, y una campana te avisa cuando un élite o raro que buscas está cerca.",
                "Comes with Gear Plan 1.9.0: you can now look up the trinkets you can get at your level, and a bell warns you when an elite or rare you are after is nearby." },
            { "N", "Viene con Plan de Misiones 1.15.0 y Plan de Mazmorra 1.10.2: las misiones que empiezan con un objeto te dicen de dónde sale y la flecha te lleva, y las misiones opcionales que llevan a otra ya salen en su cadena.",
                "Comes with Quest Plan 1.15.0 and Dungeon Plan 1.10.2: quests that start with an item tell you where it comes from and the arrow leads you there, and optional quests that lead to another one now show in its chain." },
        },
    },
    {
        v = "1.17.0", d = "2026-12-26",
        items = {
            { "N", "Viene con Plan de Misiones 1.14.0: pestaña «Libranzas» con las 150 libranzas del artesano. Cada una se hace una sola vez, así que ves cuáles te quedan, qué piden, cuánta reputación y dinero dan y a quién se entregan. Y al pasar el ratón por una en las bolsas o en la subasta, te dice si aún te sirve o ya la hiciste.",
                "Comes with Quest Plan 1.14.0: a «Writs» tab with the 150 Craftsman's Writs. Each can be done only once, so you see which are left, what they ask for, how much reputation and money they give and who takes them. And hovering one in your bags or at the Auction House tells you whether it is still of use to you or already done." },
        },
    },
    {
        v = "1.16.0", d = "2026-12-26",
        items = {
            { "N", "Viene con Plan de Oficios 4.13.0: dibuja tus propias rutas en el mapa y compártelas con la hermandad. Con el botón nuevo a la izquierda del mapa eliges la ruta automática, una tuya o una de la hermandad (y ves de quién es). Se guardan por zona, con su nombre, su color, su profesión y lo que se encuentra en ellas.",
                "Comes with Profession Plan 4.13.0: draw your own routes on the map and share them with the guild. With the new button on the left of the map you choose the automatic route, one of yours or one from the guild (and see whose it is). They are saved per zone, with their name, colour, profession and what you find on them." },
        },
    },
    {
        v = "1.15.1", d = "2026-12-26",
        items = {
            { "A", "Viene con Plan de Oficios 4.12.1: usar objetos de las bolsas (por ejemplo, aprender una receta) ya no debería dar el aviso «Kaballaddon_Oficios has been blocked»; Tanaris y otras zonas en parte de más nivel vuelven a salir en «Oficio en Zona», y el libro de Artesano de Pesca, Cocina y Primeros auxilios no se pone verde hasta que tienes 225.",
                "Comes with Profession Plan 4.12.1: using items from your bags (for example, learning a recipe) should no longer show «Kaballaddon_Oficios has been blocked»; Tanaris and other partly higher-level zones are back in «Profession in Zone», and the book for Artisan Fishing, Cooking and First Aid doesn't turn green until you have 225." },
            { "A", "Viene con Plan de Misiones 1.13.3: el mismo arreglo al abrir el mapa desde Plan de Misiones o Plan de Mazmorra.",
                "Comes with Quest Plan 1.13.3: the same fix when opening the map from Quest Plan or Dungeon Plan." },
        },
    },
    {
        v = "1.15.0", d = "2026-12-16",
        items = {
            { "N", "Viene con Plan de Oficios 4.12.0: varias zonas para recoger, despellejar y pescar, por si en la mejor hay mucha gente. Pasa el ratón por la línea de la profesión para ver «Otras zonas» (con su nivel y lo que dan por hora) y gira la rueda encima (o Ctrl+clic) para ir a otra; la flecha y el plan la siguen. En el diario, botón «Otra zona». Tu elección dura 3 horas.",
                "Comes with Profession Plan 4.12.0: several zones to gather, skin and fish in, in case the best one is crowded. Hover the profession line to see «Other zones» (with their level and what they give per hour) and scroll the wheel over it (or Ctrl+click) to switch; the arrow and the plan follow. In the journal, «Other zone» button. Your choice lasts 3 hours." },
        },
    },
    {
        v = "1.14.0", d = "2026-12-15",
        items = {
            { "N", "Viene con Plan de Oficios 4.11.0: en la ventana de profesiones, el % de subir un punto al lado de cada receta que da puntos y, con el ratón encima de «Crear» o «Crear todo», cuánto vas a tardar (con cuenta atrás mientras fabricas). «¿Vendo o espero?» vuelve a mostrar los cobres, lo de la bolsa de componentes ya cuenta, el precio de AHORA es el de la subasta que tienes delante y sale cuándo fue el último escaneo completo.",
                "Comes with Profession Plan 4.11.0: in the profession window, the chance of a skill point next to each recipe that gives points and, hovering «Create» or «Create All», how long it will take (with a countdown while crafting). «Sell or wait?» shows copper again, your reagent bag now counts, NOW is the price of the auction you're looking at, and it shows when the last complete scan was." },
            { "N", "Viene con Plan de Misiones 1.13.2 y Plan de Equipo 1.8.1: nuevo rol «General» (la media de los roles de tu clase), las stats de cada pieza en su unidad (el crítico ya no cuenta de más), el % de cada pieza igual en la ficha y al pasar el ratón, y los puntos de objetos de misión también en el banco.",
                "Comes with Quest Plan 1.13.2 and Gear Plan 1.8.1: new «General» role (the average of your class's roles), each piece's stats in their own unit (crit no longer overcounts), the same % per piece on the sheet and on hover, and quest item dots in the bank too." },
            { "M", "En la lista de AddOns del juego todos los módulos salen dentro de Kaballaddon y con su nombre a secas (Plan de Mazmorra 1.10.1, Plan de Encargos 1.1.1, Plan de Vuelo 1.1.1). La migración antigua se llama ahora «Datos antiguos de Plan de Oficios 3.x».",
                "In the game's AddOns list every module shows under Kaballaddon with just its name (Dungeon Plan 1.10.1, Request Plan 1.1.1, Flight Plan 1.1.1). The old migration is now called «Datos antiguos de Plan de Oficios 3.x»." },
        },
    },
    {
        v = "1.13.0", d = "2026-12-13",
        items = {
            { "M", "Viene con Plan de Equipo 1.7.0, Plan de Misiones 1.12.0 y Plan de Mazmorra 1.10.0: Plan de Equipo decide si una pieza te mejora y lo dice en % (el mismo en su ventana y al pasar el ratón); sin él no sale «MEJORA». Ya no ofrece orbes a paladines y chamanes que no curan. Al pasar el ratón por una misión salen el dinero y los objetos de recompensa, no la reputación.",
                "Comes with Gear Plan 1.7.0, Quest Plan 1.12.0 and Dungeon Plan 1.10.0: Gear Plan decides whether a piece is an upgrade and says it in % (the same in its window and on hover); without it there is no «UPGRADE». No more orbs for paladins and shamans who don't heal. Hovering a quest shows its money and item rewards, not reputation." },
            { "N", "Viene con Plan de Vuelo 1.1.0: tiene en cuenta el talento de Legado «Frequent Flier» (20% más rápido) y la cuenta atrás ya no se queda parada en las curvas.",
                "Comes with Flight Plan 1.1.0: takes the Legacy talent «Frequent Flier» into account (20% faster) and the countdown no longer stalls on bends." },
            { "A", "Viene con Plan de Oficios 4.9.1: ya no sale «aún no veo tus profesiones» al abrir la ventana justo después de entrar.",
                "Comes with Profession Plan 4.9.1: no more «I can't see your professions yet» when opening the window right after logging in." },
        },
    },
    {
        v = "1.12.0", d = "2026-12-13",
        items = {
            { "N", "Viene con Plan de Vuelo 1.0.0 (nuevo): los puntos de vuelo que te faltan en el mapa, el tiempo de vuelo encima de cada destino al hablar con el maestro de vuelo (medido y compartido con la hermandad) y una cuenta atrás al volar: hasta el destino en grande y hasta la siguiente parada en pequeño. Su página en /kb y /vuelo.",
                "Comes with Flight Plan 1.0.0 (new): the flight points you're missing on the map, the flight time above each destination at the flight master (measured and shared with the guild) and a countdown while flying: to the destination in big, to the next stop in small. Its page in /kb and /vuelo." },
            { "M", "Viene con Plan de Oficios 4.9.0: fichas del recuadro cortas y claras; «¿Vendo o espero?» nueva con gráfica de 2 semanas, el día de la semana y el mejor día para vender; al pulsar un botón del plan se elige la receta; el rango Experto de Primeros auxilios, Cocina y Pesca te lleva a quien vende el libro.",
                "Comes with Profession Plan 4.9.0: short, clear tracker tooltips; new «Sell or wait?» with a 2-week chart, the day of the week and the best day to sell; clicking a plan button selects the recipe; Expert First Aid, Cooking and Fishing take you to whoever sells the book." },
            { "M", "Viene con Plan de Misiones 1.11.1 y Plan de Mazmorra 1.9.1: su página en /kb, más limpia (Rol y Lore Accurate se cambian dentro de cada plan).",
                "Comes with Quest Plan 1.11.1 and Dungeon Plan 1.9.1: a cleaner page in /kb (Role and Lore Accurate are changed inside each plan)." },
            { "N", "Sitio para Plan de Vuelo (carpeta Kaballaddon_Vuelo): su página en /kb vuelo, con su nombre en los dos idiomas.",
                "Room for Flight Plan (Kaballaddon_Vuelo folder): its page in /kb vuelo, with its name in both languages." },
        },
    },
    {
        v = "1.11.0", d = "2026-12-12",
        items = {
            { "N", "Viene con Plan de Oficios 4.8.0: la recolección se elige por HORA. Mide cuántos nodos se recogen de verdad en cada zona (tú y la hermandad) y elige por oro por hora o puntos por hora, en vez de suponer que todos los nodos están siempre ahí.",
                "Comes with Profession Plan 4.8.0: gathering is chosen per HOUR. It measures how many nodes are really gathered in each zone (you and the guild) and picks by gold or points per hour, instead of assuming every node is always up." },
        },
    },
    {
        v = "1.10.1", d = "2026-12-12",
        items = {
            { "A", "Viene con Plan de Oficios 4.7.1: las zonas «seguras» ya lo son de verdad. Antes solo se miraba que la zona empezara cerca de tu nivel y con nivel 39 te mandaba a Tierras del Interior (40-50); ahora ni su parte más alta puede pasar de 4 niveles por encima de ti.",
                "Comes with Profession Plan 4.7.1: «safe» zones are really safe now. Before, only the zone's lowest level was checked and at level 39 it sent you to the Hinterlands (40-50); now not even its highest part can be more than 4 levels above you." },
        },
    },
    {
        v = "1.10.0", d = "2026-12-12",
        items = {
            { "N", "Viene con Plan de Oficios 4.7.0: libro de entrenador junto a cada profesión (a quién ir, cuánto cuesta y qué te falta; flecha verde cuando toca). «Oficio en Zona» con todas las misiones de la zona, sus recompensas, mazmorra y cadenas, «Ocultar grises», rangos de habilidad y filtro del mapa por secciones. Arreglado el escaneo que bloqueaba «Crear subasta».",
                "Comes with Profession Plan 4.7.0: trainer book by each profession (who to visit, how much it costs and what you're missing; green arrow when it's time). «Profession in Zone» with every quest of the zone, its rewards, dungeon and chains, «Hide grey», skill ranges and a map filter by sections. Fixed the scan that blocked «Create auction»." },
            { "M", "Viene con Plan de Misiones 1.11.0: «Buscar misiones · Mis misiones», con Equipo, Reputación y Raras como botones del menú; sin TomTom pone un punto en el mapa del juego. Arreglada la búsqueda que no paraba («cargando 1 objetos del servidor») y la X de «Mis misiones» (1.10.1).",
                "Comes with Quest Plan 1.11.0: «Find quests · My quests», with Gear, Reputation and Rare as menu buttons; without TomTom it puts a pin on the game map. Fixed the search that never stopped («loading 1 items from server») and the X in «My quests» (1.10.1)." },
            { "M", "Viene con Plan de Mazmorra 1.9.0: punto de mapa en el nombre de la mazmorra (abre el mapa en la entrada), su nivel [X-Y] en color según el tuyo y el Consejero de botín como botón arriba. Más sencillo: sin «Ocultar gráfica» ni botón «Entrada».",
                "Comes with Dungeon Plan 1.9.0: map pin on the dungeon's name (opens the map on the entrance), its level [X-Y] coloured for yours and the Loot Helper as a button at the top. Simpler: no «Hide chart» nor «Entrance» button." },
            { "N", "Viene con Plan de Equipo 1.6.0: al pasar el ratón por cualquier pieza que te puedes poner sale «Plan de Equipo: +X%» (verde si mejora, rojo si empeora). Ventana con el mismo aspecto que los demás planes.",
                "Comes with Gear Plan 1.6.0: hovering any piece you can wear shows «Gear Plan: +X%» (green if better, red if worse). The window looks like the other plans." },
            { "M", "Todos los planes se ven igual que Plan de Oficios: título con su icono y línea dorada, pestañas doradas y recuadros con borde dorado. Plan de Misiones, Plan de Mazmorra y Plan de Equipo ya parecen parte del mismo addon.",
                "Every plan now looks like Profession Plan: title with its icon and a gold line, gold tabs and boxes with a gold edge. Quest Plan, Dungeon Plan and Gear Plan now look like part of the same addon." },
            { "M", "Todos los botones del minimapa explican lo mismo y sin «Arrastrar»: clic abre el plan y clic derecho, su página en Kaballaddon.",
                "All minimap buttons explain the same thing, without «Drag»: click opens the plan and right-click, its Kaballaddon page." },
            { "M", "En /kb, la página de cada plan ya no repite su resumen (objetivo, profesiones, oro...): eso ya se ve dentro del plan. Quedan la descripción, los botones y las novedades.",
                "In /kb, each plan's page no longer repeats its summary (goal, professions, gold...): that's already inside the plan. The description, buttons and what's new stay." },
            { "M", "El botón de Kaballaddon en el minimapa lleva un fondo oscuro detrás del logo para que se distinga bien sobre el mapa.",
                "Kaballaddon's minimap button has a dark background behind the logo so it stands out on the map." },
            { "N", "Opción nueva en /kb > Opciones: «Permitir varias ventanas abiertas a la vez». Si la marcas, abrir Plan de Oficios ya no cierra Plan de Misiones (ni al revés, ni las demás ventanas). Viene desmarcada: si no la tocas, todo sigue como antes.",
                "New option in /kb > Options: «Allow several windows open at once». If you tick it, opening Profession Plan no longer closes Quest Plan (nor the other way round, nor the other windows). It comes unticked: if you don't touch it, everything stays as before." },
        },
    },
    {
        v = "1.9.0", d = "2026-12-10",
        items = {
            { "N", "Viene con Plan de Misiones 1.10.0: pestaña «Mis misiones» con las misiones de tu registro ordenadas por lo que conviene hacer con cada una (entregar, hacer, de paso, más tarde o abandonar). Clic: flecha al siguiente paso; la X la abandona (pregunta antes).",
                "Comes with Quest Plan 1.10.0: «My quests» tab with the quests in your log sorted by what to do with each one (turn in, do, on the way, later or abandon). Click: arrow to the next step; the X abandons it (it asks first)." },
            { "N", "Viene con Plan de Oficios 4.6.0: pestaña «Oficio en Zona» con las zonas donde subir Minería, Herboristería, Desuello y Pesca, su mapa y las misiones que puedes hacer allí a la vez. La ventana se estira por la esquina.",
                "Comes with Profession Plan 4.6.0: «Profession in Zone» tab with the zones to level Mining, Herbalism, Skinning and Fishing, their map and the quests you can do there at the same time. The window stretches from the corner." },
            { "N", "Viene con Plan de Equipo 1.4.0: ventana nueva con tu personaje y el % de cada pieza, barra «Tu equipo», drops de bichos y estrella para seguir mejoras. En «Fabricado», las piezas que te hace alguien de la hermandad llevan su icono y su nombre, y con un clic se las pides (encargo o susurro).",
                "Comes with Gear Plan 1.4.0: new window with your character and each piece's %, «Your gear» bar, mob drops and a star to follow upgrades. In «Crafted», pieces a guildmate can make carry the guild icon and their name, and one click asks them (request or whisper)." },
            { "A", "Viene con Plan de Mazmorra 1.8.1: en el Monasterio Escarlata cada jefe sale solo en su ala; «Pedir grupo» pasa a la barra de arriba.",
                "Comes with Dungeon Plan 1.8.1: in Scarlet Monastery each boss shows only in its wing; «Ask for group» moves to the top bar." },
        },
    },
    {
        v = "1.8.0", d = "2026-12-08",
        items = {
            { "N", "Viene con Plan de Misiones 1.9.0: elige el rol de tu build (Tanque, Sanador o DPS) y el mejor equipo se busca para ese rol; casilla «Lore Accurate» con las misiones que encajan con tu raza, facción y clase.",
                "Comes with Quest Plan 1.9.0: pick your build's role (Tank, Healer or DPS) and the best gear is chosen for it; «Lore Accurate» box with the quests that fit your race, faction and class." },
            { "N", "Viene con Plan de Mazmorra 1.8.0: «Lore Accurate» (sin las mazmorras de la otra facción, estrella en las de tu historia), botín para tu rol y «Pedir grupo a la hermandad».",
                "Comes with Dungeon Plan 1.8.0: «Lore Accurate» (no dungeons of the other faction, a star on your story's), loot for your role and «Ask the guild for a group»." },
            { "N", "Viene con Plan de Oficios 4.5.0: la Pesca sale en el plan (dónde subirla y qué pescado vale más) y el idioma sigue al de Kaballaddon.",
                "Comes with Profession Plan 4.5.0: Fishing shows in the plan (where to level it and which fish is worth most) and the language follows Kaballaddon's." },
            { "M", "Viene con Plan de Equipo 1.2.0: botón «Rol»; las mejoras se miran para tu rol.",
                "Comes with Gear Plan 1.2.0: «Role» button; upgrades follow your role." },
            { "M", "Viene con Plan de Encargos 1.1.0: los grupos solo te avisan si queda plaza para tu rol.",
                "Comes with Request Plan 1.1.0: groups only notify you if there's a slot for your role." },
            { "N", "Enlace de descarga en la pestaña Versiones: te dice si estás al día y, con «Copiar enlace», lo dejas seleccionado para copiarlo con Ctrl+C y pegarlo en el navegador. Siempre lleva a la última versión publicada.",
                "Download link on the Versions tab: it tells you whether you're up to date and «Copy link» selects it so you can copy it with Ctrl+C and paste it in your browser. It always points to the latest published version." },
            { "M", "Cuando alguien de la hermandad tiene una versión más nueva, el aviso del chat te manda a /kb versiones para descargarla.",
                "When a guildmate has a newer version, the chat notice sends you to /kb versiones to download it." },
            { "M", "Todas las ventanas de los módulos (Misiones, Mazmorra, Equipo, Oficios, Encargos) llevan el mismo fondo de piedra oscura y el mismo borde dorado.",
                "Every module window (Quests, Dungeon, Gear, Professions, Requests) has the same dark stone background and gold border." },
            { "A", "Cambiar el idioma en Kaballaddon ya cambia también Plan de Oficios (su botón del minimapa, el recuadro y el diario se quedaban en el idioma anterior).",
                "Changing the language in Kaballaddon now changes Profession Plan too (its minimap button, tracker and journal stayed in the old language)." },
            { "M", "Menos trabajo en segundo plano: las ventanas ya registradas no se vuelven a buscar cada medio segundo.",
                "Less background work: windows already registered are no longer looked up every half second." },
        },
    },
    {
        v = "1.7.1", d = "2026-12-08",
        items = {
            { "M", "Viene con Plan de Mazmorra 1.7.5: las cadenas de misiones ya no llevan línea de título; se ven por la sangría.",
                "Comes with Dungeon Plan 1.7.5: quest chains no longer have a title line; the indent shows them." },
        },
    },
    {
        v = "1.7.0", d = "2026-12-08",
        items = {
            { "N", "Viene con Plan de Oficios 4.4.0: si eres encantador, te dice qué piezas de tus bolsas vale más desencantar que vender.",
                "Comes with Profession Plan 4.4.0: if you're an enchanter, it tells you which pieces in your bags are worth more disenchanted than sold." },
            { "N", "Viene con Plan de Equipo 1.1.0: además de misiones y mazmorras, las mejoras que puedes fabricar tú (las recetas que sabes y las que puedes aprender) y las que te puede hacer alguien de la hermandad, con un clic para pedírselo en Plan de Encargos.",
                "Comes with Gear Plan 1.1.0: besides quests and dungeons, the upgrades you can craft yourself (recipes you know and ones you can learn) and the ones a guildmate can make for you, with one click to request it in Request Plan." },
            { "N", "Plan de Equipo 1.1.0 también: lo que nadie sabe fabricar aún (precio en la subasta y pedirlo en el Tablón), flechas ^ - v que dicen si cada mejora sube o baja el % del hueco, y su propio botón en el minimapa.",
                "Gear Plan 1.1.0 also: what nobody can craft yet (auction price and asking on the board), ^ - v arrows telling whether each upgrade raises or lowers the slot's %, and its own minimap button." },
            { "M", "Viene con Plan de Mazmorra 1.7.4: las misiones de una cadena salen juntas y en orden.",
                "Comes with Dungeon Plan 1.7.4: a chain's quests show together and in order." },
        },
    },
    {
        v = "1.6.9", d = "2026-12-08",
        items = {
            { "M", "Los nombres de los planes van en el idioma de Kaballaddon: en inglés salen Profession Plan, Request Plan, Quest Plan, Dungeon Plan y Gear Plan (páginas, tutoriales, novedades y mensajes del chat).",
                "Plan names follow Kaballaddon's language: in Spanish they show as Plan de Oficios, Plan de Encargos, Plan de Misiones, Plan de Mazmorra and Plan de Equipo (pages, tutorials, release notes and chat messages)." },
            { "M", "En las páginas de los planes, el ajuste del minimapa se llama siempre \"Botón en el minimapa\".",
                "On the plan pages, the minimap setting is always called \"Minimap button\"." },
            { "A", "Viene con Plan de Oficios 4.3.2 (sin \"Otra opción\" ni rueda; el icono de la tarjeta abre la profesión), Plan de Misiones 1.8.3, Plan de Mazmorra 1.7.3 y Plan de Encargos 1.0.1.",
                "Comes with Profession Plan 4.3.2 (no \"Another option\" or wheel; the card icon opens the profession), Quest Plan 1.8.3, Dungeon Plan 1.7.3 and Request Plan 1.0.1." },
        },
    },
    {
        v = "1.6.8", d = "2026-12-08",
        items = {
            { "M", "La página de cada plan solo tiene lo general: abrirlo, su tutorial, si sale en el minimapa y sus ajustes de sí/no. Lo demás (mejoras de una pieza, pestañas de misiones, objetivo, zonas, informe...) está dentro de cada plan.",
                "Each plan's page only has the general bits: open it, its tutorial, whether it shows on the minimap and its yes/no settings. The rest (upgrades for a piece, quest tabs, goal, zones, report...) lives inside each plan." },
            { "N", "Plan de Misiones tiene botón para abrirlo y Plan de Oficios, el de su botón del minimapa.",
                "Quest Plan gets an open button and Profession Plan its minimap button toggle." },
        },
    },
    {
        v = "1.6.7", d = "2026-12-08",
        items = {
            { "M", "El puntito verde de un botón se quita en cuanto lo pulsas (antes, al salir de la página). Lo nuevo sigue resaltado mientras estás en ella.",
                "A button's green dot goes away as soon as you click it (it used to be when you left the page). What's new stays highlighted while you're there." },
            { "A", "Viene con Plan de Oficios 4.3.1 (objetivo y zonas con un punto, sin \"acción bloqueada\") y Plan de Misiones 1.8.2 (sin \"Siguiente:\" repetido en las cadenas).",
                "Comes with Profession Plan 4.3.1 (goal and zones with a dot, no \"action blocked\") and Quest Plan 1.8.2 (no repeated \"Next:\" in chains)." },
        },
    },
    {
        v = "1.6.6", d = "2026-12-08",
        items = {
            { "A", "Viene con Plan de Oficios 4.3.0: ventana nueva con pestañas Plan (una tarjeta por profesión) y Opciones (un panel en vez del menú del clic derecho).",
                "Comes with Profession Plan 4.3.0: new window with a Plan tab (one card per profession) and an Options tab (a panel instead of the right-click menu)." },
        },
    },
    {
        v = "1.6.5", d = "2026-12-08",
        items = {
            { "M", "Lo nuevo se marca con un puntito verde delante del nombre en los botones de la izquierda; fuera las etiquetas [Nuevo].",
                "What's new is marked with a small green dot before the name on the buttons on the left; no more [New] tags." },
            { "A", "Viene con Plan de Misiones 1.8.1: el icono de mazmorra del minimapa ocupa todo el botón.",
                "Comes with Quest Plan 1.8.1: the dungeon icon on the minimap fills the whole button." },
        },
    },
    {
        v = "1.6.4", d = "2026-12-08",
        items = {
            { "M", "Las descripciones de los módulos caben en dos líneas: hay más sitio para sus novedades.",
                "Module descriptions fit in two lines: more room for their release notes." },
            { "M", "Viene con Plan de Oficios 4.2.0 (lupa, engranaje, botón en el minimapa, logo de Layer-Swap), Plan de Misiones 1.8.0 (eliges el nivel) y Plan de Mazmorra 1.7.2 (icono de mazmorra del juego).",
                "Comes with Profession Plan 4.2.0 (magnifier, gear, minimap button, Layer-Swap logo), Quest Plan 1.8.0 (pick the level) and Dungeon Plan 1.7.2 (the game's dungeon icon)." },
        },
    },
    {
        v = "1.6.3", d = "2026-12-08",
        items = {
            { "N", "Opciones > Módulos: botón Quitar en cada módulo (lo desactiva y recarga; tus ajustes se guardan) y Volver a poner para los quitados. Sustituye al Desinstalar de Plan de Misiones.",
                "Options > Modules: a Remove button on each module (disables it and reloads; your settings are kept) and Bring back for removed ones. Replaces Quest Plan's Uninstall." },
            { "M", "El idioma de todos los módulos se elige aquí (Opciones o /kb idioma).",
                "The language of every module is chosen here (Options or /kb idioma)." },
            { "M", "Viene con Plan de Oficios 4.1.3 (eliges qué profesiones salen en el recuadro), Plan de Misiones 1.7.3 y Plan de Equipo 1.0.1 (dos manos y la información al pasar el ratón).",
                "Comes with Profession Plan 4.1.3 (choose which professions the box lists), Quest Plan 1.7.3 and Gear Plan 1.0.1 (two-handers and the hover info)." },
        },
    },
    {
        v = "1.6.2", d = "2026-12-08",
        items = {
            { "M", "Novedades más limpias: sin la fila de botones. La página muestra solo lo nuevo (o lo último de cada módulo si estás al día) y cada módulo enseña su historial en su propia página.",
                "Cleaner What's new: no more row of buttons. The page shows only what's new (or the latest of each module when you're up to date) and each module shows its history on its own page." },
            { "N", "Marca [Nuevo] en los botones de la izquierda y en las entradas que aún no has visto; se quita al salir de la página del módulo.",
                "[New] mark on the buttons on the left and on the entries you haven't seen yet; it goes away when you leave the module's page." },
        },
    },
    {
        v = "1.6.1", d = "2026-12-08",
        items = {
            { "M", "Viene con Plan de Misiones 1.7.2: en las cadenas, el clic lleva al paso en el que vas (coger, hacer o entregar) y no al principio de la cadena.",
                "Comes with Quest Plan 1.7.2: in chains, clicking leads to the step you are on (pick up, do or turn in) instead of the start of the chain." },
        },
    },
    {
        v = "1.6.0", d = "2026-12-07",
        items = {
            { "N", "Llega Plan de Equipo (carpeta PlanDeEquipo): punto lila en la ficha de personaje en la pieza que deberías mejorar y, con Ctrl+clic, dónde conseguir una mejora (misiones y mazmorras de tu nivel). Tiene su página (/kb equipo) y /equipo.",
                "Plan de Equipo (Gear Plan) arrives (PlanDeEquipo folder): a purple dot on the character sheet on the piece you should improve and, with Ctrl+click, where to get an upgrade (quests and dungeons for your level). It has its page (/kb equipo) and /equipo." },
            { "A", "Plan de Misiones ya tiene al druida en la lista de clases. Plan de Oficios: «¿Vendo o espero?» no cuenta lo ligado y el aviso de tope lleva al vendedor del libro o a quien da la misión.",
                "Quest Plan now has the druid in the class list. Profession Plan: «Sell or wait?» skips soulbound items and the cap warning leads to the book vendor or the quest giver." },
        },
    },
    {
        v = "1.5.0", d = "2026-12-07",
        items = {
            { "N", "Instalador: Instalar.bat pone todas las carpetas, Questie si falta (de su GitHub oficial, en modo discreto) y ofrece TomTom. Desinstalar.bat lo quita todo; Reiniciar-Questie.bat arregla misiones atascadas.",
                "Installer: Instalar.bat puts every folder in place, Questie if missing (from its official GitHub, quiet mode) and offers TomTom. Desinstalar.bat removes it all; Reiniciar-Questie.bat fixes stuck quests." },
            { "N", "Plan de Misiones y Plan de Mazmorra son dos módulos separados (dos carpetas, dos páginas, dos tutoriales). Si alguno no se carga, su página dice por qué.",
                "Quest Plan and Dungeon Plan are two separate modules (two folders, two pages, two tutorials). If either doesn't load, its page says why." },
        },
    },
    {
        v = "1.4.0", d = "2026-12-07",
        items = {
            { "N", "Llega Plan de Misiones, de un compañero de la hermandad: misiones cuyas recompensas te convienen y puntos en las bolsas. Tiene su página (/kb misiones), su tutorial con dibujos desde el de Kaballaddon y sale en el clic derecho de la caballa.",
                "Plan de Misiones arrives, made by a guildmate: quests whose rewards suit you, Dungeon Plan and bag dots. It has its page (/kb misiones), its illustrated tutorial from the Kaballaddon one, and shows up in the mackerel's right-click menu." },
            { "N", "Plan de Misiones necesita Questie. Si no se carga, su página dice por qué (no instalado, falta Questie, desactivado o desactualizado) y cómo arreglarlo.",
                "Quest Plan needs Questie. If it doesn't load, its page says why (not installed, Questie missing, disabled or outdated) and how to fix it." },
            { "M", "/kb <módulo> abre la página de un módulo aunque aún no esté cargado.",
                "/kb <module> opens a module's page even if it isn't loaded yet." },
            { "A", "A veces, al abrir por primera vez una ventana de un módulo (el diario de Oficios, por ejemplo) se quedaba abierta otra ventana grande debajo: ahora siempre se cierra la otra.",
                "Sometimes, opening a module window for the first time (the Oficios journal, for example) left another big window open underneath: now the other one always closes." },
        },
    },
    {
        v = "1.3.1", d = "2026-12-06",
        items = {
            { "N", "Viene con Plan de Oficios 4.1: aviso al llegar al tope de una profesión con el instructor más cercano, la mejor receta que tienes y la mejor que puedes tener para ganar oro, % del escaneo de la subasta, iconos nuevos, rutas más cortas y un filtro de recolección (mira sus novedades).",
                "Comes with Profession Plan 4.1: a warning when a profession hits its cap with the nearest trainer, the best recipe you have and the best you can get to make gold, auction scan %, new icons, shorter routes and a gathering filter (see its release notes)." },
            { "N", "El clic derecho en la caballa del minimapa lleva al filtro de recolección; en el mapa grande y en el borde del minimapa hay otra caballa pequeña para lo mismo.",
                "Right-clicking the minimap mackerel leads to the gathering filter; on the world map and the minimap edge there's another small mackerel for it." },
            { "M", "Las ventanas (Kaballaddon, tutoriales, diario de Oficios, tablón de Encargos) tienen de fondo la piedra oscura del juego en vez de negro liso; se sigue leyendo bien y no se transparenta el mundo.",
                "Windows (Kaballaddon, tutorials, the Oficios journal, the Encargos board) now use the game's dark stone background instead of flat black; still easy to read and the world doesn't show through." },
            { "M", "El tutorial ya dice que están Plan de Oficios y Plan de Encargos, y las instrucciones de instalación hablan de las cuatro carpetas.",
                "The tutorial now says Profession Plan and Request Plan are both here, and the install instructions mention all four folders." },
        },
    },
    {
        v = "1.3.0", d = "2026-12-06",
        items = {
            { "N", "Llega Plan de Encargos (módulo Kaballaddon_Encargos): ya tiene su página en la ventana de Kaballaddon y su tutorial desde el de Kaballaddon.",
                "Request Plan is here (Kaballaddon_Encargos module): it has its page in the Kaballaddon window and its tutorial from the Kaballaddon one." },
            { "M", "El calendario de la hermandad queda disponible para los módulos (leer eventos, fechas y apuntados).",
                "The guild calendar is available to modules (reading events, dates and sign-ups)." },
        },
    },
    {
        v = "1.2.3", d = "2026-12-05",
        items = {
            { "M", "/kb calendario lee todos los eventos de prueba y dice quién se ha apuntado a cada uno, cómo (inscrito, provisional...) y cuándo contestó.",
                "/kb calendar reads every test event and says who signed up to each one, how (signed up, tentative...) and when they answered." },
        },
    },
    {
        v = "1.2.2", d = "2026-12-05",
        items = {
            { "N", "Plan de Encargos: prueba de cambiar el título de un evento del calendario (/kb calendario titulo), para marcar en el título los encargos hechos o cancelados.",
                "Request Plan: test for changing a calendar event's title (/kb calendar title), to show done or cancelled requests in the title." },
        },
    },
    {
        v = "1.2.1", d = "2026-12-05",
        items = {
            { "N", "Plan de Encargos: prueba de editar un evento del calendario (/kb calendario editar), para marcar encargos como cogidos o hechos.",
                "Request Plan: test for editing a calendar event (/kb calendar edit), to mark requests as taken or done." },
            { "M", "Editar y borrar eventos de prueba van en dos clics (el primero abre el evento y el segundo guarda o borra), y se comprueba de verdad si ha funcionado.",
                "Editing and deleting test events take two clicks (the first opens the event, the second saves or deletes), and the result is really checked." },
        },
    },
    {
        v = "1.2.0", d = "2026-12-05",
        items = {
            { "N", "La ventana de Kaballaddon tiene una barra a la izquierda con una página de inicio por módulo. La de Plan de Oficios da acceso directo al diario completo, al objetivo, a las zonas, al objetivo de oro, al recuadro, a qué vender y a su tutorial.",
                "The Kaballaddon window has a sidebar with a home page for each module. The Profession Plan one has shortcuts to the full journal, goal, zones, gold target, tracker, what to sell and its tutorial." },
            { "N", "Página de Plan de Encargos (próximamente), con botones para comprobar si el calendario de la hermandad sirve para guardar los encargos: /kb calendario, /kb calendario prueba y /kb calendario borrar.",
                "Request Plan page (coming soon), with buttons to check whether the guild calendar can store requests: /kb calendar, /kb calendar test and /kb calendar clean." },
            { "N", "El tutorial de Kaballaddon termina con el tutorial de cada módulo: al cerrar el de Plan de Oficios vuelves al de Kaballaddon.",
                "The Kaballaddon tutorial ends with each module's tutorial: closing the Profession Plan one brings you back." },
            { "M", "Las ventanas ya no se pisan: al abrir una (Kaballaddon, un tutorial, el diario de Oficios...) se cierran las demás, y las que salen al entrar esperan su turno.",
                "Windows no longer overlap: opening one (Kaballaddon, a tutorial, the Oficios journal...) closes the others, and the ones that show on login wait their turn." },
            { "A", "El dibujo del tutorial pone la caballa donde está ahora, arriba a la izquierda del minimapa.",
                "The tutorial drawing shows the mackerel where it is now, top left of the minimap." },
        },
    },
    {
        v = "1.1.1", d = "2026-12-05",
        items = {
            { "A", "El botón de la caballa ya no se queda escondido debajo del de otro addon (por ejemplo, Spoken): busca solo un hueco libre en el borde del minimapa, salvo que lo hayas movido tú.",
                "The mackerel button no longer hides under another addon's button (Spoken, for example): it finds a free spot on the minimap edge by itself, unless you moved it." },
            { "M", "Las ventanas de Kaballaddon tienen el fondo opaco: ya no se transparenta el juego por detrás del texto.",
                "Kaballaddon windows have a solid background: the game no longer shows through behind the text." },
            { "M", "/kb historial dice cuál es el último mensaje que ha leído y avisa si el texto llega protegido (en Forever, el addon no puede leer el texto del historial).",
                "/kb history shows the latest message it read and warns when the text arrives protected (in Forever, the addon can't read the history text)." },
            { "A", "En la pestaña Versiones, el punto de conectado ya se ve (antes salía un cuadrado).",
                "In the Versions tab, the online dot now shows (it used to be a square)." },
        },
    },
    {
        v = "1.1.0", d = "2026-12-05",
        items = {
            { "N", "Tutorial de Kaballaddon: 7 páginas con dibujos que explican el botón, las novedades, las versiones, los módulos y lo que viene. Sale al entrar hasta que marques \"No volver a mostrar\"; /kb tutorial lo vuelve a abrir.",
                "Kaballaddon tutorial: 7 illustrated pages about the button, the release notes, versions, modules and what's coming. It shows on login until you tick \"Don't show again\"; /kb tutorial opens it again." },
            { "N", "Logo nuevo: la silueta de una caballa, en el botón del minimapa, en la ventana y en la lista de AddOns.",
                "New logo: a mackerel silhouette, on the minimap button, the window and the AddOns list." },
            { "M", "Al entrar, las ventanas salen de una en una: primero el tutorial, luego las novedades y luego el tutorial de cada módulo.",
                "On login, windows show up one at a time: first the tutorial, then the release notes, then each module's tutorial." },
        },
    },
    {
        v = "1.0.0", d = "2026-12-05",
        items = {
            { "N", "Nace Kaballaddon, el addon de la hermandad Kaballabe: un solo addon con un módulo por apartado. Plan de Oficios es el primero.",
                "Kaballaddon is born, the Kaballabe guild addon: one addon with a module for each feature. Profession Plan is the first one." },
            { "N", "Novedades: cada vez que entras con una versión nueva, salen solas las novedades de lo que ha cambiado. Siempre se pueden consultar con /kb novedades.",
                "What's new: every time you log in with a new version, the changes show up on their own. You can always check them with /kb news." },
            { "N", "Control de versiones: al entrar se comparan las versiones con la hermandad y te avisa si alguien tiene una más nueva. La pestaña Versiones dice quién va atrasado, también quien sigue con Plan de Oficios 3.x.",
                "Version check: on login versions are compared with the guild and you're told if someone has a newer one. The Versions tab shows who is behind, including anyone still on Profession Plan 3.x." },
            { "N", "Botón en el minimapa: clic abre Kaballaddon, clic derecho los módulos. Lleva una ! cuando hay algo nuevo.",
                "Minimap button: click opens Kaballaddon, right-click the modules. It shows a ! when there's something new." },
            { "N", "Opciones: activar o desactivar cada módulo, el botón del minimapa, el idioma y el aviso de novedades.",
                "Options: turn each module on or off, the minimap button, the language and the what's-new popup." },
            { "N", "Prueba del historial del chat de hermandad (/kb historial): comprueba hasta cuántos días atrás llega. Es lo que usarán los encargos para que se vean aunque quien los pidió no esté conectado.",
                "Guild chat history check (/kb history): checks how many days back it goes. Requests will use it so they're visible even when whoever posted them is offline." },
        },
    },
}
