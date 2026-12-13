-- Plan de Oficios: de dónde sale lo que no se recoge en nodos.
-- Con los datos de SeedFarm.lua (CMaNGOS, GPL v3) sabe qué bichos sueltan tela y objetos verdes o
-- azules (su botín real) y dónde salen en grupo. Con eso:
--   * Encantamiento: qué verdes desencantar para el polvo/esencia que necesitas y dónde caen más
--   * Sastrería, Primeros auxilios, Ingeniería...: de dónde sacar la tela o el metal que te falta
--   * el buscador del mapa encuentra telas, materiales de encantamiento y "verdes de nivel X-Y"
-- No se guarda nada en disco: se calcula en cada sesión.
local ADDON, ns = ...

ns.farmSpots = {}   -- [mapa] = { { e, x, y (0-10000), n, r, src = "farm" }, ... }
ns.farmMobs = {}    -- [entrada] = { min, max, type, ci (tela), cp (%), g (verdes ‰), b (azules ‱), il, name }
ns.farmState = "no"

-- Telas
ns.CLOTH = {
    [2589] = { es = "Paño de lino", en = "Linen Cloth", min = 5, max = 17 },
    [2592] = { es = "Paño de lana", en = "Wool Cloth", min = 15, max = 27 },
    [4306] = { es = "Paño de seda", en = "Silk Cloth", min = 25, max = 37 },
    [4338] = { es = "Paño de tejido mágico", en = "Mageweave Cloth", min = 35, max = 47 },
    [14047] = { es = "Paño rúnico", en = "Runecloth", min = 45, max = 63 },
}

-- Materiales de desencantar: de qué nivel de objeto salen (aproximado)
ns.DE_MATS = {
    [10940] = { es = "Polvo extraño", en = "Strange Dust", il1 = 5, il2 = 25 },
    [11083] = { es = "Polvo de alma", en = "Soul Dust", il1 = 26, il2 = 35 },
    [11137] = { es = "Polvo de visión", en = "Vision Dust", il1 = 36, il2 = 45 },
    [11176] = { es = "Polvo onírico", en = "Dream Dust", il1 = 46, il2 = 55 },
    [16204] = { es = "Polvo de ilusión", en = "Illusion Dust", il1 = 56, il2 = 65 },
    [10938] = { es = "Esencia mágica inferior", en = "Lesser Magic Essence", il1 = 5, il2 = 15 },
    [10939] = { es = "Esencia mágica sublime", en = "Greater Magic Essence", il1 = 16, il2 = 20 },
    [10998] = { es = "Esencia astral inferior", en = "Lesser Astral Essence", il1 = 21, il2 = 25 },
    [11082] = { es = "Esencia astral sublime", en = "Greater Astral Essence", il1 = 26, il2 = 30 },
    [11134] = { es = "Esencia mística inferior", en = "Lesser Mystic Essence", il1 = 31, il2 = 35 },
    [11135] = { es = "Esencia mística sublime", en = "Greater Mystic Essence", il1 = 36, il2 = 40 },
    [11174] = { es = "Esencia abisal inferior", en = "Lesser Nether Essence", il1 = 41, il2 = 45 },
    [11175] = { es = "Esencia abisal sublime", en = "Greater Nether Essence", il1 = 46, il2 = 50 },
    [16202] = { es = "Esencia eterna inferior", en = "Lesser Eternal Essence", il1 = 51, il2 = 55 },
    [16203] = { es = "Esencia eterna sublime", en = "Greater Eternal Essence", il1 = 56, il2 = 65 },
    [10978] = { es = "Fragmento brillante pequeño", en = "Small Glimmering Shard", il1 = 16, il2 = 25, blue = true },
    [11084] = { es = "Fragmento brillante grande", en = "Large Glimmering Shard", il1 = 26, il2 = 30, blue = true },
    [11138] = { es = "Fragmento resplandeciente pequeño", en = "Small Glowing Shard", il1 = 31, il2 = 35, blue = true },
    [11139] = { es = "Fragmento resplandeciente grande", en = "Large Glowing Shard", il1 = 36, il2 = 40, blue = true },
    [11177] = { es = "Fragmento radiante pequeño", en = "Small Radiant Shard", il1 = 41, il2 = 45, blue = true },
    [11178] = { es = "Fragmento radiante grande", en = "Large Radiant Shard", il1 = 46, il2 = 50, blue = true },
    [14343] = { es = "Fragmento luminoso pequeño", en = "Small Brilliant Shard", il1 = 51, il2 = 55, blue = true },
    [14344] = { es = "Fragmento luminoso grande", en = "Large Brilliant Shard", il1 = 56, il2 = 65, blue = true },
}

