local ADDON, ns = ...

-- Two languages, switchable in game (button in the window title or /pdm lang es|en).
local STR = {}

STR.enUS = {
    CHAIN_STEPS = "Chain: %d steps (%d left)", CHAIN_MORE = "... %d earlier steps",
    SRC_BOSS = "Boss", SRC_MOB = "Mob", SRC_QUEST = "Quest", SRC_CHANCE_UNKNOWN = "chance unknown",
    DP_TOGGLE_CHART_HIDE = "Hide chart", DP_TOGGLE_CHART_SHOW = "Show chart", DP_CHOOSE = "Choose a dungeon",
    HELPER_TITLE = "Interesting Drop Helper", HELPER_BUTTON = "Interesting Drop Helper",
    HELPER_ON = "ON", HELPER_OFF = "OFF", HELPER_CONFIG = "Settings",
    HELPER_SUMMARY_PCT = "upgrade >= %d%%", HELPER_SUMMARY_PARTY = "respects the group",
    QP_DUNGEON_TT = "Dungeon quest: %s", QP_DUNGEON_CLICK = "Click: open the Dungeon Plan with this dungeon.",
    HELPER_NEED = "NEED", HELPER_GREED = "GREED", HELPER_PASS = "PASS",
    HELPER_LOADING = "item data still loading", HELPER_CANT_USE = "you can't use it (sell it)",
    HELPER_NO_STATS = "none of your stats", HELPER_EMPTY_SLOT = "that slot is empty: anything is better",
    HELPER_UPGRADE = "+%.0f%% over what you wear", HELPER_SMALL = "only +%.0f%% (you asked for %d%%)",
    HELPER_WORSE = "%.0f%% worse than what you wear", HELPER_USABLE = "useful for you",
    HELPER_NOT_MAIN_ARMOR = "not your main armor type", HELPER_LATER = "(from level %d)",
    HELPER_BETTER_FOR = "it suits %s (%s) better", HELPER_LEAVE_FOR = "leave it for %s (%s)",
    HELPER_OPT_ENABLED = "Advise on group loot rolls", HELPER_OPT_UPGRADE = "Need only if it improves what I wear",
    HELPER_OPT_MINPCT = "Minimum: +%d%%", HELPER_OPT_PARTY = "Respect the group (better for someone else = Greed / Pass)",
    HELPER_NOTE = "Only advice: you always choose. It uses the stats ticked for your class in the main window. The label shows on the roll window and in the loot tooltips here.",
    ADDON_NAME = "Quest Plan", DUNGEON_PLAN = "Dungeon Plan", OPEN_DUNGEON_PLAN = "Dungeon Plan",
    DP_LEVEL = "Level: %d", DP_MY_LEVEL = "My level", DP_CHECK_PARTY = "Check my party (too low / overleveled)",
    DP_NEW = "New in Forever", DP_CLASSIC = "Classic", DP_PICK = "Pick a dungeon on the left.",
    DP_RANGE = "Recommended: %d-%d", DP_MOBS = "Mobs: level %d-%d", DP_ENTRANCE = "Entrance: %s",
    DP_GO_ENTRANCE = "Entrance (waypoint)", DP_QUESTS = "Quests (%d)", DP_LOOT = "Interesting loot (%d)",
    DP_NO_QUESTS = "No quests known for this dungeon.", DP_NO_LOOT = "No loot matching your filters (class, armor, stats) in the data.",
    DP_LOADING = "Reading dungeon data...", DP_REQ = "req. %d", DP_GIVER = "%s - %s",
    DP_SHARED = "Quests of the whole instance (shared by its wings).",
    DP_ME = "You", DP_LOW = "%s: too low (%d)", DP_GRAY = "%s: mobs gray, no XP (%d)", DP_PART_GRAY = "%s: some mobs gray (%d)",
    DP_OK = "everyone fits", DP_NO_PARTY = "You are not in a group: showing only you.",
    DP_LOOT_FILTERS = "Loot uses the class, armor and stats chosen in the main window.",
    DP_BOSS = "Boss", DP_ELITE = "Elite", DP_ANNOUNCED = "announced",
    DP_WHEEL = "Drag the slider to change the level.",
    DP_HINT_QUEST = "Click: waypoint to the next step (pick up, do or turn in; in chains, the step you are on). Right-click: where it is turned in.",
    DP_DROPS = "Dropped by: %s", DP_SOURCE = "Ranges: wowforevertalent.com (Blizzard guide / community chart).",
    WING_GY = "Graveyard", WING_LIB = "Library", WING_ARM = "Armory", WING_CATH = "Cathedral",
    WING_EAST = "East", WING_WEST = "West", WING_NORTH = "North", WING_LOWER = "Lower", WING_UPPER = "Upper",
    DP_HINT_ROW = "Click: show quests and loot. Right-click: waypoint to the entrance.", DP_DONE = "done",
    WING_MAIN = "Main Gate", WING_SERVICE = "Service Entrance",
    TAB_GEAR = "Gear", TAB_REP = "Reputation", TAB_RARE = "Rare rewards",
    CLASS = "Class", LEVEL = "Level %d", LEVEL_PICK_TT = "Level to search quests for: yours, or another one to plan ahead or help a friend. - / + change it (Shift: 5 at a time); \"My level\" goes back to yours.", SHOW_AHEAD = "Show next levels", AHEAD_N = "+%d levels",
    HIDE_GRAY = "Hide gray quests", ONLY_READY = "Only quests available now (no pending chain)",
    SLOT = "Slot", ARMOR = "Armor", ONLY_UPGRADES = "Only upgrades over what I wear",
    STATS = "Stats that matter", PRESET = "Class preset", NONE = "None",
    FACTION = "Faction", ALL_FACTIONS = "All factions", ONLY_USABLE = "Only usable by my class",
    RARE_BAG = "Bags", RARE_TRINKET = "Trinkets", RARE_PET = "Pets", RARE_MOUNT = "Mounts",
    RARE_QUALITY = "Rare / Epic quality", RARE_RECIPE = "Recipes / patterns",
    BAG_DOTS = "Dots on quest items in bags and bank",
    GROUP_NOW = "Available at your level", GROUP_LEVEL = "Level %d",
    RESULTS = "%d results", SEARCHING = "Searching...", INDEXING = "Reading Questie database... %d%%",
    LOADING_ITEMS = "loading %d items from server", NO_QUESTIE = "Questie / QuestieDB is not loaded. Quest Plan needs it for quest data.",
    NO_RESULTS = "No quests match these filters.",
    QUEST_LEVEL = "Quest level %d (requires %d)", ZONE = "Zone", STARTS = "Starts", ENDS = "Turn in",
    REWARDS = "Rewards", REP_REWARDS = "Reputation", PREREQ_MISSING = "Needs a previous quest in the chain",
    IN_LOG = "In your quest log", CLASS_QUEST = "Class quest", SCORE = "score %s", UPGRADE = "UPGRADE",
    EQUIPPED_SCORE = "equipped: %s", NOT_LOADED = "loading...",
    HINT_ROW = "|cff00ff00Click|r: TomTom to the next step (pick up, do or turn in)   |cff00ff00Right-click|r: TomTom to this quest's turn-in",
    NEXT_LABEL = "Next:", NEXT_TAG = "next", NEXT_STEP_OF = "Step %d/%d:",
    NEXT_PICKUP = "pick up [%d] %s", NEXT_OBJECTIVE = "[%d] %s is in your log: go do its objectives",
    NEXT_TURNIN = "[%d] %s is in your log and complete: turn it in",
    NEXT_NO_OBJECTIVE = "I don't know where its objectives are: arrow to the turn-in instead.",
    HINT_ICON = "|cff00ff00Shift-click|r: link in chat",
    WAYPOINT_SET = "Waypoint: %s", WAYPOINT_FAIL = "No map location known. Go to: %s", NO_LOCATION = "No known location for this quest (%s).",
    NO_TOMTOM = "TomTom not found: using the game's map pin.",
    STARTED_BY_ITEM = "started by an item: %s",
    TT_HEADER = "Quest Plan", TT_ACTIVE = "%s (in your log)", TT_NOT_ACTIVE = "%s (you don't have it)",
    TT_DONE = "%s (completed)", TT_STARTS = "Starts quest: %s", TT_UNKNOWN = "Quest item not linked to any active quest",
    STANDING = "Your standing: %s %d/%d", STANDING_NONE = "You haven't met this faction yet",
    FACTION_N = "Faction #%d",
    LANG_SET = "Language: English", HELP = "/pdm - open/close   /pdm lang es|en   /pdm dots   /pdm questie (quiet Questie)   /pdm reset   /pdm uninstall   /pdm tutorial   /pdm minimap   /pdm writs   /pdm dungeon [tutorial|minimap]",
    RESET_DONE = "Window position and filters reset.", DOTS_ON = "Bag dots enabled.", DOTS_OFF = "Bag dots disabled.",
    MINIMAP_TT = "|cffffd100Click|r: opens Quest Plan.\n|cffffd100Right-click|r: its Kaballaddon page.",
    MINIMAP_DUNGEON_TT = "|cffffd100Click|r: opens Dungeon Plan.\n|cffffd100Right-click|r: its Kaballaddon page.",
    TAG_LOG = "in log", TAG_CHAIN = "chain", TAG_CLASS = "class",
    TAG_OUTSIDE = "before the dungeon", DP_CHAIN_HEAD = "Chain of %d quests · %d left", DP_CHAIN_DONE = "Chain of %d quests · all done",
    LANG_BUTTON_TT = "Switch language (Español / English)",
    QUIET_QUESTIE = "Quiet Questie (no icons or tracker)",
    QUIET_ON = "Questie is now quiet: Quest Plan still uses its data, but its map icons, tracker and minimap button are hidden.",
    QUIET_OFF = "Questie is back to normal (icons and tracker).",
    UNINSTALL = "Uninstall",
    UNINSTALL_TT = "Restores Questie, erases Quest Plan's settings, disables the addon and reloads the interface.",
    UNINSTALL_ASK = "Uninstall Quest Plan?\n\nQuestie will be restored, Quest Plan's settings erased and the addon disabled; the interface will reload.\n\nTo also delete its files, close the game and run Desinstalar.bat from the zip.",
    RELOAD_ASK = "Quest Plan: reload the interface now to apply the Questie change?",
    MINIMAP_ON = "Button shown on the minimap.", MINIMAP_OFF = "Button hidden from the minimap (/pdm minimap brings the spyglass back, /pdm dungeon minimap the skull).",
    MINIMAP_TT_SOLO = "|cffffd100Click|r: opens Quest Plan.\n|cffffd100Right-click|r: its Kaballaddon page.",
    TUTORIAL = "Tutorial", TUTORIAL_TT = "How it works, page by page.",
    NO_DUNGEON_ADDON = "Dungeon Plan is not loaded (PlanDeMazmorra folder missing or disabled).",
    ROLE = "Role", ROLE_AUTO_IS = "Auto: %s", ROLE_AUTO_NONE = "Auto (levelling)", ROLE_GENERAL = "General",
    ROLE_TT = "Your build's role: it decides which stats count when looking for the best gear (quests, dungeons, Gear Plan, loot rolls).\nGeneral: the average of every role your class can play (good while levelling); pick one role to count only its stats.",
    ROLE_SET = "role for %s: %s. Ticked stats adjusted.",
    LORE = "Lore Accurate", LORE_ON = "Lore Accurate on: quests and dungeons that fit your race, faction and class.",
    LORE_OFF = "Lore Accurate off: every quest and dungeon.",
    LORE_TT = "Only what makes sense for your character: hides another race's starting zone quests and the other faction's dungeons, and puts your own story first (class quests, your race's lands and capital, your class's places).",
    LORE_RACE = "Lore: your race's story", LORE_CLASS = "Lore: class quest", LORE_CLASS_ZONE = "Lore: your class's places",
    LORE_REP = "Lore: for your people", LORE_FACTION = "Lore: your faction", LORE_FACTION_REP = "Lore: for your faction",
    LORE_NEUTRAL = "Lore: neutral", LORE_DUNGEON = "Lore: tied to your race or class",
    DP_ASK_GROUP = "Ask the guild for a group", DP_ASK_GROUP_TT = "Opens a new group request in Request Plan for this dungeon, with level and roles filled in (your role is already covered).",
    DP_ASK_GROUP_NEED = "Asking the guild needs Request Plan (Kaballaddon).",
}

