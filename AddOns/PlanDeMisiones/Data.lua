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

-- Our stat keys and the GetItemStats keys that feed them.
D.STATS = {
    { key = "STR",   mods = { "ITEM_MOD_STRENGTH_SHORT" } },
    { key = "AGI",   mods = { "ITEM_MOD_AGILITY_SHORT" } },
    { key = "STA",   mods = { "ITEM_MOD_STAMINA_SHORT" } },
    { key = "INT",   mods = { "ITEM_MOD_INTELLECT_SHORT" } },
    { key = "SPI",   mods = { "ITEM_MOD_SPIRIT_SHORT" } },
    { key = "AP",    mods = { "ITEM_MOD_ATTACK_POWER_SHORT", "ITEM_MOD_RANGED_ATTACK_POWER_SHORT", "ITEM_MOD_MELEE_ATTACK_POWER_SHORT" } },
    { key = "SP",    mods = { "ITEM_MOD_SPELL_POWER_SHORT", "ITEM_MOD_SPELL_DAMAGE_DONE_SHORT" } },
    { key = "HEAL",  mods = { "ITEM_MOD_SPELL_HEALING_DONE_SHORT" } },
    { key = "CRIT",  mods = { "ITEM_MOD_CRIT_RATING_SHORT", "ITEM_MOD_CRIT_MELEE_RATING_SHORT", "ITEM_MOD_CRIT_RANGED_RATING_SHORT", "ITEM_MOD_CRIT_SPELL_RATING_SHORT" } },
    { key = "HIT",   mods = { "ITEM_MOD_HIT_RATING_SHORT", "ITEM_MOD_HIT_MELEE_RATING_SHORT", "ITEM_MOD_HIT_RANGED_RATING_SHORT", "ITEM_MOD_HIT_SPELL_RATING_SHORT" } },
    { key = "MP5",   mods = { "ITEM_MOD_MANA_REGENERATION_SHORT", "ITEM_MOD_POWER_REGEN0_SHORT" } },
    { key = "DEF",   mods = { "ITEM_MOD_DEFENSE_SKILL_RATING_SHORT", "ITEM_MOD_BLOCK_RATING_SHORT", "ITEM_MOD_BLOCK_VALUE_SHORT", "ITEM_MOD_DODGE_RATING_SHORT", "ITEM_MOD_PARRY_RATING_SHORT" } },
    { key = "ARMOR", mods = { "RESISTANCE0_NAME" } },
    { key = "DPS",   mods = { "ITEM_MOD_DAMAGE_PER_SECOND_SHORT" } },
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