-- Verdes y azules por nivel de objeto (para el buscador)
ns.GREEN_BANDS = { { 5, 14 }, { 15, 24 }, { 25, 34 }, { 35, 44 }, { 45, 54 }, { 55, 65 } }

-- Barras y piedras: de qué mena salen
ns.SMELT = {
    [2840] = 2770, [2841] = 2770, [2835] = 2770,     -- cobre, bronce, piedra en bruto
    [3576] = 2771, [2836] = 2771,                    -- estaño, piedra basta
    [2842] = 2775, [3577] = 2776,                    -- plata, oro
    [3575] = 2772, [3859] = 2772, [2838] = 2772,     -- hierro, acero, piedra pesada
    [3860] = 3858, [7912] = 3858,                    -- mithril, piedra sólida
    [6037] = 7911,                                   -- veraplata
    [12359] = 10620, [12365] = 10620,                -- torio, piedra densa
}

local TYPE = {
    [1] = { es = "bestia", en = "beast" }, [2] = { es = "dragonante", en = "dragonkin" }, [3] = { es = "demonio", en = "demon" },
    [4] = { es = "elemental", en = "elemental" }, [5] = { es = "gigante", en = "giant" }, [6] = { es = "no-muerto", en = "undead" },
    [7] = { es = "humanoide", en = "humanoid" }, [9] = { es = "mecánico", en = "mechanical" }, [10] = { es = "criatura", en = "creature" },
}

-- "Kobold Miner (humanoide)" en español; el nombre tal cual en inglés
function ns.FarmMobName(e)
    local m = ns.farmMobs[e]
    if not m then return "?" end
    if ns.lang == "en" then return m.name end
    local t = TYPE[m.type]
    return t and ("%s (%s)"):format(m.name, t.es) or m.name
end