STR.esES = {
    CHAIN_STEPS = "Cadena: %d pasos (%d pendientes)", CHAIN_MORE = "... %d pasos anteriores",
    SRC_BOSS = "Jefe", SRC_MOB = "Bicho", SRC_QUEST = "Misión", SRC_CHANCE_UNKNOWN = "probabilidad desconocida",
    DP_TOGGLE_CHART_HIDE = "Ocultar gráfica", DP_TOGGLE_CHART_SHOW = "Mostrar gráfica", DP_CHOOSE = "Elige una mazmorra",
    HELPER_TITLE = "Consejero de botín", HELPER_BUTTON = "Consejero de botín",
    HELPER_ON = "SÍ", HELPER_OFF = "NO", HELPER_CONFIG = "Configurar",
    HELPER_SUMMARY_PCT = "mejora >= %d%%", HELPER_SUMMARY_PARTY = "respeta al grupo",
    QP_DUNGEON_TT = "Misión de mazmorra: %s", QP_DUNGEON_CLICK = "Clic: abre el Plan de Mazmorra con esta mazmorra.",
    HELPER_NEED = "NECESIDAD", HELPER_GREED = "CODICIA", HELPER_PASS = "PASAR",
    HELPER_LOADING = "datos del objeto cargando", HELPER_CANT_USE = "no lo puedes usar (para vender)",
    HELPER_NO_STATS = "no tiene ninguno de tus stats", HELPER_EMPTY_SLOT = "esa ranura está vacía: cualquier cosa es mejor",
    HELPER_UPGRADE = "+%.0f%% sobre lo que llevas", HELPER_SMALL = "solo +%.0f%% (pediste %d%%)",
    HELPER_WORSE = "%.0f%% peor que lo que llevas", HELPER_USABLE = "te sirve",
    HELPER_NOT_MAIN_ARMOR = "no es tu tipo de armadura principal", HELPER_LATER = "(desde nivel %d)",
    HELPER_BETTER_FOR = "le va mejor a %s (%s)", HELPER_LEAVE_FOR = "déjaselo a %s (%s)",
    HELPER_OPT_ENABLED = "Aconsejar en las tiradas de grupo", HELPER_OPT_UPGRADE = "Necesidad solo si mejora lo que llevo",
    HELPER_OPT_MINPCT = "Mínimo: +%d%%", HELPER_OPT_PARTY = "Respetar al grupo (si a otro le va mejor = Codicia / Pasar)",
    HELPER_NOTE = "Solo aconseja: tú eliges siempre. Usa los stats marcados para tu clase en la ventana principal. La etiqueta sale en la ventana de tirada y en los tooltips del botín de aquí.",
    ADDON_NAME = "Plan de Misiones", DUNGEON_PLAN = "Plan de Mazmorra", OPEN_DUNGEON_PLAN = "Plan de Mazmorra",
    DP_LEVEL = "Nivel: %d", DP_MY_LEVEL = "Mi nivel", DP_CHECK_PARTY = "Comprobar mi grupo (muy bajo / superleveleado)",
    DP_NEW = "Nuevas en Forever", DP_CLASSIC = "Clásicas", DP_PICK = "Elige una mazmorra a la izquierda.",
    DP_RANGE = "Recomendado: %d-%d", DP_MOBS = "Bichos: nivel %d-%d", DP_ENTRANCE = "Entrada: %s",
    DP_GO_ENTRANCE = "Entrada (flecha)", DP_QUESTS = "Misiones (%d)", DP_LOOT = "Botín interesante (%d)",
    DP_NO_QUESTS = "No se conocen misiones para esta mazmorra.", DP_NO_LOOT = "Ningún botín de los datos encaja con tus filtros (clase, armadura, stats).",
    DP_LOADING = "Leyendo datos de mazmorras...", DP_REQ = "req. %d", DP_GIVER = "%s - %s",
    DP_SHARED = "Misiones de toda la instancia (compartidas entre sus alas).",
    DP_ME = "Tú", DP_LOW = "%s: nivel bajo (%d)", DP_GRAY = "%s: bichos en gris, sin XP (%d)", DP_PART_GRAY = "%s: algunos bichos en gris (%d)",
    DP_OK = "todos encajan", DP_NO_PARTY = "No estás en grupo: solo se te comprueba a ti.",
    DP_LOOT_FILTERS = "El botín usa la clase, armadura y stats elegidos en la ventana principal.",
    DP_BOSS = "Jefe", DP_ELITE = "Élite", DP_ANNOUNCED = "anunciada",
    DP_WHEEL = "Arrastra el slider para cambiar el nivel.",
    DP_HINT_QUEST = "Clic: TomTom al siguiente paso (coger, hacer o entregar; en las cadenas, el paso en el que vas). Clic derecho: dónde se entrega.",
    DP_DROPS = "Lo suelta: %s", DP_SOURCE = "Rangos: wowforevertalent.com (guía de Blizzard / tabla de la comunidad).",
    WING_GY = "Cementerio", WING_LIB = "Biblioteca", WING_ARM = "Armería", WING_CATH = "Catedral",
    WING_EAST = "Este", WING_WEST = "Oeste", WING_NORTH = "Norte", WING_LOWER = "Inferior", WING_UPPER = "Superior",
    DP_HINT_ROW = "Clic: ver misiones y botín. Clic derecho: TomTom a la entrada.", DP_DONE = "hecha",
    WING_MAIN = "Puerta principal", WING_SERVICE = "Entrada de servicio",
    TAB_GEAR = "Equipo", TAB_REP = "Reputación", TAB_RARE = "Recompensas raras",
    CLASS = "Clase", LEVEL = "Nivel %d", LEVEL_PICK_TT = "Nivel para el que buscar misiones: el tuyo u otro, para ir adelantando o ayudar a un amigo. - / + lo cambian (Mayús: de 5 en 5); \"Mi nivel\" vuelve al tuyo.", SHOW_AHEAD = "Mostrar próximos niveles", AHEAD_N = "+%d niveles",
    HIDE_GRAY = "Ocultar misiones grises", ONLY_READY = "Solo disponibles ya (sin cadena pendiente)",
    SLOT = "Ranura", ARMOR = "Armadura", ONLY_UPGRADES = "Solo mejoras sobre lo que llevo",
    STATS = "Stats que me importan", PRESET = "Preset de clase", NONE = "Ninguno",
    FACTION = "Facción", ALL_FACTIONS = "Todas las facciones", ONLY_USABLE = "Solo usable por mi clase",
    RARE_BAG = "Bolsas", RARE_TRINKET = "Abalorios", RARE_PET = "Mascotas", RARE_MOUNT = "Monturas",
    RARE_QUALITY = "Calidad rara / épica", RARE_RECIPE = "Recetas / patrones",
    BAG_DOTS = "Puntos en objetos de misión de las bolsas y el banco",
    GROUP_NOW = "Disponibles a tu nivel", GROUP_LEVEL = "Nivel %d",
    RESULTS = "%d resultados", SEARCHING = "Buscando...", INDEXING = "Leyendo base de datos de Questie... %d%%",
    LOADING_ITEMS = "cargando %d objetos del servidor", NO_QUESTIE = "Questie / QuestieDB no está cargado. Plan de Misiones lo necesita para los datos de misiones.",
    NO_RESULTS = "Ninguna misión cumple estos filtros.",
    QUEST_LEVEL = "Misión de nivel %d (requiere %d)", ZONE = "Zona", STARTS = "Empieza", ENDS = "Entrega",
    REWARDS = "Recompensas", REP_REWARDS = "Reputación", PREREQ_MISSING = "Necesitas una misión previa de la cadena",
    IN_LOG = "En tu registro de misiones", CLASS_QUEST = "Misión de clase", SCORE = "puntos %s", UPGRADE = "MEJORA",
    EQUIPPED_SCORE = "equipado: %s", NOT_LOADED = "cargando...",
    HINT_ROW = "|cff00ff00Clic|r: TomTom al siguiente paso (coger, hacer o entregar)   |cff00ff00Clic derecho|r: TomTom a la entrega de esta misión",
    NEXT_LABEL = "Siguiente:", NEXT_TAG = "siguiente", NEXT_STEP_OF = "Paso %d/%d:",
    NEXT_PICKUP = "coger [%d] %s", NEXT_OBJECTIVE = "[%d] %s ya la tienes en el registro: ve a hacer sus objetivos",
    NEXT_TURNIN = "[%d] %s ya la tienes en el registro y completa: entrégala",
    NEXT_NO_OBJECTIVE = "No sé dónde están sus objetivos: te pongo la flecha a la entrega.",
    HINT_ICON = "|cff00ff00Mayús+clic|r: enlazar en el chat",
    WAYPOINT_SET = "Flecha: %s", WAYPOINT_FAIL = "No conozco el mapa. Ve a: %s", NO_LOCATION = "No hay ubicación conocida para esta misión (%s).",
    NO_TOMTOM = "TomTom no encontrado: uso el marcador del mapa del juego.",
    STARTED_BY_ITEM = "empieza con un objeto: %s",
    TT_HEADER = "Plan de Misiones", TT_ACTIVE = "%s (la tienes)", TT_NOT_ACTIVE = "%s (no la tienes)",
    TT_DONE = "%s (completada)", TT_STARTS = "Empieza la misión: %s", TT_UNKNOWN = "Objeto de misión sin misión activa conocida",
    STANDING = "Tu reputación: %s %d/%d", STANDING_NONE = "Aún no conoces esta facción",
    FACTION_N = "Facción #%d",
    LANG_SET = "Idioma: Español", HELP = "/pdm - abrir/cerrar   /pdm lang es|en   /pdm dots   /pdm questie (Questie discreto)   /pdm reset   /pdm desinstalar   /pdm tutorial   /pdm minimapa   /pdm libranzas   /pdm mazmorra [tutorial|minimapa]",
    RESET_DONE = "Posición y filtros reiniciados.", DOTS_ON = "Puntos en bolsas activados.", DOTS_OFF = "Puntos en bolsas desactivados.",
    MINIMAP_TT = "|cffffd100Clic|r: abre Plan de Misiones.\n|cffffd100Clic derecho|r: su página en Kaballaddon.",
    MINIMAP_DUNGEON_TT = "|cffffd100Clic|r: abre Plan de Mazmorra.\n|cffffd100Clic derecho|r: su página en Kaballaddon.",
    TAG_LOG = "en registro", TAG_CHAIN = "cadena", TAG_CLASS = "clase",
    TAG_OUTSIDE = "antes de la mazmorra", DP_CHAIN_HEAD = "Cadena de %d misiones · faltan %d", DP_CHAIN_DONE = "Cadena de %d misiones · todas hechas",
    LANG_BUTTON_TT = "Cambiar idioma (Español / English)",
    QUIET_QUESTIE = "Questie discreto (sin iconos ni rastreador)",
    QUIET_ON = "Questie en modo discreto: Plan de Misiones sigue usando sus datos, pero se ocultan sus iconos del mapa, el rastreador y el botón del minimapa.",
    QUIET_OFF = "Questie vuelve a la normalidad (iconos y rastreador).",
    UNINSTALL = "Desinstalar",
    UNINSTALL_TT = "Restaura Questie, borra los ajustes de Plan de Misiones, desactiva el addon y recarga la interfaz.",
    UNINSTALL_ASK = "¿Desinstalar Plan de Misiones?\n\nSe restaurará Questie, se borrarán los ajustes de Plan de Misiones y se desactivará el addon; la interfaz se recargará.\n\nPara borrar también sus archivos, cierra el juego y ejecuta Desinstalar.bat del zip.",
    RELOAD_ASK = "Plan de Misiones: ¿recargar la interfaz ahora para aplicar el cambio de Questie?",
    MINIMAP_ON = "Botón visible en el minimapa.", MINIMAP_OFF = "Botón quitado del minimapa (/pdm minimapa vuelve a sacar el catalejo, /pdm mazmorra minimapa la calavera).",
    MINIMAP_TT_SOLO = "|cffffd100Clic|r: abre Plan de Misiones.\n|cffffd100Clic derecho|r: su página en Kaballaddon.",
    TUTORIAL = "Tutorial", TUTORIAL_TT = "Cómo funciona, página a página.",
    NO_DUNGEON_ADDON = "Plan de Mazmorra no está cargado (falta la carpeta PlanDeMazmorra o está desactivado).",
    ROLE = "Rol", ROLE_AUTO_IS = "Auto: %s", ROLE_AUTO_NONE = "Auto (subir de nivel)", ROLE_GENERAL = "General",
    ROLE_TT = "El rol de tu build: decide qué estadísticas cuentan al buscar el mejor equipo (misiones, mazmorras, Plan de Equipo, tiradas de botín).\nGeneral: la media de todos los roles de tu clase (lo mejor para subir de nivel); elige un rol para contar solo sus estadísticas.",
    ROLE_SET = "rol de %s: %s. Estadísticas marcadas ajustadas.",
    LORE = "Lore Accurate", LORE_ON = "Lore Accurate activado: misiones y mazmorras que encajan con tu raza, facción y clase.",
    LORE_OFF = "Lore Accurate desactivado: todas las misiones y mazmorras.",
    LORE_TT = "Solo lo que tiene sentido para tu personaje: oculta las misiones de la zona de inicio de otra raza y las mazmorras de la otra facción, y pone primero tu propia historia (misiones de clase, las tierras y la capital de tu raza, los lugares de tu clase).",
    LORE_RACE = "Lore: historia de tu raza", LORE_CLASS = "Lore: misión de clase", LORE_CLASS_ZONE = "Lore: lugares de tu clase",
    LORE_REP = "Lore: para tu pueblo", LORE_FACTION = "Lore: tu facción", LORE_FACTION_REP = "Lore: para tu facción",
    LORE_NEUTRAL = "Lore: neutral", LORE_DUNGEON = "Lore: ligada a tu raza o clase",
    DP_ASK_GROUP = "Pedir grupo a la hermandad", DP_ASK_GROUP_TT = "Abre un encargo de grupo nuevo en Plan de Encargos para esta mazmorra, con el nivel y los roles ya puestos (tu rol ya está cubierto).",
    DP_ASK_GROUP_NEED = "Para pedirlo a la hermandad hace falta Plan de Encargos (Kaballaddon).",
}

