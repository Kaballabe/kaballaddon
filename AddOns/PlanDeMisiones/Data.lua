local ADDON, ns = ...

-- Static game knowledge used to judge rewards (Classic rules).
local D = {}
ns.Data = D

local function set(list)
    local t = {}
    for _, v in ipairs(list) do t[v] = true end
    return t
end

-- Weapon subclasses (item class 2) each class can learn.
-- 0 1H axe, 1 2H axe, 2 bow, 3 gun, 4 1H mace, 5 2H mace, 6 polearm, 7 1H sword, 8 2H sword,
-- 10 staff, 13 fist, 15 dagger, 16 thrown, 18 crossbow, 19 wand, 20 fishing pole
D.WEAPONS = {
    WARRIOR = set({ 0, 1, 2, 3, 4, 5, 6, 7, 8, 10, 13, 15, 16, 18, 20 }),
    PALADIN = set({ 0, 1, 4, 5, 6, 7, 8, 20 }),
    HUNTER  = set({ 0, 1, 2, 3, 6, 7, 8, 10, 13, 15, 16, 18, 20 }),
    ROGUE   = set({ 2, 3, 4, 7, 13, 15, 16, 18, 20 }),
    PRIEST  = set({ 4, 10, 15, 19, 20 }),
    SHAMAN  = set({ 0, 1, 4, 5, 10, 13, 15, 20 }),
    MAGE    = set({ 7, 10, 15, 19, 20 }),
    WARLOCK = set({ 7, 10, 15, 19, 20 }),
    DRUID   = set({ 4, 5, 10, 13, 15, 20 }),
}

-- Armor subclass (item class 4): 1 cloth, 2 leather, 3 mail, 4 plate. {before 40, from 40}
D.ARMOR = {
    WARRIOR = { 3, 4 }, PALADIN = { 3, 4 },
    HUNTER = { 2, 3 }, SHAMAN = { 2, 3 },
    ROGUE = { 2, 2 }, DRUID = { 2, 2 },
    PRIEST = { 1, 1 }, MAGE = { 1, 1 }, WARLOCK = { 1, 1 },
}
D.SHIELD = { WARRIOR = true, PALADIN = true, SHAMAN = true }
-- Relics: 7 libram, 8 idol, 9 totem
D.RELIC = { PALADIN = 7, DRUID = 8, SHAMAN = 9 }

-- Our stat keys and the GetItemStats keys that feed them. Every stat says its unit (what one point of
-- its weight means) and every game key says how to turn its value into that unit, in D.MOD_UNITS below:
-- tools/comprobar.py fails if a key has no unit, so a new one can't be added «as is» by mistake.
--   unit: "point" (Strength, Defense...), "pct" (Crit, Hit: weights are per 1%), "armor", "dps"
--   pick: "max" when the keys are the same stat under different names (the game may give both: count once),
--         "sum" when they are different things that add up (Defense + dodge + parry + block).
D.STATS = {
    { key = "STR",   unit = "point", pick = "sum", mods = { "ITEM_MOD_STRENGTH_SHORT" } },
    { key = "AGI",   unit = "point", pick = "sum", mods = { "ITEM_MOD_AGILITY_SHORT" } },
    { key = "STA",   unit = "point", pick = "sum", mods = { "ITEM_MOD_STAMINA_SHORT" } },
    { key = "INT",   unit = "point", pick = "sum", mods = { "ITEM_MOD_INTELLECT_SHORT" } },
    { key = "SPI",   unit = "point", pick = "sum", mods = { "ITEM_MOD_SPIRIT_SHORT" } },
    { key = "AP",    unit = "point", pick = "max", mods = { "ITEM_MOD_ATTACK_POWER_SHORT", "ITEM_MOD_RANGED_ATTACK_POWER_SHORT", "ITEM_MOD_MELEE_ATTACK_POWER_SHORT" } },
    { key = "SP",    unit = "point", pick = "max", mods = { "ITEM_MOD_SPELL_POWER_SHORT", "ITEM_MOD_SPELL_DAMAGE_DONE_SHORT" } },
    { key = "HEAL",  unit = "point", pick = "max", mods = { "ITEM_MOD_SPELL_HEALING_DONE_SHORT" } },
    { key = "CRIT",  unit = "pct",   pick = "max", mods = { "ITEM_MOD_CRIT_RATING_SHORT", "ITEM_MOD_CRIT_MELEE_RATING_SHORT", "ITEM_MOD_CRIT_RANGED_RATING_SHORT", "ITEM_MOD_CRIT_SPELL_RATING_SHORT" } },
    { key = "HIT",   unit = "pct",   pick = "max", mods = { "ITEM_MOD_HIT_RATING_SHORT", "ITEM_MOD_HIT_MELEE_RATING_SHORT", "ITEM_MOD_HIT_RANGED_RATING_SHORT", "ITEM_MOD_HIT_SPELL_RATING_SHORT" } },
    { key = "MP5",   unit = "point", pick = "max", mods = { "ITEM_MOD_MANA_REGENERATION_SHORT", "ITEM_MOD_POWER_REGEN0_SHORT" } },
    { key = "DEF",   unit = "point", pick = "sum", mods = { "ITEM_MOD_DEFENSE_SKILL_RATING_SHORT", "ITEM_MOD_BLOCK_RATING_SHORT", "ITEM_MOD_BLOCK_VALUE_SHORT", "ITEM_MOD_DODGE_RATING_SHORT", "ITEM_MOD_PARRY_RATING_SHORT" } },
    { key = "ARMOR", unit = "armor", pick = "sum", mods = { "RESISTANCE0_NAME" } },
    { key = "DPS",   unit = "dps",   pick = "max", mods = { "ITEM_MOD_DAMAGE_PER_SECOND_SHORT" } },
}

