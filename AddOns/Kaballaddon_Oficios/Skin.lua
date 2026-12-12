-- Plan de Oficios: desuello en el mapa.
-- Con los datos de SeedSkin.lua (CMaNGOS, GPL v3) sabe dónde salen en grupo los bichos que se pueden
-- despellejar y de qué nivel son. Con eso:
--   * elige las zonas para el plan de Desuello (según el objetivo y el modo de zonas)
--   * marca en el mapa grande y en el minimapa los sitios con bichos de tu rango
--   * al pasar el ratón: qué bicho es, su nivel, cuántos salen ahí y el Desuello que pide
-- No se guarda nada en disco: se calcula en cada sesión.
local ADDON, ns = ...

ns.SKIN_LINE = 393
ns.skinSpots = {}   -- [mapa] = { { e, x, y (0-10000), n, r }, ... }
ns.skinMobs = {}    -- [entrada] = { min, max, fam, type, name }
ns.skinState = "no"

-- Familias de bestia (y tipos de criatura) con su nombre en los dos idiomas
local FAMILY = {
    [1] = { es = "Lobo", en = "Wolf" }, [2] = { es = "Felino", en = "Cat" }, [3] = { es = "Araña", en = "Spider" },
    [4] = { es = "Oso", en = "Bear" }, [5] = { es = "Jabalí", en = "Boar" }, [6] = { es = "Crocolisco", en = "Crocolisk" },
    [7] = { es = "Carroñero", en = "Carrion bird" }, [8] = { es = "Cangrejo", en = "Crab" }, [9] = { es = "Gorila", en = "Gorilla" },
    [11] = { es = "Raptor", en = "Raptor" }, [12] = { es = "Zancaalta", en = "Tallstrider" }, [15] = { es = "Manáfago", en = "Felhunter" },
    [20] = { es = "Escórpido", en = "Scorpid" }, [21] = { es = "Tortuga", en = "Turtle" }, [24] = { es = "Murciélago", en = "Bat" },
    [25] = { es = "Hiena", en = "Hyena" }, [26] = { es = "Búho", en = "Owl" }, [27] = { es = "Serpiente alada", en = "Wind serpent" },
}
local TYPE = {
    [1] = { es = "Bestia", en = "Beast" }, [2] = { es = "Dragonante", en = "Dragonkin" }, [3] = { es = "Demonio", en = "Demon" },
    [7] = { es = "Humanoide", en = "Humanoid" }, [10] = { es = "Criatura", en = "Creature" },
}
ns.SKIN_ICON = "Interface\\Icons\\INV_Misc_Pelt_Wolf_01"

-- "Jabalí (Stonetusk Boar)" en español; el nombre tal cual en inglés
function ns.SkinMobName(e)
    local m = ns.skinMobs[e]
    if not m then return "?" end
    if ns.lang == "en" then return m.name end
    local kind = FAMILY[m.fam] or TYPE[m.type]
    return kind and ("%s (%s)"):format(kind.es, m.name) or m.name
end

local function ParseMobs(seed)
    for e36, mn, mx, fam, typ, name in seed.mobs:gmatch("([^,;]+),(%d+),(%d+),(%d+),(%d+),([^;]+)") do
        ns.skinMobs[tonumber(e36, 36)] = { min = tonumber(mn), max = tonumber(mx), fam = tonumber(fam), type = tonumber(typ), name = name }
    end
end