-- Names shown in dropdowns (independent of the client language).
STR.enUS.CLASSES = { WARRIOR="Warrior", PALADIN="Paladin", HUNTER="Hunter", ROGUE="Rogue", PRIEST="Priest", SHAMAN="Shaman", MAGE="Mage", WARLOCK="Warlock", DRUID="Druid", DEATHKNIGHT="Death Knight", MONK="Monk" }
STR.esES.CLASSES = { WARRIOR="Guerrero", PALADIN="Paladín", HUNTER="Cazador", ROGUE="Pícaro", PRIEST="Sacerdote", SHAMAN="Chamán", MAGE="Mago", WARLOCK="Brujo", DRUID="Druida", DEATHKNIGHT="Caballero de la Muerte", MONK="Monje" }

STR.enUS.SLOTS = { ANY="Any gear", WEAPON="Any weapon", WEAPON1H="One-hand weapon", WEAPON2H="Two-hand weapon", RANGED="Ranged / relic", OFFHAND="Shield / off-hand", HEAD="Head", NECK="Neck", SHOULDER="Shoulder", BACK="Back", CHEST="Chest", WRIST="Wrist", HANDS="Hands", WAIST="Waist", LEGS="Legs", FEET="Feet", FINGER="Ring", TRINKET="Trinket", BAG="Bag" }
STR.esES.SLOTS = { ANY="Cualquier equipo", WEAPON="Cualquier arma", WEAPON1H="Arma de una mano", WEAPON2H="Arma de dos manos", RANGED="A distancia / reliquia", OFFHAND="Escudo / mano izquierda", HEAD="Cabeza", NECK="Cuello", SHOULDER="Hombros", BACK="Espalda", CHEST="Pecho", WRIST="Muñecas", HANDS="Manos", WAIST="Cintura", LEGS="Piernas", FEET="Pies", FINGER="Anillo", TRINKET="Abalorio", BAG="Bolsa" }