-- How each game key becomes its stat's unit.
--   same   = the game already gives it in the stat's unit (Strength 7 = 7 Strength).
--   rating = the game gives a rating, the tooltip shows a %: «Improves your chance to get a critical strike by
--            0.5%» comes as ITEM_MOD_CRIT_RATING_SHORT = 7. perPct is how much rating is 1% (a first guess:
--            Plan de Misiones measures it on your own items, see ns.RatingPerPct); toUnit turns 1% into the
--            stat's unit (1 for Crit / Hit; dodge, parry and block go into Defense: 1% ≈ 6 points of Defense).
--   scale  = multiply by this (Block value: 10 block ≈ 1 point of Defense).
D.MOD_UNITS = {
    ITEM_MOD_STRENGTH_SHORT = "same", ITEM_MOD_AGILITY_SHORT = "same", ITEM_MOD_STAMINA_SHORT = "same",
    ITEM_MOD_INTELLECT_SHORT = "same", ITEM_MOD_SPIRIT_SHORT = "same",
    ITEM_MOD_ATTACK_POWER_SHORT = "same", ITEM_MOD_RANGED_ATTACK_POWER_SHORT = "same", ITEM_MOD_MELEE_ATTACK_POWER_SHORT = "same",
    ITEM_MOD_SPELL_POWER_SHORT = "same", ITEM_MOD_SPELL_DAMAGE_DONE_SHORT = "same", ITEM_MOD_SPELL_HEALING_DONE_SHORT = "same",
    ITEM_MOD_MANA_REGENERATION_SHORT = "same", ITEM_MOD_POWER_REGEN0_SHORT = "same",
    ITEM_MOD_DEFENSE_SKILL_RATING_SHORT = "same", -- «Increased Defense +3» comes as 3
    RESISTANCE0_NAME = "same", ITEM_MOD_DAMAGE_PER_SECOND_SHORT = "same",
    ITEM_MOD_CRIT_RATING_SHORT = { rating = 14, toUnit = 1 }, ITEM_MOD_CRIT_MELEE_RATING_SHORT = { rating = 14, toUnit = 1 },
    ITEM_MOD_CRIT_RANGED_RATING_SHORT = { rating = 14, toUnit = 1 }, ITEM_MOD_CRIT_SPELL_RATING_SHORT = { rating = 14, toUnit = 1 },
    ITEM_MOD_HIT_RATING_SHORT = { rating = 10, toUnit = 1 }, ITEM_MOD_HIT_MELEE_RATING_SHORT = { rating = 10, toUnit = 1 },
    ITEM_MOD_HIT_RANGED_RATING_SHORT = { rating = 10, toUnit = 1 }, ITEM_MOD_HIT_SPELL_RATING_SHORT = { rating = 8, toUnit = 1 },
    ITEM_MOD_DODGE_RATING_SHORT = { rating = 12, toUnit = 6 }, ITEM_MOD_PARRY_RATING_SHORT = { rating = 20, toUnit = 6 },
    ITEM_MOD_BLOCK_RATING_SHORT = { rating = 5, toUnit = 6 },
    ITEM_MOD_BLOCK_VALUE_SHORT = { scale = 0.1 },
}