function ns.LoadFarmSeed(done)
    local seed, zones = ns.FARM_SEED, ns.CLASSIC_SEED
    if not (seed and zones and ns.ClassicZone) or ns.farmState ~= "no" then return end
    ns.farmState = "cargando"
    for e36, mn, mx, typ, ci, cp, g, b, il, name in seed.mobs:gmatch("([^,;]+),(%d+),(%d+),(%d+),(%d+),(%d+),(%d+),(%d+),(%d+),([^;]+)") do
        ns.farmMobs[tonumber(e36, 36)] = { min = tonumber(mn), max = tonumber(mx), type = tonumber(typ), ci = tonumber(ci),
            cp = tonumber(cp), g = tonumber(g), b = tonumber(b), il = tonumber(il), name = name }
    end
    local it = seed.spots:gmatch("([^,;]+),(%d),([^,;]+),([^,;]+),(%d+),(%d+)")
    local count, bad = 0, 0
    local function One(e36, c, x36, y36, n, r)
        local e = tonumber(e36, 36)
        if not ns.farmMobs[e] then return end
        local map, x, y = ns.ClassicZone(zones, tonumber(c), tonumber(x36, 36) - 20000, tonumber(y36, 36) - 20000)
        if not map then return end
        local list = ns.farmSpots[map]
        if not list then list = {}; ns.farmSpots[map] = list end
        list[#list + 1] = { e = e, x = math.floor(x * 10000 + 0.5), y = math.floor(y * 10000 + 0.5), n = tonumber(n), r = tonumber(r), src = "farm" }
        count = count + 1
    end
    local function Step()
        local k = 0
        for e36, c, x36, y36, n, r in it do
            local ok, err = pcall(One, e36, c, x36, y36, n, r)
            if not ok then
                bad = bad + 1
                if bad <= 3 then ns.Log("botín", err) end
            end
            k = k + 1
            if k >= 600 then ns.After(0.05, Step); return end
        end
        ns.farmState = "cargado"
        ns.farmCount = count
        ns.RequestRefresh(0.2)
        if done then done(count) end
    end
    Step()
end

---------------------------------------------------------------------------
-- ¿Este bicho sirve para lo que se busca?
---------------------------------------------------------------------------
-- S: { kind = "cloth" | "de" | "greens", key }
function ns.FarmMobFits(m, S)
    if not (m and S) then return false end
    if S.kind == "cloth" then return m.ci == S.key and m.cp >= 8 end
    local il1, il2
    if S.kind == "de" then
        local d = ns.DE_MATS[S.key]
        if not d then return false end
        il1, il2 = d.il1, d.il2
        if d.blue and m.b < 5 then return false end
    elseif S.kind == "greens" then
        local band = ns.GREEN_BANDS[S.key]
        if not band then return false end
        il1, il2 = band[1], band[2]
    else
        return false
    end
    return m.g >= 5 and m.il >= il1 - 1 and m.il <= il2 + 1
end

-- Cuánto vale un sitio: bichos × probabilidad de lo que se busca
function ns.FarmSpotValue(sp, S)
    local m = ns.farmMobs[sp.e]
    if not m then return 0 end
    if S.kind == "cloth" then return sp.n * m.cp / 100 end
    local d = S.kind == "de" and ns.DE_MATS[S.key]
    if d and d.blue then return sp.n * m.b / 10000 end
    return sp.n * m.g / 1000
end

-- Cuadro del ratón para un sitio de bichos con botín
function ns.AddFarmLines(tt, sp, first)
    local m = ns.farmMobs[sp.e]
    if not m then return end
    if not first then tt:AddLine(" ") end
    local S = ns.search
    local icon = S and S.icon or "Interface\\Icons\\INV_Misc_Bag_10"
    tt:AddLine("|T" .. icon .. ":16|t " .. ns.FarmMobName(sp.e), 1, 0.82, 0)
    local lv = m.min == m.max and tostring(m.min) or (m.min .. "-" .. m.max)
    tt:AddLine((ns.L("Nivel %s · unos %d por aquí")):format(lv, sp.n), 1, 1, 1)
    if m.ci > 0 and m.cp > 0 then
        local c = ns.CLOTH[m.ci]
        tt:AddLine((ns.L("Tela: %s (%d%%)")):format(ns.ItemName(m.ci, c and ns.Loc(c)), m.cp), 0.9, 0.9, 0.6)
    end
    if m.g > 0 then
        tt:AddLine((ns.L("Verdes: %.1f%% · azules: %.2f%% (objetos de nivel ~%d)")):format(m.g / 10, m.b / 100, m.il), 0.4, 1, 0.4)
    end
    local level = UnitLevel("player") or 1
    if m.max > level + 2 then
        tt:AddLine((ns.L("Ojo: son de más nivel que tú (%d).")):format(level), 1, 0.45, 0.2)
    end
    tt:AddLine(ns.L("Botín de la base clásica: en Forever puede variar un poco."), 0.6, 0.6, 0.6, true)
end

---------------------------------------------------------------------------
-- De dónde sale un material (para el plan de las profesiones que fabrican)
---------------------------------------------------------------------------
-- Devuelve la entrada de búsqueda y una frase, o nil si es de vendedor / de otra profesión
function ns.MaterialSource(id)
    local ore = ns.SMELT[id]
    if ore then
        return { kind = "node", key = ore, name = ns.ItemName(ore), icon = ns.ItemIcon(ore) },
            (ns.L("%s sale de %s (Minería)")):format(ns.ItemName(id), ns.ItemName(ore))
    end
    if ns.NODES[id] then
        local info = ns.NODES[id]
        return { kind = "node", key = id, name = ns.ItemName(id, ns.Loc(info)), icon = ns.ItemIcon(id) },
            (ns.L("%s se recoge (%s)")):format(ns.ItemName(id, ns.Loc(info)), ns.ProfName(info.prof))
    end
    local c = ns.CLOTH[id]
    if c then
        return { kind = "cloth", key = id, name = ns.ItemName(id, ns.Loc(c)), icon = ns.ItemIcon(id) },
            (ns.L("%s lo sueltan humanoides de nivel %d-%d")):format(ns.ItemName(id, ns.Loc(c)), c.min, c.max)
    end
    local d = ns.DE_MATS[id]
    if d then
        return { kind = "de", key = id, name = ns.ItemName(id, ns.Loc(d)), icon = ns.ItemIcon(id) },
            (ns.L("%s sale al desencantar %s de nivel %d-%d")):format(ns.ItemName(id, ns.Loc(d)),
                d.blue and ns.L("azules") or ns.L("verdes"), d.il1, d.il2)
    end
    for _, l in ipairs(ns.LEATHER or {}) do
        if l.id == id then
            return { kind = "leather", key = id, name = ns.ItemName(id, ns.Loc(l)), icon = ns.ItemIcon(id) },
                (ns.L("%s sale al despellejar bichos de nivel %d-%d")):format(ns.ItemName(id, ns.Loc(l)), l.min, l.max)
        end
    end
    return nil
end

-- Encantamiento: qué polvo/esencia toca según la habilidad (si aún no se ha leído el libro)
local ENCH_TIERS = {
    { max = 90, dust = 10940, ess = 10938 },
    { max = 155, dust = 11083, ess = 11082 },
    { max = 200, dust = 11137, ess = 11135 },
    { max = 250, dust = 11176, ess = 11175 },
    { max = 999, dust = 16204, ess = 16203 },
}
function ns.EnchantTier(skill)
    for _, t in ipairs(ENCH_TIERS) do if skill < t.max then return t end end
    return ENCH_TIERS[#ENCH_TIERS]
end

-- Líneas para el plan de Encantamiento: qué verdes desencantar y dónde caen más
function ns.EnchantAdvice(e, reagents, skill, mode)
    local mat
    for _, g in ipairs(reagents or {}) do
        if ns.DE_MATS[g.id] and not ns.DE_MATS[g.id].blue then mat = g.id; break end
    end
    mat = mat or ns.EnchantTier(skill).dust
    local d = ns.DE_MATS[mat]
    local S = { kind = "de", key = mat, name = ns.ItemName(mat, ns.Loc(d)), icon = ns.ItemIcon(mat) }
    e.find = e.find or S
    e.lines[#e.lines + 1] = (ns.L("|cff40ff40Para %s:|r desencanta verdes de nivel %d-%d.")):format(S.name, d.il1, d.il2)
    ns.TipFact(e, ns.L("Desencanta"), (ns.L("verdes de nivel %d-%d")):format(d.il1, d.il2), S.name)
    -- lo que llevas en las bolsas: ¿desencantar o vender? (Disenchant.lua)
    if ns.DEBagLine then
        local need = { [mat] = true }
        for _, g in ipairs(reagents or {}) do if ns.DE_MATS[g.id] then need[g.id] = true end end
        ns.Safe("desencantar (tarjeta)", ns.DEBagLine, e, need)
    end
    if ns.farmState ~= "cargado" then return end
    local zones = ns.SearchZones(S)
    local parts = {}
    for i = 1, math.min(3, #zones) do
        parts[#parts + 1] = ("%s (%.1f%%)"):format(ns.MapName(zones[i].map), zones[i].pct or 0)
    end
    if #parts > 0 then
        e.lines[#e.lines + 1] = ns.L("Donde más verdes caen: ") .. table.concat(parts, ", ")
        local zl = ns.TipList(e, ns.L("Donde más verdes caen"))
        for i = 1, math.min(3, #zones) do ns.TipItem(zl, ns.MapName(zones[i].map), ("%.1f%%"):format(zones[i].pct or 0)) end
    end
    local level = UnitLevel("player") or 1
    local price = ns.Price and ns.Price(mat)
    if d.il1 > level + 2 then
        e.lines[#e.lines + 1] = (ns.L("|cffff7040Esos bichos son de más nivel que tú (%d).|r Compra verdes de ese nivel en la subasta para desencantar.")):format(level)
        ns.TipWarn(e, ns.L("Esos verdes caen de bichos de más nivel: cómpralos en la subasta"))
    end
    if price then
        e.lines[#e.lines + 1] = (ns.L("O cómpralo hecho: %s cada uno en la subasta.")):format(ns.Money(price))
        ns.TipFact(e, ns.L("En la subasta"), ns.Money(price), ns.L("c/u"))
    end
    e.lines[#e.lines + 1] = ns.L("Mayús+clic: buscarlo en el mapa.")
end

-- Para lo que te falta de una receta: de dónde sale lo primero que tenga origen conocido
function ns.MissingAdvice(e, missing)
    local shown = 0
    for _, m in ipairs(missing or {}) do
        local S, why = ns.MaterialSource(m.id)
        if S and shown < 2 then
            shown = shown + 1
            e.find = e.find or S
            local zones = ns.SearchZones(S)
            local where = zones[1] and (" · " .. ns.L("mejor zona: ") .. ns.MapName(zones[1].map)) or ""
            e.lines[#e.lines + 1] = "|cffd0d0a0" .. why .. where .. "|r"
            e.tipSrc = e.tipSrc or {}
            e.tipSrc[m.id] = why .. where
        end
    end
    if shown > 0 then e.lines[#e.lines + 1] = ns.L("Mayús+clic: buscarlo en el mapa.") end
end