STR.enUS.STATNAMES = { STR="Strength", AGI="Agility", STA="Stamina", INT="Intellect", SPI="Spirit", AP="Attack power", SP="Spell power", HEAL="Healing", CRIT="Critical", HIT="Hit", MP5="Mana / 5s", DEF="Defense / block", ARMOR="Armor", DPS="Weapon DPS" }
STR.esES.STATNAMES = { STR="Fuerza", AGI="Agilidad", STA="Aguante", INT="Intelecto", SPI="Espíritu", AP="Poder de ataque", SP="Poder hechizos", HEAL="Sanación", CRIT="Crítico", HIT="Golpe", MP5="Maná / 5s", DEF="Defensa / bloqueo", ARMOR="Armadura", DPS="DPS del arma" }

STR.enUS.ARMORS = { AUTO = "Auto (my class)", [1] = "Cloth", [2] = "Leather", [3] = "Mail", [4] = "Plate", ANY = "Any I can wear" }
STR.esES.ARMORS = { AUTO = "Auto (mi clase)", [1] = "Tela", [2] = "Cuero", [3] = "Mallas", [4] = "Placas", ANY = "Cualquiera que pueda llevar" }

STR.enUS.STANDINGS = { "Hated", "Hostile", "Unfriendly", "Neutral", "Friendly", "Honored", "Revered", "Exalted" }
STR.enUS.ROLES = { TANK = "Tank", HEAL = "Healer", MELEE = "DPS (melee)", RANGED = "DPS (ranged)", CASTER = "DPS (spells)" }
STR.esES.ROLES = { TANK = "Tanque", HEAL = "Sanador", MELEE = "DPS (cuerpo a cuerpo)", RANGED = "DPS (a distancia)", CASTER = "DPS (hechizos)" }