-- Rough leveling weights per class. Any stat the user ticks that is not listed weighs 1.
-- Armor and DPS come in big numbers, so their weights are small.
D.WEIGHTS = {
    WARRIOR = { STR = 2, AGI = 1.2, STA = 1, AP = 0.5, CRIT = 10, HIT = 10, DEF = 1, ARMOR = 0.02, DPS = 3 },
    PALADIN = { STR = 2, AGI = 0.8, STA = 1, INT = 1, SPI = 0.4, AP = 0.5, SP = 0.8, HEAL = 0.5, CRIT = 8, HIT = 8, MP5 = 1.5, ARMOR = 0.02, DPS = 3 },
    HUNTER  = { AGI = 2, STA = 1, INT = 0.6, SPI = 0.2, AP = 0.5, CRIT = 10, HIT = 10, MP5 = 1, ARMOR = 0.02, DPS = 2.5 },
    ROGUE   = { AGI = 2, STR = 1, STA = 1, AP = 0.5, CRIT = 10, HIT = 10, ARMOR = 0.02, DPS = 3 },
    PRIEST  = { INT = 1.5, SPI = 1.5, STA = 0.8, SP = 1, HEAL = 0.8, CRIT = 6, MP5 = 2, ARMOR = 0.01 },
    SHAMAN  = { STR = 1.2, AGI = 1, INT = 1.2, STA = 1, SPI = 0.5, AP = 0.4, SP = 0.8, HEAL = 0.6, CRIT = 8, HIT = 8, MP5 = 1.5, ARMOR = 0.02, DPS = 2.5 },
    MAGE    = { INT = 1.5, SPI = 1, STA = 0.8, SP = 1.2, CRIT = 8, HIT = 8, MP5 = 1.5, ARMOR = 0.01 },
    WARLOCK = { INT = 1.1, STA = 1.4, SPI = 1, SP = 1.2, CRIT = 6, HIT = 8, MP5 = 1, ARMOR = 0.01 },
    DRUID   = { STR = 1, AGI = 1.2, STA = 1, INT = 1, SPI = 0.8, AP = 0.5, SP = 0.8, HEAL = 0.6, CRIT = 8, MP5 = 1.5, ARMOR = 0.02, DPS = 1 },
}
D.DEFAULT_WEIGHT = { ARMOR = 0.02, DPS = 2 }

