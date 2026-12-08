local ADDON = ...
-- Plan de Mazmorra shares Plan de Misiones' namespace (its Questie access, items, scoring, filters, waypoints).
local ns = PlanDeMisiones

-- Dungeons of WoW Forever and their recommended level ranges.
-- Ranges: wowforevertalent.com/es/dungeons (new ones from Blizzard's 20 Oct guide, Classic from a community chart).
-- area  = Questie area id (quests use it as zoneOrSort, dungeon NPCs as zoneID).
-- ent   = Questie dungeon entry whose entrance is used (defaults to area).
-- wing  = locale key appended to the name; wings share their instance's quests and NPCs,
--         so their mobs and loot are told apart by level.
-- soon  = announced, no data yet.
ns.Dungeons = {
    -- New in Forever
    { key = "HOT",   group = "NEW", area = 16919, min = 13, max = 18, en = "The Hall of Thanes" },
    { key = "ROL",   group = "NEW", area = 16611, min = 15, max = 20, en = "Ruins of Lordaeron" },
    { key = "EXC",   group = "NEW", area = 16732, min = 24, max = 29, en = "Excavation Site: Wetlands" },
    { key = "COD",   group = "NEW", area = 16544, min = 28, max = 33, en = "City of Dalaran" },
    { key = "DROWN", group = "NEW", area = 16550, min = 35, max = 40, en = "The Drowned City", soon = true },
    { key = "KROL",  group = "NEW", area = 16842, min = 40, max = 45, en = "Krol'dok Stronghold", soon = true },
    { key = "ALCAZ", group = "NEW", area = 16620, min = 48, max = 53, en = "Alcaz Prison", soon = true },
    { key = "BMH",   group = "NEW", area = 16554, min = 55, max = 60, en = "Blackmaw Hold", soon = true },
    { key = "SHAPE", group = "NEW", area = 16667, min = 58, max = 60, en = "The Shaper's Terrace", soon = true },

    -- Classic
    { key = "RFC",   group = "CLASSIC", area = 2437, min = 13, max = 18, en = "Ragefire Chasm" },
    { key = "WC",    group = "CLASSIC", area = 718,  min = 17, max = 24, en = "Wailing Caverns" },
    { key = "DM",    group = "CLASSIC", area = 1581, min = 17, max = 26, en = "The Deadmines" },
    { key = "SFK",   group = "CLASSIC", area = 209,  min = 22, max = 30, en = "Shadowfang Keep" },
    { key = "BFD",   group = "CLASSIC", area = 719,  min = 24, max = 32, en = "Blackfathom Deeps" },
    { key = "STOCK", group = "CLASSIC", area = 717,  min = 24, max = 32, en = "The Stockade" },
    { key = "RFK",   group = "CLASSIC", area = 491,  min = 29, max = 38, en = "Razorfen Kraul" },
    { key = "GNOME", group = "CLASSIC", area = 721,  min = 29, max = 38, en = "Gnomeregan" },
    { key = "SMGY",  group = "CLASSIC", area = 796,  min = 30, max = 38, en = "Scarlet Monastery", wing = "WING_GY" },
    { key = "SMLIB", group = "CLASSIC", area = 796,  min = 33, max = 41, en = "Scarlet Monastery", wing = "WING_LIB" },
    { key = "SMARM", group = "CLASSIC", area = 796,  min = 36, max = 44, en = "Scarlet Monastery", wing = "WING_ARM" },
    { key = "RFD",   group = "CLASSIC", area = 722,  min = 37, max = 46, en = "Razorfen Downs" },
    { key = "SMCAT", group = "CLASSIC", area = 796,  min = 38, max = 46, en = "Scarlet Monastery", wing = "WING_CATH" },
    { key = "ULDA",  group = "CLASSIC", area = 1337, min = 41, max = 51, en = "Uldaman" },
    { key = "ZF",    group = "CLASSIC", area = 1176, min = 44, max = 54, en = "Zul'Farrak" },
    { key = "MARA",  group = "CLASSIC", area = 2100, min = 46, max = 55, en = "Maraudon" },
    { key = "ST",    group = "CLASSIC", area = 1477, min = 50, max = 60, en = "The Temple of Atal'Hakkar" },
    { key = "BRD",   group = "CLASSIC", area = 1584, min = 52, max = 60, en = "Blackrock Depths" },
    { key = "DME",   group = "CLASSIC", area = 2557, ent = 10026, min = 54, max = 60, en = "Dire Maul", wing = "WING_EAST" },
    { key = "LBRS",  group = "CLASSIC", area = 1583, min = 55, max = 60, en = "Blackrock Spire", wing = "WING_LOWER" },
    { key = "DMW",   group = "CLASSIC", area = 2557, ent = 10023, min = 56, max = 60, en = "Dire Maul", wing = "WING_WEST" },
    { key = "DMN",   group = "CLASSIC", area = 2557, ent = 10022, min = 56, max = 60, en = "Dire Maul", wing = "WING_NORTH" },
    { key = "SCHOLO",group = "CLASSIC", area = 2057, min = 58, max = 60, en = "Scholomance" },
    { key = "STRATM",group = "CLASSIC", area = 2017, min = 58, max = 60, en = "Stratholme", wing = "WING_MAIN" },
    { key = "STRATS",group = "CLASSIC", area = 2017, ent = 10001, min = 58, max = 60, en = "Stratholme", wing = "WING_SERVICE" },
    { key = "UBRS",  group = "CLASSIC", area = 1583, min = 59, max = 60, en = "Blackrock Spire", wing = "WING_UPPER" },
}

ns.DUNGEON_GROUPS = { "NEW", "CLASSIC" }
ns.DUNGEON_MIN_LEVEL, ns.DUNGEON_MAX_LEVEL = 10, 60

-- Highest mob level that gives no XP (gray) to a player of this level (classic formula).
function ns.GrayLevel(level)
    if level <= 5 then return 0 end
    if level <= 39 then return level - 5 - math.floor(level / 10) end
    if level <= 59 then return level - 1 - math.floor(level / 5) end
    return level - 9
end