STR.esES.STANDINGS = { "Odiado", "Hostil", "Adverso", "Neutral", "Amistoso", "Honorable", "Reverenciado", "Exaltado" }

-- «Mis misiones» tab (1.10.0)
for k, v in pairs({
    TAB_MINE = "My quests",
    MQ_HELP = "Your quest log, sorted by what to do with each quest: turn in, do, only if you pass by, leave for later or abandon.\n\nIt weighs the colour (quest level against yours, that is, the experience), whether the reward improves your gear for your class and role, and the money.\n\n|cff00ff00Click|r: arrow to the next step.\n|cffff5050X|r: abandon (it asks first).",
    MQ_G_TURNIN = "Turn in now (%d)", MQ_G_DO = "Do them (%d)", MQ_G_OPTIONAL = "Only if you pass by (%d)",
    MQ_G_LATER = "Leave for later (%d)", MQ_G_ABANDON = "Abandon (%d)",
    MQ_R_COMPLETE = "You have everything: go and turn it in.", MQ_R_FAILED = "It failed: it can no longer be completed.",
    MQ_R_RED = "Quest level %d and you are %d: still too hard.", MQ_R_ORANGE = "A bit hard (level %d): lots of experience.",
    MQ_R_YELLOW = "Right for your level: good experience.", MQ_R_GREEN = "Easy: less experience.",
    MQ_R_GRAY = "Gray: it hardly gives any experience now.", MQ_R_MAXLEVEL = "You are at max level: only money and gear count.",
    MQ_R_GROUP = "Group quest (%d players): better with company.", MQ_R_DUNGEON = "It is done in %s: go from level %d, in a group.",
    MQ_R_IN_DUNGEON = "It is done in a dungeon: %s.", MQ_R_UPGRADE = "Its reward improves your gear: %s (+%d%%).",
    MQ_R_USABLE = "Its reward suits you, but does not beat what you wear.", MQ_R_XP = "Experience: %s",
    MQ_R_MONEY = "Money: %s", MQ_R_CLASS = "Class quest: it usually gives something important.",
    MQ_R_CHAIN = "It opens the next one in the chain: %s.", MQ_R_UNKNOWN = "Questie does not know this quest: I can only tell its colour.",
    MQ_ABANDON = "Abandon", MQ_ABANDON_TT = "Abandon this quest (it asks first).",
    MQ_ABANDON_ASK = "Abandon «%s»?\n\nIt leaves your quest log and you lose its progress (you can pick it up again from whoever gives it).",
    MQ_ABANDONED = "quest abandoned: %s", MQ_ABANDON_FAIL = "I could not abandon «%s»: do it from the quest log.",
    MQ_EMPTY = "Your quest log is empty.", MQ_STATUS = "%d quests in your log", MQ_UPGRADE_SHORT = "UPGRADE",
}) do STR.enUS[k] = v end