-- Role of the build (DPS / healer / tank). The weights above are the generic leveling ones ("AUTO" with
-- no talents yet); these are per role, so a Shadow priest no longer gets Spirit and Healing gear.
-- MELEE / RANGED / CASTER are the three kinds of DPS; for the group (Plan de Encargos) they all count as damage.
D.ROLE_ORDER = { "AUTO", "TANK", "HEAL", "MELEE", "RANGED", "CASTER" }
D.ROLE_GROUP = { TANK = "t", HEAL = "s", MELEE = "d", RANGED = "d", CASTER = "d" }
D.CLASS_ROLES = {
    WARRIOR = { "MELEE", "TANK" },
    PALADIN = { "HEAL", "TANK", "MELEE" },
    HUNTER  = { "RANGED" },
    ROGUE   = { "MELEE" },
    PRIEST  = { "HEAL", "CASTER" },
    SHAMAN  = { "CASTER", "MELEE", "HEAL" },
    MAGE    = { "CASTER" },
    WARLOCK = { "CASTER" },
    DRUID   = { "CASTER", "MELEE", "TANK", "HEAL" },
}
-- Talent tree (1-3) -> role, for "AUTO" once there are talents.
D.TALENT_ROLES = {
    WARRIOR = { "MELEE", "MELEE", "TANK" },
    PALADIN = { "HEAL", "TANK", "MELEE" },
    HUNTER  = { "RANGED", "RANGED", "RANGED" },
    ROGUE   = { "MELEE", "MELEE", "MELEE" },
    PRIEST  = { "HEAL", "HEAL", "CASTER" },
    SHAMAN  = { "CASTER", "MELEE", "HEAL" },
    MAGE    = { "CASTER", "CASTER", "CASTER" },
    WARLOCK = { "CASTER", "CASTER", "CASTER" },
    DRUID   = { "CASTER", "MELEE", "HEAL" },
}
D.ROLE_WEIGHTS = {
    WARRIOR = {
        MELEE = { STR = 2, AGI = 1.2, STA = 0.6, AP = 0.5, CRIT = 10, HIT = 10, DEF = 0.1, ARMOR = 0.01, DPS = 3.5 },
        TANK  = { STA = 2, DEF = 2.5, ARMOR = 0.08, STR = 1, AGI = 1.2, HIT = 5, CRIT = 2, AP = 0.2, DPS = 1 },
    },
    PALADIN = {
        HEAL  = { INT = 2, HEAL = 1.2, SP = 0.6, MP5 = 2.5, SPI = 0.4, CRIT = 6, STA = 0.6, ARMOR = 0.005 },
        TANK  = { STA = 2, DEF = 2.5, ARMOR = 0.06, STR = 1, INT = 0.6, SP = 1.2, AGI = 0.8, HIT = 4, MP5 = 0.8, DPS = 1 },
        MELEE = { STR = 2, AGI = 1, STA = 0.6, INT = 0.4, AP = 0.5, SP = 0.3, CRIT = 10, HIT = 10, ARMOR = 0.01, DPS = 3.5 },
    },
    HUNTER = {
        RANGED = { AGI = 2, INT = 0.5, STA = 0.6, SPI = 0.1, AP = 0.5, CRIT = 10, HIT = 10, MP5 = 0.8, ARMOR = 0.01, DPS = 2.5 },
    },
    ROGUE = {
        MELEE = { AGI = 2, STR = 1, STA = 0.6, AP = 0.5, CRIT = 10, HIT = 12, ARMOR = 0.01, DPS = 3.5 },
    },
    PRIEST = {
        HEAL   = { INT = 1.5, SPI = 1.2, HEAL = 1.2, SP = 0.4, MP5 = 2.5, STA = 0.6, CRIT = 5, ARMOR = 0.005 },
        CASTER = { INT = 1, SP = 1.6, STA = 0.9, SPI = 0.2, HEAL = 0.05, HIT = 9, CRIT = 4, MP5 = 0.8, ARMOR = 0.005 },
    },
    SHAMAN = {
        CASTER = { INT = 1.2, SP = 1.5, STA = 0.7, SPI = 0.2, HEAL = 0.1, CRIT = 9, HIT = 9, MP5 = 1.5, ARMOR = 0.01 },
        MELEE  = { STR = 2, AGI = 1.4, STA = 0.7, INT = 0.4, AP = 0.5, CRIT = 10, HIT = 10, MP5 = 0.3, ARMOR = 0.01, DPS = 3.5 },
        HEAL   = { INT = 1.6, HEAL = 1.2, SP = 0.4, MP5 = 2.5, SPI = 0.3, CRIT = 6, STA = 0.6, ARMOR = 0.005 },
    },
    MAGE = {
        CASTER = { INT = 1.3, SP = 1.5, STA = 0.8, SPI = 0.5, CRIT = 8, HIT = 10, MP5 = 1, ARMOR = 0.005 },
    },
    WARLOCK = {
        CASTER = { INT = 0.9, STA = 1.4, SP = 1.6, SPI = 0.5, HIT = 10, CRIT = 5, MP5 = 0.6, ARMOR = 0.005 },
    },
    DRUID = {
        CASTER = { INT = 1.2, SP = 1.5, SPI = 0.5, STA = 0.7, HEAL = 0.1, CRIT = 8, HIT = 9, MP5 = 1.2, ARMOR = 0.005 },
        MELEE  = { STR = 2, AGI = 1.8, STA = 0.6, INT = 0.2, AP = 0.5, CRIT = 10, HIT = 10, ARMOR = 0.02 },
        TANK   = { STA = 2, ARMOR = 0.1, AGI = 1.4, DEF = 2, STR = 1.2, HIT = 4, CRIT = 2, AP = 0.2 },
        HEAL   = { INT = 1.5, SPI = 1.2, HEAL = 1.2, SP = 0.4, MP5 = 2.5, STA = 0.6, CRIT = 4, ARMOR = 0.005 },
    },
}

