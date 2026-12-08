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
        "Punto lila en la pieza que deberías mejorar y, con Ctrl+clic, dónde conseguir una mejora (misiones y mazmorras de tu nivel).",
        "A purple dot on the piece you should improve and, with Ctrl+click, where to get an upgrade (quests and dungeons for your level).",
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
