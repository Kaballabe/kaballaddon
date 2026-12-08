-- Plan de Oficios: datos fijos del juego.
-- Profesiones (por su línea de habilidad), nodos de recolección con la habilidad que piden,
-- zonas con su nivel y lo que crece o se mina en ellas, y casas de subastas.
-- Las densidades de las zonas (3 mucho, 2 bastante, 1 poco) son aproximadas: en cuanto
-- el addon conoce nodos reales de una zona (tuyos o compartidos), manda lo que se ha visto.
local ADDON, ns = ...

---------------------------------------------------------------------------
-- Profesiones
---------------------------------------------------------------------------
-- kind: craft (ventana de recetas), gather (nodos), skin (bichos), fish
-- open: hechizo que abre la ventana (si no es el propio nombre de la profesión)
-- partner: la recolección que le da materiales
ns.PROFS = {
    [171] = { key = "alch", es = "Alquimia", en = "Alchemy", kind = "craft", partner = 182, icon = "Interface\\Icons\\Trade_Alchemy" },
    [164] = { key = "bs", es = "Herrería", en = "Blacksmithing", kind = "craft", partner = 186, icon = "Interface\\Icons\\Trade_BlackSmithing" },
    [333] = { key = "ench", es = "Encantamiento", en = "Enchanting", kind = "craft", icon = "Interface\\Icons\\Trade_Engraving" },
    [202] = { key = "eng", es = "Ingeniería", en = "Engineering", kind = "craft", partner = 186, icon = "Interface\\Icons\\Trade_Engineering" },
    [165] = { key = "lw", es = "Peletería", en = "Leatherworking", kind = "craft", partner = 393, icon = "Interface\\Icons\\Trade_LeatherWorking" },
    [197] = { key = "tail", es = "Sastrería", en = "Tailoring", kind = "craft", icon = "Interface\\Icons\\Trade_Tailoring" },
    [182] = { key = "herb", es = "Herboristería", en = "Herbalism", kind = "gather", icon = "Interface\\Icons\\Trade_Herbalism" },
    [186] = { key = "mine", es = "Minería", en = "Mining", kind = "gather", open = 2656, icon = "Interface\\Icons\\Trade_Mining" },
    [393] = { key = "skin", es = "Desuello", en = "Skinning", kind = "skin", icon = "Interface\\Icons\\INV_Misc_Pelt_Wolf_01" },
    [185] = { key = "cook", es = "Cocina", en = "Cooking", kind = "craft", secondary = true, icon = "Interface\\Icons\\INV_Misc_Food_15" },
    [129] = { key = "aid", es = "Primeros auxilios", en = "First Aid", kind = "craft", secondary = true, icon = "Interface\\Icons\\Spell_Holy_SealOfSacrifice" },
    [356] = { key = "fish", es = "Pesca", en = "Fishing", kind = "fish", secondary = true, icon = "Interface\\Icons\\Trade_Fishing" },
}

-- Nombres con los que el juego puede llamarlas (España, México e inglés). Además, al buscar se
-- ignoran tildes y mayúsculas, y se añade el nombre que da tu juego al hechizo de cada profesión
-- (ns.PROF_SPELLS), así vale aunque Forever la llame de otra forma.
ns.PROF_NAMES = {
    ["alquimia"] = 171, ["alchemy"] = 171,
    ["herrería"] = 164, ["blacksmithing"] = 164,
    ["encantamiento"] = 333, ["enchanting"] = 333,
    ["ingeniería"] = 202, ["engineering"] = 202,
    ["peletería"] = 165, ["marroquinería"] = 165, ["leatherworking"] = 165,
    ["sastrería"] = 197, ["costura"] = 197, ["tailoring"] = 197,
    ["herboristería"] = 182, ["botánica"] = 182, ["herbalism"] = 182,
    ["minería"] = 186, ["mining"] = 186,
    ["desuello"] = 393, ["desollar"] = 393, ["skinning"] = 393,
    ["cocina"] = 185, ["cooking"] = 185,
    ["primeros auxilios"] = 129, ["first aid"] = 129,
    ["pesca"] = 356, ["fishing"] = 356,
}