for k, v in pairs({
    TAB_MINE = "Mis misiones",
    MQ_HELP = "Tu registro de misiones, ordenado por lo que conviene hacer con cada una: entregar, hacer, solo si te pilla de paso, dejar para más tarde o abandonar.\n\nCuenta el color (nivel de la misión frente al tuyo, o sea, la experiencia), si la recompensa te mejora el equipo para tu clase y rol, y el dinero.\n\n|cff00ff00Clic|r: flecha al siguiente paso.\n|cffff5050X|r: abandonar (pregunta antes).",
    MQ_G_TURNIN = "Entregar ya (%d)", MQ_G_DO = "Hazlas (%d)", MQ_G_OPTIONAL = "Solo si te pillan de paso (%d)",
    MQ_G_LATER = "Para más tarde (%d)", MQ_G_ABANDON = "Abandonar (%d)",
    MQ_R_COMPLETE = "Ya lo tienes todo: ve a entregarla.", MQ_R_FAILED = "Ha fallado: ya no se puede completar.",
    MQ_R_RED = "Es de nivel %d y tú eres %d: aún es muy difícil.", MQ_R_ORANGE = "Algo difícil (nivel %d): da mucha experiencia.",
    MQ_R_YELLOW = "Va con tu nivel: buena experiencia.", MQ_R_GREEN = "Fácil: da menos experiencia.",
    MQ_R_GRAY = "Gris: ya casi no da experiencia.", MQ_R_MAXLEVEL = "Estás al nivel máximo: solo cuentan el dinero y el equipo.",
    MQ_R_GROUP = "Misión de grupo (%d jugadores): mejor acompañado.", MQ_R_DUNGEON = "Se hace en %s: ve a partir del nivel %d, en grupo.",
    MQ_R_IN_DUNGEON = "Se hace en una mazmorra: %s.", MQ_R_UPGRADE = "Su recompensa te mejora el equipo: %s (+%d%%).",
    MQ_R_USABLE = "Su recompensa te sirve, pero no mejora lo que llevas.", MQ_R_XP = "Experiencia: %s",
    MQ_R_MONEY = "Dinero: %s", MQ_R_CLASS = "Misión de clase: suele dar algo importante.",
    MQ_R_CHAIN = "Abre la siguiente de la cadena: %s.", MQ_R_UNKNOWN = "Questie no conoce esta misión: solo te puedo decir su color.",
    MQ_ABANDON = "Abandonar", MQ_ABANDON_TT = "Abandonar esta misión (pregunta antes).",
    MQ_ABANDON_ASK = "¿Abandonar «%s»?\n\nSale de tu registro y pierdes lo que llevas hecho (la puedes volver a coger de quien la da).",
    MQ_ABANDONED = "misión abandonada: %s", MQ_ABANDON_FAIL = "No he podido abandonar «%s»: hazlo desde el registro de misiones.",
    MQ_EMPTY = "Tu registro de misiones está vacío.", MQ_STATUS = "%d misiones en tu registro", MQ_UPGRADE_SHORT = "MEJORA",
}) do STR.esES[k] = v end