---------------------------------------------------------------------------
-- Lore Accurate: quests and dungeons that fit your race, faction and class.
-- Zone ids are Questie's (AreaTable), the same as a quest's zoneOrSort.
---------------------------------------------------------------------------
D.RACE_FACTION = { Human = "A", Dwarf = "A", NightElf = "A", Gnome = "A", Orc = "H", Scourge = "H", Tauren = "H", Troll = "H" }
-- Where each race's story goes while levelling (home, capital and the zones where its people are).
D.LORE_RACE_ZONES = {
    Human    = { 12, 40, 44, 10, 1519 },                    -- Elwynn, Westfall, Redridge, Duskwood, Stormwind
    Dwarf    = { 1, 38, 11, 1537, 3, 47, 51 },              -- Dun Morogh, Loch Modan, Wetlands, Ironforge, Badlands, Hinterlands, Searing Gorge
    Gnome    = { 1, 38, 1537 },                             -- Dun Morogh (Gnomeregan), Loch Modan, Ironforge
    NightElf = { 141, 148, 331, 1657, 357, 361, 16 },       -- Teldrassil, Darkshore, Ashenvale, Darnassus, Feralas, Felwood, Azshara
    Orc      = { 14, 17, 1637, 331 },                       -- Durotar, Barrens, Orgrimmar, Ashenvale (Warsong)
    Troll    = { 14, 17, 1637, 33, 47 },                    -- Durotar, Barrens, Orgrimmar, Stranglethorn, Hinterlands (Revantusk)
    Tauren   = { 215, 17, 1638, 406, 400, 405, 357 },       -- Mulgore, Barrens, Thunder Bluff, Stonetalon, Thousand Needles, Desolace, Feralas
    Scourge  = { 85, 130, 1497, 267, 36, 28, 139 },         -- Tirisfal, Silverpine, Undercity, Hillsbrad, Alterac, Plaguelands
}
-- Starting zones: Lore Accurate hides the quests of another race's starting zone.
D.LORE_START = { [12] = { Human = true }, [1] = { Dwarf = true, Gnome = true }, [141] = { NightElf = true },
    [14] = { Orc = true, Troll = true }, [215] = { Tauren = true }, [85] = { Scourge = true } }
-- Reputation of each race's capital
D.LORE_RACE_REP = { Human = 72, Dwarf = 47, Gnome = 54, NightElf = 69, Orc = 76, Tauren = 81, Scourge = 68, Troll = 530 }
D.LORE_FACTION_REP = { A = { 72, 47, 54, 69 }, H = { 76, 81, 68, 530 } }
-- Classes with their own story: druids and Moonglade / the Cenarion Circle, paladins and priests with the Argent Dawn.
D.LORE_CLASS_ZONES = { DRUID = { 493 }, PALADIN = { 28, 139 } }
D.LORE_CLASS_REP = { DRUID = { 609 }, PALADIN = { 529 }, PRIEST = { 529 } }