-- El hechizo de aprendiz de cada profesión: su nombre en tu juego es el de la profesión
ns.PROF_SPELLS = {
    [171] = 2259, [164] = 2018, [333] = 7411, [202] = 4036, [165] = 2108, [197] = 3908,
    [182] = 2366, [186] = 2575, [393] = 8613, [185] = 2550, [129] = 3273, [356] = 7620,
}

-- Rangos: hasta dónde llega cada uno y el nivel que pide aprender el siguiente
ns.RANKS = {
    { max = 75, name = "Aprendiz", en = "Apprentice", level = 5 },
    { max = 150, name = "Oficial", en = "Journeyman", level = 10 },
    { max = 225, name = "Experto", en = "Expert", level = 20 },
    { max = 300, name = "Artesano", en = "Artisan", level = 35 },
}

-- Hechizos de recolección (cualquier rango)
ns.GATHER_SPELLS = {
    [2366] = 182, [2368] = 182, [3570] = 182, [11993] = 182,   -- Recolectar hierbas
    [2575] = 186, [2576] = 186, [3564] = 186, [10248] = 186,   -- Minería
}

---------------------------------------------------------------------------
-- Nodos: la clave es el objeto principal que dan (hierba o mena)
---------------------------------------------------------------------------
-- prof: 182 hierbas, 186 minería. skill: la habilidad que pide.
ns.NODES = {
    -- Hierbas
    [2447] = { prof = 182, skill = 1, es = "Flor de paz", en = "Peacebloom" },
    [765] = { prof = 182, skill = 1, es = "Hojaplata", en = "Silverleaf" },
    [2449] = { prof = 182, skill = 15, es = "Raíz de tierra", en = "Earthroot" },
    [785] = { prof = 182, skill = 50, es = "Marregal", en = "Mageroyal" },
    [2450] = { prof = 182, skill = 70, es = "Brezospina", en = "Briarthorn" },
    [3820] = { prof = 182, skill = 85, es = "Alga estranguladora", en = "Stranglekelp" },
    [2453] = { prof = 182, skill = 100, es = "Hierba cardenal", en = "Bruiseweed" },
    [3355] = { prof = 182, skill = 115, es = "Acérita salvaje", en = "Wild Steelbloom" },
    [3369] = { prof = 182, skill = 120, es = "Musgo de tumba", en = "Grave Moss" },
    [3356] = { prof = 182, skill = 125, es = "Sangrerregia", en = "Kingsblood" },
    [3357] = { prof = 182, skill = 150, es = "Vidarraíz", en = "Liferoot" },
    [3818] = { prof = 182, skill = 160, es = "Pálida", en = "Fadeleaf" },
    [3821] = { prof = 182, skill = 170, es = "Espina de oro", en = "Goldthorn" },
    [3358] = { prof = 182, skill = 185, es = "Mostacho de Khadgar", en = "Khadgar's Whisker" },
    [3819] = { prof = 182, skill = 195, es = "Invernalia", en = "Wintersbite" },
    [4625] = { prof = 182, skill = 205, es = "Flor de fuego", en = "Firebloom" },
    [8831] = { prof = 182, skill = 210, es = "Loto cárdeno", en = "Purple Lotus" },
    [8836] = { prof = 182, skill = 220, es = "Lágrimas de Arthas", en = "Arthas' Tears" },
    [8838] = { prof = 182, skill = 230, es = "Solea", en = "Sungrass" },
    [8839] = { prof = 182, skill = 235, es = "Carolina", en = "Blindweed" },
    [8845] = { prof = 182, skill = 245, es = "Champiñón fantasma", en = "Ghost Mushroom" },
    [8846] = { prof = 182, skill = 250, es = "Gromsanguina", en = "Gromsblood" },
    [13464] = { prof = 182, skill = 260, es = "Sansam dorado", en = "Golden Sansam" },
    [13463] = { prof = 182, skill = 270, es = "Hojasueño", en = "Dreamfoil" },
    [13465] = { prof = 182, skill = 280, es = "Salvia de montaña", en = "Mountain Silversage" },
    [13466] = { prof = 182, skill = 285, es = "Flor de peste", en = "Plaguebloom" },
    [13467] = { prof = 182, skill = 290, es = "Setelo", en = "Icecap" },
    [13468] = { prof = 182, skill = 300, es = "Loto negro", en = "Black Lotus" },
    -- Menas (el torio sale de vetas pequeñas, 245, y enriquecidas, 275)
    [2770] = { prof = 186, skill = 1, es = "Filón de cobre", en = "Copper Vein" },
    [2771] = { prof = 186, skill = 65, es = "Filón de estaño", en = "Tin Vein" },
    [2775] = { prof = 186, skill = 75, es = "Filón de plata", en = "Silver Vein" },
    [2772] = { prof = 186, skill = 125, es = "Depósito de hierro", en = "Iron Deposit" },
    [2776] = { prof = 186, skill = 155, es = "Filón de oro", en = "Gold Vein" },
    [3858] = { prof = 186, skill = 175, es = "Depósito de mitril", en = "Mithril Deposit" },
    [7911] = { prof = 186, skill = 230, es = "Depósito de veraplata", en = "Truesilver Deposit" },
    [11370] = { prof = 186, skill = 230, es = "Depósito de hierro negro", en = "Dark Iron Deposit" },
    [10620] = { prof = 186, skill = 245, es = "Filón de torio", en = "Thorium Vein" },
}