-- New look (1.11.0): tabs «Find quests · My quests», the goal as a choice and the options in line
for k, v in pairs({
    DP_L_RANGE = "Recommended", DP_L_MOBS = "Mobs", DP_L_ENTRANCE = "Entrance", DP_MAP_TT = "Click: see the entrance on the map (with a pin, or a TomTom arrow).",
    TAB_SEARCH = "Find quests", BAG_DOTS_SHORT = "Bag dots", QUIET_SHORT = "Quiet Questie",
    GOAL_GEAR = "Gear", GOAL_REP = "Reputation", GOAL_RARE = "Rare",
    GOAL_GEAR_TT = "Quests whose reward improves your gear.",
    GOAL_REP_TT = "Quests that give reputation with a faction.",
    GOAL_RARE_TT = "Quests with rare rewards: bags, trinkets, pets, mounts, recipes...",
}) do STR.enUS[k] = v end
for k, v in pairs({
    DP_L_RANGE = "Recomendado", DP_L_MOBS = "Bichos", DP_L_ENTRANCE = "Entrada", DP_MAP_TT = "Clic: ver la entrada en el mapa (con un punto, o la flecha de TomTom).",
    TAB_SEARCH = "Buscar misiones", BAG_DOTS_SHORT = "Puntos en bolsas", QUIET_SHORT = "Questie discreto",
    GOAL_GEAR = "Equipo", GOAL_REP = "Reputación", GOAL_RARE = "Raras",
    GOAL_GEAR_TT = "Misiones cuya recompensa te mejora el equipo.",
    GOAL_REP_TT = "Misiones que dan reputación con una facción.",
    GOAL_RARE_TT = "Misiones con recompensas raras: bolsas, abalorios, mascotas, monturas, recetas...",
}) do STR.esES[k] = v end