-- Se carga en cada sesión, por tandas, con la misma conversión de coordenadas que la base clásica de nodos
function ns.LoadSkinSeed(done)
    local seed, zones = ns.SKIN_SEED, ns.CLASSIC_SEED
    if not (seed and zones and ns.ClassicZone) or ns.skinState ~= "no" then return end
    ns.skinState = "cargando"
    ParseMobs(seed)
    local it = seed.spots:gmatch("([^,;]+),(%d),([^,;]+),([^,;]+),(%d+),(%d+)")
    local count, bad = 0, 0
    local function One(e36, c, x36, y36, n, r)
        local e = tonumber(e36, 36)
        if not ns.skinMobs[e] then return end
        local map, x, y = ns.ClassicZone(zones, tonumber(c), tonumber(x36, 36) - 20000, tonumber(y36, 36) - 20000)
        if not map then return end
        local list = ns.skinSpots[map]
        if not list then list = {}; ns.skinSpots[map] = list end
        list[#list + 1] = { e = e, x = math.floor(x * 10000 + 0.5), y = math.floor(y * 10000 + 0.5), n = tonumber(n), r = tonumber(r) }
        count = count + 1
    end
    local function Step()
        local k = 0
        for e36, c, x36, y36, n, r in it do
            local ok, err = pcall(One, e36, c, x36, y36, n, r)
            if not ok then
                bad = bad + 1
                if bad <= 3 then ns.Log("desuello", err) end
            end
            k = k + 1
            if k >= 600 then ns.After(0.05, Step); return end
        end
        ns.skinState = "cargado"
        ns.skinCount = count
        ns.RequestMapRedraw()
        ns.RequestRefresh(0.2)
        if done then done(count) end
    end
    Step()
end

---------------------------------------------------------------------------
-- Qué bichos te convienen
---------------------------------------------------------------------------
-- Nivel máximo de bicho que puedes despellejar con tu habilidad
local function MaxMobLevel(s)
    local lmax = 1
    for L = 1, 63 do if ns.SkinSkillFor(L) <= s then lmax = L end end
    return lmax
end

-- Rango de niveles de bicho del plan: { lo, hi, lmax, s }. nil si no tienes Desuello.
--   seguro:      bichos que puedes despellejar y no pasan de tu nivel (+1)
--   maximizado:  los de más nivel que tu Desuello permite, aunque sean de más nivel que tú
function ns.SkinRange()
    local p = ns.profs and ns.profs[ns.SKIN_LINE]
    if not p then return nil end
    local s = p.rank
    local level = UnitLevel("player") or 1
    local lmax = MaxMobLevel(s)
    local hi = lmax
    if ns.ZoneMode() == "seguro" then hi = math.min(lmax, level + 1) end
    hi = math.max(1, hi)
    local lo = math.max(1, hi - 4)
    return { lo = lo, hi = hi, lmax = lmax, s = s, level = level }
end

-- ¿Sirve este bicho para el plan? (su rango de nivel toca el del plan y lo puedes despellejar)
function ns.SkinMobFits(e, R)
    local m = ns.skinMobs[e]
    if not (m and R) then return false end
    if ns.SkinSkillFor(m.min) > R.s then return false end
    return m.max >= R.lo and m.min <= R.hi
end

-- Lo que vale un sitio para el plan: subir = puntos (bichos naranja/amarillos); oro = cuero (nivel y cantidad)
local function SpotValue(sp, R, gold)
    local m = ns.skinMobs[sp.e]
    local lvl = math.min(m.max, R.hi)
    if gold then return sp.n * (1 + lvl / 10) end
    return sp.n * math.max(0.15, ns.Chance(ns.SkinSkillFor(lvl), R.s))
end

-- Zonas ordenadas por lo que valen sus bichos para el plan
function ns.SkinZones(R, gold)
    local out = {}
    local sideOf, zoneOf = {}, {}
    for _, z in ipairs(ns.ZONES) do sideOf[z.map] = z.side; zoneOf[z.map] = z end
    -- modo seguro: las zonas con partes de mucho más nivel que tú van al final, aunque tus bichos sean de tu nivel
    local safeMode = ns.ZoneMode() == "seguro"
    for map, list in pairs(ns.skinSpots) do
        if ns.SideOK(sideOf[map] or "C") then
            local val, best, mobs = 0, nil, {}
            for _, sp in ipairs(list) do
                if ns.SkinMobFits(sp.e, R) then
                    local v = SpotValue(sp, R, gold)
                    val = val + v
                    mobs[sp.e] = (mobs[sp.e] or 0) + sp.n
                    if not best or v > best.v then best = { sp = sp, v = v } end
                end
            end
            if val > 0 then
                local top = {}
                for e, n in pairs(mobs) do top[#top + 1] = { e = e, n = n } end
                table.sort(top, function(a, b) return a.n > b.n end)
                local unsafe = safeMode and ns.ZoneSafe and zoneOf[map] and not ns.ZoneSafe(zoneOf[map], R.level) or false
                out[#out + 1] = { map = map, val = val, best = best.sp, mobs = top, unsafe = unsafe }
            end
        end
    end
    table.sort(out, function(a, b)
        if a.unsafe ~= b.unsafe then return not a.unsafe end
        return a.val > b.val
    end)
    return out
end

-- Para el dibujo: los sitios de este mapa que se enseñan
function ns.SkinSpotsFor(map)
    if not (ns.char and ns.SettingOn("showSkin")) then return nil end
    local R = ns.SkinRange()
    if not R then return nil end
    local list = ns.skinSpots[map]
    if not list then return nil end
    local all = ns.SettingOn("skinAll")
    local out = {}
    for _, sp in ipairs(list) do
        local m = ns.skinMobs[sp.e]
        if all and m and ns.SkinSkillFor(m.min) <= R.s then
            out[#out + 1] = sp
        elseif ns.SkinMobFits(sp.e, R) then
            out[#out + 1] = sp
        end
    end
    return out, R
end

-- Líneas del cuadro al pasar el ratón por un sitio de desuello
function ns.AddSkinLines(tt, sp, first)
    local m = ns.skinMobs[sp.e]
    if not m then return end
    if not first then tt:AddLine(" ") end
    tt:AddLine("|T" .. ns.SKIN_ICON .. ":16|t " .. ns.SkinMobName(sp.e), 1, 0.82, 0)
    local lv = m.min == m.max and tostring(m.min) or (m.min .. "-" .. m.max)
    tt:AddLine((ns.L("Nivel %s · unos %d por aquí")):format(lv, sp.n), 1, 1, 1)
    local need = ns.SkinSkillFor(m.max)
    local p = ns.profs and ns.profs[ns.SKIN_LINE]
    local txt = (ns.L("Requiere %s %d")):format(ns.ProfName(ns.SKIN_LINE), need)
    if p then
        txt = txt .. " " .. (ns.L("(tienes %d)")):format(p.rank)
        if p.rank >= need then tt:AddLine(txt, 0.4, 1, 0.4) else tt:AddLine(txt, 1, 0.35, 0.35) end
    else
        tt:AddLine(txt, 0.65, 0.65, 0.65)
    end
    local level = UnitLevel("player") or 1
    if m.max > level + 2 then
        tt:AddLine((ns.L("Ojo: son de más nivel que tú (%d).")):format(level), 1, 0.45, 0.2)
    end
    tt:AddLine(ns.L("Sitio de la base clásica: en Forever puede variar un poco."), 0.6, 0.6, 0.6, true)
end