-- Icono propio (con transparencia) de cada mena: Media\ore_<clave>.tga y, en anillo, ring_<clave>.tga
ns.MEDIA = "Interface\\AddOns\\" .. ADDON .. "\\Media\\"
ns.ORE_ICON = {
    [2770] = "copper", [2771] = "tin", [2775] = "silver", [2772] = "iron", [2776] = "gold",
    [3858] = "mithril", [7911] = "truesilver", [11370] = "darkiron", [10620] = "thorium",
}

-- Objetos que salen de un nodo pero no dicen qué nodo es (piedras, gemas, Cardo nudoso)
ns.SECONDARY_LOOT = {
    [2452] = 2450, -- Cardo nudoso: Brezospina (o Marregal)
    [2835] = true, [2836] = true, [2838] = true, [7912] = true, [12365] = true, -- piedras
    [774] = true, [818] = true, [1210] = true, [1206] = true, [1705] = true, [1529] = true,
    [3864] = true, [7909] = true, [7910] = true, [12361] = true, [12364] = true, [12799] = true,
    [12800] = true, [11382] = true,
}

-- Lo que da de media cada nodo
ns.YIELD = { [182] = 2.2, [186] = 2.4 }

---------------------------------------------------------------------------
-- Zonas: mapa, nivel mínimo y máximo, bando (A Alianza, H Horda, C de los dos)
-- y lo que hay: hierbas y menas con su densidad aproximada.
---------------------------------------------------------------------------
local function Z(map, min, max, side, nodes)
    local t = {}
    for id, d in nodes:gmatch("(%d+)=(%d)") do t[tonumber(id)] = tonumber(d) end
    return { map = map, min = min, max = max, side = side, nodes = t }
end