-- «Craftsman's Writs» tab (1.14.0)
for k, v in pairs({
    TAB_WRITS = "Writs",
    WR_HELP = "The 150 Craftsman's Writs. Each one can be handed in only |cffffd100once|r per character.\n\n|cffffd100Where they come from|r\nAny enemy can drop them, matching the level of the zone. They are also sold at the Auction House, and Sealed Writs hold a random one.\n\n|cffffd100What they give|r\nJourneyman: 175 reputation and up to 1 gold.\nExpert: 225 and up to 2 gold 50.\nArtisan: 300 and up to 6 gold.\n\nYou don't need the profession: you can buy the item. It must not be soulbound (don't equip it).\n\n|cff00ff00Click|r: arrow to where it is handed in.",
    WR_PROF = "Profession", WR_TIER = "Rank", WR_ANY = "All", WR_SHOW_DONE = "Show the ones already done",
    WR_P_ALCHEMY = "Alchemy", WR_P_BLACKSMITHING = "Blacksmithing", WR_P_ENGINEERING = "Engineering",
    WR_P_LEATHERWORKING = "Leatherworking", WR_P_TAILORING = "Tailoring",
    WR_T_JOURNEYMAN = "Journeyman", WR_T_EXPERT = "Expert", WR_T_ARTISAN = "Artisan",
    WR_G_TURNIN = "Hand in now (%d)", WR_G_ACTIVE = "In your quest log (%d)", WR_G_HAVE = "You have the writ: use it (%d)",
    WR_G_OPEN = "You can still do them (%d)", WR_G_LEVEL = "You need more levels (%d)", WR_G_DONE = "Already done (%d)",
    WR_S_TURNIN = "You have everything: go and hand it in.", WR_S_ACTIVE = "It is in your quest log: get what it asks for.",
    WR_S_HAVE = "You have the writ (bags or bank) and haven't done it: use it to start the quest.",
    WR_S_OPEN = "You haven't done it: you can still benefit from it.", WR_S_LEVEL = "You need level %d.",
    WR_S_DONE = "Already done: it can't be repeated.",
    WR_ASKS = "Asks for", WR_YOU_HAVE = "You have (bags and bank)", WR_REP = "+%d reputation with %s", WR_POUCH = "Coin Pouch: up to %s",
    WR_EXALTED = "You are already Exalted with them: only the pouch is of use to you.",
    WR_WHERE = "The writ: dropped by enemies of its level, or bought at the Auction House.",
    WR_BOE = "What it asks for must not be soulbound: don't equip it.",
    WR_HINT = "Click: arrow to where it is handed in.", WR_NO_PLACE = "Questie doesn't know where yet",
    WR_TAG_HAVE = "have it", WR_TAG_DONE = "Done",
    WR_TT_DONE = "Writ already done: no longer of use to this character.", WR_TT_OPEN = "Writ not done yet: you can still benefit from it.",
    WR_STATUS = "%d of %d done  ·  %d reputation left", WR_EMPTY = "No writs with these filters.",
    WR_NO_DATA = "Your Questie doesn't have the writs: update it.",
}) do STR.enUS[k] = v end
for k, v in pairs({
    TAB_WRITS = "Libranzas",
    WR_HELP = "Las 150 libranzas del artesano. Cada una se entrega |cffffd100una sola vez|r por personaje.\n\n|cffffd100De dónde salen|r\nLas sueltan los enemigos, según el nivel de la zona. También se venden en la subasta, y las libranzas selladas traen una al azar.\n\n|cffffd100Qué dan|r\nOficial: 175 de reputación y hasta 1 de oro.\nExperto: 225 y hasta 2 de oro y 50 de plata.\nArtesano: 300 y hasta 6 de oro.\n\nNo hace falta la profesión: puedes comprar el objeto. No puede estar ligado (no te lo equipes).\n\n|cff00ff00Clic|r: flecha a donde se entrega.",
    WR_PROF = "Profesión", WR_TIER = "Rango", WR_ANY = "Todas", WR_SHOW_DONE = "Enseñar las ya hechas",
    WR_P_ALCHEMY = "Alquimia", WR_P_BLACKSMITHING = "Herrería", WR_P_ENGINEERING = "Ingeniería",
    WR_P_LEATHERWORKING = "Peletería", WR_P_TAILORING = "Sastrería",
    WR_T_JOURNEYMAN = "Oficial", WR_T_EXPERT = "Experto", WR_T_ARTISAN = "Artesano",
    WR_G_TURNIN = "Entregar ya (%d)", WR_G_ACTIVE = "En tu registro (%d)", WR_G_HAVE = "Tienes la libranza: úsala (%d)",
    WR_G_OPEN = "Aún puedes hacerlas (%d)", WR_G_LEVEL = "Te falta nivel (%d)", WR_G_DONE = "Ya hechas (%d)",
    WR_S_TURNIN = "Ya lo tienes todo: ve a entregarla.", WR_S_ACTIVE = "La tienes en el registro: consigue lo que pide.",
    WR_S_HAVE = "Tienes la libranza (bolsas o banco) y no la has hecho: úsala para empezar la misión.",
    WR_S_OPEN = "No la has hecho: aún puedes beneficiarte.", WR_S_LEVEL = "Necesitas nivel %d.",
    WR_S_DONE = "Ya la hiciste: no se puede repetir.",
    WR_ASKS = "Pide", WR_YOU_HAVE = "Tienes (bolsas y banco)", WR_REP = "+%d de reputación con %s", WR_POUCH = "Bolsa de monedas: hasta %s",
    WR_EXALTED = "Ya eres Exaltado con ellos: solo te sirve la bolsa.",
    WR_WHERE = "La libranza: la sueltan enemigos de su nivel, o se compra en la subasta.",
    WR_BOE = "Lo que pide no puede estar ligado a ti: no te lo equipes.",
    WR_HINT = "Clic: flecha a donde se entrega.", WR_NO_PLACE = "Questie aún no sabe dónde",
    WR_TAG_HAVE = "lo tienes", WR_TAG_DONE = "Hecha",
    WR_TT_DONE = "Libranza ya hecha: a este personaje ya no le sirve.", WR_TT_OPEN = "Libranza sin hacer: aún puedes beneficiarte.",
    WR_STATUS = "%d de %d hechas  ·  quedan %d de reputación", WR_EMPTY = "No hay libranzas con estos filtros.",
    WR_NO_DATA = "Tu Questie no trae las libranzas: actualízalo.",
}) do STR.esES[k] = v end

ns.Strings = STR

function ns.GetLang()
    -- With Kaballaddon (the guild hub) the language is always its own (/kb idioma, Options page).
    local K = rawget(_G, "Kaballaddon")
    if type(K) == "table" and (K.lang == "es" or K.lang == "en") then return K.lang == "es" and "esES" or "enUS" end
    local lang = PlanDeMisionesDB and PlanDeMisionesDB.lang or "auto"
    if lang == "esES" or lang == "enUS" then return lang end
    local client = GetLocale()
    if client == "esES" or client == "esMX" then return "esES" end
    return "enUS"
end

-- ns.L.KEY or ns.L("KEY") -> text in the active language (falls back to English, then the key).
ns.L = setmetatable({}, {
    __index = function(_, key)
        local t = STR[ns.GetLang()]
        local v = t and t[key]
        if v == nil then v = STR.enUS[key] end
        if v == nil then v = key end
        return v
    end,
    __call = function(self, key) return self[key] end,
})