-- Dungeons: whose story they are (faction "A"/"H" = only that side's; races and classes with a special link).
D.DUNGEON_LORE = {
    RFC   = { faction = "H", races = { Orc = true, Troll = true } },
    WC    = { races = { Tauren = true, NightElf = true }, classes = { DRUID = true } },
    DM    = { races = { Human = true } },
    SFK   = { races = { Scourge = true } },
    BFD   = { races = { NightElf = true } },
    STOCK = { faction = "A", races = { Human = true } },
    RFK   = { races = { Tauren = true } },
    GNOME = { races = { Gnome = true } },
    SMGY  = { races = { Scourge = true } }, SMLIB = { races = { Scourge = true } },
    SMARM = { races = { Scourge = true } }, SMCAT = { races = { Scourge = true } },
    RFD   = { races = { Tauren = true } },
    ULDA  = { races = { Dwarf = true } },
    ZF    = { races = { Troll = true } },
    MARA  = { races = { Tauren = true, NightElf = true }, classes = { DRUID = true } },
    ST    = { races = { Troll = true }, classes = { DRUID = true } },
    BRD   = { races = { Dwarf = true } },
    DME   = { races = { NightElf = true } }, DMW = { races = { NightElf = true } },
    DMN   = { classes = { WARLOCK = true } },
    LBRS  = { races = { Orc = true } }, UBRS = { races = { Orc = true } },
    SCHOLO = { races = { Human = true, Scourge = true }, classes = { PALADIN = true } },
    STRATM = { classes = { PALADIN = true, PRIEST = true } }, STRATS = { classes = { PALADIN = true, PRIEST = true } },
}

-- Equipment slot filter: dropdown order and which equip locations match.
D.SLOT_ORDER = { "ANY", "WEAPON", "WEAPON1H", "WEAPON2H", "RANGED", "OFFHAND", "HEAD", "NECK", "SHOULDER", "BACK", "CHEST", "WRIST", "HANDS", "WAIST", "LEGS", "FEET", "FINGER", "TRINKET", "BAG" }
D.SLOT_LOCS = {
    WEAPON   = set({ "INVTYPE_WEAPON", "INVTYPE_WEAPONMAINHAND", "INVTYPE_WEAPONOFFHAND", "INVTYPE_2HWEAPON", "INVTYPE_RANGED", "INVTYPE_RANGEDRIGHT", "INVTYPE_THROWN" }),
    MAINHAND = set({ "INVTYPE_WEAPON", "INVTYPE_WEAPONMAINHAND", "INVTYPE_2HWEAPON" }),
    WEAPON1H = set({ "INVTYPE_WEAPON", "INVTYPE_WEAPONMAINHAND", "INVTYPE_WEAPONOFFHAND" }),
    WEAPON2H = set({ "INVTYPE_2HWEAPON" }),
    RANGED   = set({ "INVTYPE_RANGED", "INVTYPE_RANGEDRIGHT", "INVTYPE_THROWN", "INVTYPE_RELIC" }),
    OFFHAND  = set({ "INVTYPE_SHIELD", "INVTYPE_HOLDABLE", "INVTYPE_WEAPONOFFHAND" }),
    HEAD     = set({ "INVTYPE_HEAD" }),
    NECK     = set({ "INVTYPE_NECK" }),
    SHOULDER = set({ "INVTYPE_SHOULDER" }),
    BACK     = set({ "INVTYPE_CLOAK" }),
    CHEST    = set({ "INVTYPE_CHEST", "INVTYPE_ROBE" }),
    WRIST    = set({ "INVTYPE_WRIST" }),
    HANDS    = set({ "INVTYPE_HAND" }),
    WAIST    = set({ "INVTYPE_WAIST" }),
    LEGS     = set({ "INVTYPE_LEGS" }),
    FEET     = set({ "INVTYPE_FEET" }),
    FINGER   = set({ "INVTYPE_FINGER" }),
    TRINKET  = set({ "INVTYPE_TRINKET" }),
}

-- Equip location -> character slots to compare against.
D.INV_SLOTS = {
    INVTYPE_HEAD = { 1 }, INVTYPE_NECK = { 2 }, INVTYPE_SHOULDER = { 3 }, INVTYPE_CLOAK = { 15 },
    INVTYPE_CHEST = { 5 }, INVTYPE_ROBE = { 5 }, INVTYPE_WRIST = { 9 }, INVTYPE_HAND = { 10 },
    INVTYPE_WAIST = { 6 }, INVTYPE_LEGS = { 7 }, INVTYPE_FEET = { 8 },
    INVTYPE_FINGER = { 11, 12 }, INVTYPE_TRINKET = { 13, 14 },
    INVTYPE_WEAPON = { 16 }, INVTYPE_WEAPONMAINHAND = { 16 }, INVTYPE_2HWEAPON = { 16 },
    INVTYPE_WEAPONOFFHAND = { 17 }, INVTYPE_SHIELD = { 17 }, INVTYPE_HOLDABLE = { 17 },
    INVTYPE_RANGED = { 18 }, INVTYPE_RANGEDRIGHT = { 18 }, INVTYPE_THROWN = { 18 }, INVTYPE_RELIC = { 18 },
}

D.ARMOR_ORDER = { "AUTO", 1, 2, 3, 4, "ANY" }

D.RARE_ORDER = { "BAG", "TRINKET", "PET", "MOUNT", "QUALITY", "RECIPE" }

-- Classes known to the client, falling back to the Classic nine.
-- Class ids have gaps (6 = Death Knight, 10 = Monk), so GetNumClasses() (9 in Classic) stops before
-- the Druid (11): read every id up to 11 and keep only the Classic classes.
local CLASS_FILES = { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", nil, "SHAMAN", "MAGE", "WARLOCK", nil, "DRUID" }
function D.GetClasses()
    local list = {}
    for id = 1, 11 do
        local file = CLASS_FILES[id]
        if file then
            local name
            if GetClassInfo then
                local ok, n, f = pcall(GetClassInfo, id)
                if ok and f == file and type(n) == "string" and n ~= "" then name = n end
            end
            list[#list + 1] = { file = file, id = id, name = name or file }
        end
    end
    return list
end