ns.ZONES = {
    -- Kalimdor
    Z(1438, 1, 10, "A", "2447=3 765=3 2449=2"),                                   -- Teldrassil
    Z(1411, 1, 10, "H", "2447=3 765=3 2449=2 2770=3"),                             -- Durotar
    Z(1412, 1, 10, "H", "2447=3 765=3 2449=2 2770=2"),                             -- Mulgore
    Z(1439, 10, 20, "A", "2447=2 765=2 2449=3 785=3 2450=2 2453=1 2770=3 2771=2"), -- Costa Oscura
    Z(1413, 10, 25, "H", "2447=2 765=2 2449=3 785=3 2450=3 2453=2 3820=1 2770=3 2771=3 2775=1"), -- Los Baldíos
    Z(1442, 15, 27, "C", "785=2 2450=3 2453=3 3355=2 2449=1 2770=2 2771=3 2775=2 2772=1"), -- Sierra Espolón
    Z(1440, 18, 30, "C", "2450=3 2453=3 785=2 3820=1 3355=2 3356=2 3357=1 2771=3 2775=2 2772=1"), -- Vallefresno
    Z(1441, 25, 35, "C", "2453=2 3355=3 3356=3 2450=1 3818=1 2771=2 2775=2 2772=3 2776=1"), -- Las Mil Agujas
    Z(1443, 30, 40, "C", "3356=3 3357=2 3818=2 3821=2 3358=2 3355=2 8845=1 8846=1 2772=3 2775=2 2776=2 3858=1 2771=1"), -- Desolace
    Z(1445, 35, 45, "C", "3356=2 3357=3 3818=2 3821=2 3358=2 8831=1 2772=2 2776=2 2775=1 3858=2"), -- Marjal Revolcafango
    Z(1444, 40, 50, "C", "3821=2 3358=3 8831=3 8838=2 8836=1 4625=1 3858=3 7911=2 2772=2 2776=2"), -- Feralas
    Z(1446, 40, 50, "C", "4625=3 8831=1 8838=1 8836=1 3858=3 7911=2 2772=2 2776=2 2775=1 10620=1"), -- Tanaris
    Z(1447, 45, 55, "C", "8831=3 8838=3 13464=2 13463=2 13465=1 3858=3 7911=2 10620=2 2776=1"), -- Azshara
    Z(1448, 48, 55, "C", "8836=3 8838=3 8846=3 13464=2 13463=2 13465=2 13466=2 3858=2 7911=1 10620=2"), -- Frondavil
    Z(1449, 48, 55, "C", "13464=3 13463=3 13465=2 8838=2 8839=2 8836=1 3858=3 7911=2 10620=3"), -- Cráter de Un'Goro
    Z(1451, 55, 60, "C", "13463=3 13464=2 13465=2 13468=1 10620=3 7911=1 3858=1"), -- Silithus
    Z(1452, 55, 60, "C", "13467=3 13465=2 13463=2 13464=2 13468=1 10620=3 3858=2 7911=1"), -- Cuna del Invierno
    -- Reinos del Este
    Z(1429, 1, 10, "A", "2447=3 765=3 2449=2 2770=3"),                             -- Bosque de Elwynn
    Z(1426, 1, 10, "A", "2447=3 765=3 2449=2 2770=3"),                             -- Dun Morogh
    Z(1420, 1, 10, "H", "2447=3 765=3 2449=2 2770=2"),                             -- Claros de Tirisfal
    Z(1436, 10, 20, "A", "2447=2 765=2 2449=3 785=3 2450=2 2770=3 2771=1"),       -- Páramos de Poniente
    Z(1432, 10, 20, "A", "2447=2 765=2 2449=3 785=3 2450=3 2453=1 2770=3 2771=3"), -- Loch Modan
    Z(1421, 10, 20, "H", "2447=2 765=2 2449=3 785=3 2450=3 2453=2 2770=3 2771=2"), -- Bosque de Argénteos
    Z(1433, 15, 25, "A", "785=2 2450=3 2453=3 2449=2 2770=2 2771=3 2775=1"),       -- Montañas Crestagrana
    Z(1431, 18, 30, "A", "2450=3 2453=3 3369=3 3356=2 785=1 2771=3 2775=2 2772=1"), -- Bosque del Ocaso
    Z(1437, 20, 30, "A", "2450=3 2453=3 3820=3 3355=2 3356=2 3357=2 3369=1 2771=3 2775=2 2772=2 2770=1"), -- Los Humedales
    Z(1424, 20, 30, "C", "2450=2 2453=3 3356=3 3355=2 3357=1 3818=1 2771=3 2775=2 2772=2"), -- Laderas de Trabalomas
    Z(1416, 30, 40, "C", "3356=2 3357=2 3818=2 3355=2 3819=3 2772=3 2776=2 2775=2 3858=1"), -- Montañas de Alterac
    Z(1417, 30, 40, "C", "3356=3 3357=3 3818=3 3821=3 3358=2 3355=2 2453=1 8845=1 2772=3 2776=2 2775=2 2771=1 3858=1"), -- Tierras Altas de Arathi
    Z(1434, 30, 45, "C", "3356=2 3357=3 3818=3 3821=3 3358=2 8831=2 3355=2 2772=3 2776=2 2775=2 3858=2 7911=1"), -- Vega de Tuercespina
    Z(1418, 35, 45, "C", "3818=2 3821=2 3358=2 8831=1 4625=2 2772=3 2776=2 2775=2 3858=3 7911=1"), -- Tierras Inhóspitas
    Z(1435, 35, 45, "C", "3356=2 3357=3 3818=2 3821=2 3358=2 8839=2 8838=1 2772=2 2776=2 3858=2"), -- Pantano de las Penas
    Z(1425, 40, 50, "C", "3821=2 3358=3 8831=3 8838=3 8836=1 8845=2 3818=1 3858=3 7911=2 2772=1 2776=2 10620=1"), -- Tierras del Interior
    Z(1427, 43, 50, "C", "4625=3 3858=3 7911=2 11370=2 2772=2 2776=1 10620=1"),   -- La Garganta de Fuego
    Z(1419, 45, 55, "C", "4625=3 8838=2 8846=2 3858=3 7911=2 10620=2"),           -- Las Tierras Devastadas
    Z(1428, 50, 58, "C", "8838=2 13464=2 13463=2 13465=2 4625=2 3858=3 7911=2 10620=3 11370=1"), -- Las Estepas Ardientes
    Z(1422, 51, 58, "C", "8836=3 8838=3 13464=2 13463=2 13465=1 13466=2 3858=2 7911=1 10620=2"), -- Tierras de la Peste del Oeste
    Z(1423, 53, 60, "C", "8836=2 8838=2 13464=2 13463=3 13465=2 13466=3 13468=1 10620=3 3858=1 7911=1"), -- Tierras de la Peste del Este
}

---------------------------------------------------------------------------
-- Pesca (aproximado, de las guías clásicas)
---------------------------------------------------------------------------
-- Dónde subirla: zona (mapa), tramo de habilidad en el que conviene pescar allí (desde, hasta) y bando.
-- Por debajo de «desde» se escapan muchos peces; por encima de «hasta» la zona ya se queda corta.
local function FZ(map, from, to, side) return { map = map, from = from, to = to, side = side } end
ns.FISH_ZONES = {
    -- 1-75: zonas de inicio y capitales
    FZ(1429, 1, 75, "A"), FZ(1426, 1, 75, "A"), FZ(1438, 1, 75, "A"), FZ(1453, 1, 75, "A"), FZ(1457, 1, 75, "A"),
    FZ(1411, 1, 75, "H"), FZ(1412, 1, 75, "H"), FZ(1420, 1, 75, "H"), FZ(1454, 1, 75, "H"), FZ(1458, 1, 75, "H"),
    -- 50-150: zonas de nivel 10-20
    FZ(1436, 50, 150, "A"), FZ(1432, 50, 150, "A"), FZ(1439, 50, 150, "A"), FZ(1433, 50, 150, "A"),
    FZ(1413, 50, 150, "C"), FZ(1421, 50, 150, "H"),
    -- 125-225: zonas de nivel 20-30
    FZ(1431, 125, 225, "A"), FZ(1437, 125, 225, "A"), FZ(1424, 125, 225, "C"), FZ(1440, 125, 225, "C"),
    FZ(1442, 125, 225, "C"), FZ(1441, 125, 225, "C"),
    -- 200-300: Vega de Tuercespina (Bahía del Botín: el libro de Experto), Desolace, Arathi, Pantano de las Penas,
    -- Marjal Revolcafango (Nat Pagle: Artesano), Alterac
    FZ(1434, 200, 300, "C"), FZ(1443, 200, 300, "C"), FZ(1417, 200, 300, "C"), FZ(1435, 200, 300, "C"),
    FZ(1445, 200, 300, "C"), FZ(1416, 200, 300, "C"),
    -- 250-300: costas y zonas altas
    FZ(1444, 250, 300, "C"), FZ(1446, 250, 300, "C"), FZ(1425, 250, 300, "C"), FZ(1449, 250, 300, "C"),
    FZ(1448, 250, 300, "C"), FZ(1422, 250, 300, "C"),
    FZ(1447, 275, 300, "C"), FZ(1452, 275, 300, "C"), FZ(1423, 275, 300, "C"), FZ(1451, 275, 300, "C"),
}
-- Lo que más se vende (para el objetivo oro): objeto, habilidad a partir de la que se pesca bien y zonas.
local function FC(id, skill, maps, en, note) return { id = id, skill = skill, maps = maps, en = en, note = note } end
ns.FISH_CATCH = {
    FC(6522, 50, { 1413 }, "Deviate Fish", "oasis"),
    FC(6358, 50, { 1436, 1439, 1413, 1437, 1434 }, "Oily Blackmouth", "bancos"),
    FC(6359, 50, { 1436, 1439, 1413, 1437, 1424 }, "Firefin Snapper", "bancos"),
    FC(21071, 50, { 1433, 1440, 1424, 1442 }, "Raw Sagefish", "bancos"),
    FC(21153, 175, { 1417, 1416, 1425, 1443, 1444 }, "Raw Greater Sagefish", "bancos"),
    FC(8365, 175, { 1417, 1425, 1416 }, "Raw Mithril Head Trout"),
    FC(13754, 225, { 1444, 1446, 1434, 1447 }, "Raw Glossy Mightfish"),
    FC(13422, 250, { 1444, 1446, 1447, 1434, 1425 }, "Stonescale Eel", "bancos"),
    FC(13759, 250, { 1444, 1449, 1448, 1452, 1425, 1422, 1423 }, "Raw Nightfin Snapper", "noche"),
    FC(13760, 250, { 1444, 1449, 1448, 1452, 1425, 1422, 1423 }, "Raw Sunscale Salmon", "día"),
    FC(13889, 275, { 1452, 1423, 1422 }, "Raw Whitescale Salmon"),
    FC(13757, 275, { 1447, 1448, 1444 }, "Lightning Eel"),
}
ns.FISH_LURE = 6529   -- Baratija brillante: +25 a la Pesca durante 10 min

-- Casas de subastas (aproximado; el addon apunta la posición real la primera vez que abres una)
ns.AUCTION = {
    { map = 1453, x = 61.0, y = 70.8, name = "Casa de subastas (Ventormenta)", en = "Auction House (Stormwind)", side = "A" },
    { map = 1455, x = 24.5, y = 74.5, name = "Casa de subastas (Forjaz, aprox.)", en = "Auction House (Ironforge, approx.)", side = "A" },
    { map = 1454, x = 54.0, y = 67.0, name = "Casa de subastas (Orgrimmar, aprox.)", en = "Auction House (Orgrimmar, approx.)", side = "H" },
    { map = 1456, x = 40.5, y = 51.5, name = "Casa de subastas (Cima del Trueno, aprox.)", en = "Auction House (Thunder Bluff, approx.)", side = "H" },
    { map = 1458, x = 64.0, y = 49.0, name = "Casa de subastas (Entrañas, aprox.)", en = "Auction House (Undercity, approx.)", side = "H" },
}

-- Desuello: la habilidad que pide un bicho según su nivel
function ns.SkinSkillFor(level)
    if level <= 10 then return 1 end
    if level <= 20 then return (level - 10) * 10 end
    return level * 5
end
