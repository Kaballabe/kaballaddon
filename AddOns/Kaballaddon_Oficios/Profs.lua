-- Plan de Oficios: qué profesiones tienes y qué recetas sabes.
-- Todo sale del propio juego: tu hoja de habilidades, la ventana de cada profesión
-- (recetas, color y materiales) y la del instructor (lo que te puede enseñar).
local ADDON, ns = ...

ns.profs = {} -- [skillLine] = { rank, max, name }

local function Fold(s)
    if ns.Fold then return ns.Fold(s) end
    return tostring(s):lower()
end

local function SpellName(id)
    local n
    if C_Spell and C_Spell.GetSpellName then
        local ok, v = pcall(C_Spell.GetSpellName, id)
        if ok then n = v end
    end
    if not n and GetSpellInfo then
        local ok, v = pcall(GetSpellInfo, id)
        if ok then n = v end
    end
    if type(n) == "string" and n ~= "" and not ns.IsSecret(n) then return n end
    return nil
end

-- Nombres sin tildes ni mayúsculas, más los que da tu juego a los hechizos de cada profesión.
-- Si un nombre no aparece, se rehace (como mucho cada 5 s) por si los hechizos no estaban cargados.
local folded, foldedAt = nil, -1e9
local function Folded(force)
    if folded and not force then return folded end
    folded, foldedAt = {}, GetTime and GetTime() or 0
    for name, line in pairs(ns.PROF_NAMES) do folded[Fold(name)] = line end
    for line, id in pairs(ns.PROF_SPELLS or {}) do
        local n = SpellName(id)
        if n and not folded[Fold(n)] then folded[Fold(n)] = line end
    end
    return folded
end

local function LineFromName(name)
    if type(name) ~= "string" or ns.IsSecret(name) or name == "" then return nil end
    local line = ns.PROF_NAMES[name:lower()] or Folded()[Fold(name)]
    if not line and (GetTime and GetTime() or 0) - foldedAt > 5 then line = Folded(true)[Fold(name)] end
    if not line then
        -- el nombre con el que el juego te dio la profesión en tu hoja de habilidades
        local want = Fold(name)
        for l, p in pairs(ns.profs or {}) do
            if type(p.name) == "string" and not ns.IsSecret(p.name) and Fold(p.name) == want then line = l; break end
        end
    end
    return line
end

-- El hechizo que abre la ventana de una profesión, con el nombre que le da tu juego
function ns.ProfSpellName(line)
    local id = ns.PROF_SPELLS and ns.PROF_SPELLS[line]
    return id and SpellName(id) or nil
end

-- Se abrió una ventana de profesión que no sé de cuál es: avisar una vez y apuntarlo
local unknownSaid = {}
local function Unknown(...)
    local names = {}
    for i = 1, select("#", ...) do
        local v = select(i, ...)
        if v ~= nil and v ~= "" and v ~= 0 and not ns.IsSecret(v) then names[#names + 1] = tostring(v) end
    end
    local key = table.concat(names, "/")
    -- sin nombre (la ventana aún no ha cargado): no hay nada que apuntar
    if not key:find("%a") or unknownSaid[key] then return end
    unknownSaid[key] = true
    ns.unknownProf = key
    ns.Log("profesión desconocida", key)
    ns.Print((ns.L("no reconozco la profesión de esta ventana (%s). Dile a Seladrin lo que pone en /oficios informe.")):format(key))
end
ns.LineFromName = LineFromName

function ns.ScanProfessions()
    local found = {}
    if GetProfessions and GetProfessionInfo then
        local ok, a, b, c, d, e, f = pcall(GetProfessions)
        if ok then
            for _, idx in ipairs({ a or false, b or false, c or false, d or false, e or false, f or false }) do
                if idx then
                    local ok2, name, _, rank, max, _, _, line = pcall(GetProfessionInfo, idx)
                    line = (ok2 and ns.PROFS[line or 0] and line) or (ok2 and LineFromName(name))
                    if line then found[line] = { rank = rank or 0, max = max or 0, name = name } end
                end
            end
        end
    end
    if not next(found) and GetNumSkillLines and GetSkillLineInfo then
        for i = 1, GetNumSkillLines() do
            local ok, name, header, _, rank, _, _, max = pcall(GetSkillLineInfo, i)
            local line = ok and not header and LineFromName(name)
            if line then found[line] = { rank = rank or 0, max = max or 0, name = name } end
        end
    end
    -- avisa cuando sube un punto o cambia el tope
    for line, p in pairs(found) do
        local old = ns.profs[line]
        if old and p.max > old.max then
            ns.Print((ns.L("%s: ya puedes subir hasta %d.")):format(p.name or ns.ProfName(line), p.max))
        end
    end
    ns.profs = found
    ns.RequestRefresh()
    if ns.CheckCaps then ns.After(1, ns.CheckCaps) end
    return found
end

function ns.ProfName(line)
    local p = ns.profs[line]
    return (p and p.name) or (ns.PROFS[line] and ns.Loc(ns.PROFS[line])) or "?"
end

-- El siguiente rango: { index, max, name, level } (nil si ya tienes el último)
function ns.NextRank(line)
    local p = ns.profs[line]
    if not p or p.max >= 300 or p.max == 0 then return nil end
    for i, r in ipairs(ns.RANKS) do
        if r.max > p.max then return { index = i, max = r.max, rank = r, level = r.level } end
    end
    return nil
end

-- El rango que toca entrenar: nil si no hace falta todavía.
-- Devuelve texto, si estás en el tope y una segunda línea con el instructor más cercano.
function ns.RankHint(line)
    local p = ns.profs[line]
    local nr = ns.NextRank(line)
    if not (p and nr) or p.rank < p.max - 25 then return nil end
    local level = UnitLevel("player") or 1
    local txt = (ns.L("Entrena %s (%d) con el instructor")):format(ns.Loc(nr.rank), nr.max)
    if level < nr.level then txt = txt .. (ns.L(" en cuanto seas nivel %d")):format(nr.level) end
    local need = ns.RankSkillNeeded(line, nr.index)
    if need and p.rank < need then
        txt = (ns.L("Llega a %d para la misión de %s (%d)")):format(need, ns.Loc(nr.rank), nr.max)
    end
    if p.rank >= p.max then txt = ns.L("¡Estás en el tope! ") .. txt end
    local where
    local pt, any = ns.TrainerPoint(line, nr.index)
    local spt, stext = nil, nil
    if not pt then spt, stext = ns.RankSourcePoint(line, nr.index) end
    if pt then
        where = (ns.L("Instructor más cercano: %s, %s (%s). Clic: flecha.")):format(pt.npcName or pt.name, ns.PlaceText(pt), ns.DistanceText(pt))
    elseif spt then
        where = stext .. " " .. ns.L("Clic: flecha.")
    elseif any then
        where = ns.L("Este rango no lo enseña un instructor normal: se aprende con un libro o una misión.")
    end
    return txt, p.rank >= p.max, where
end

-- Rangos que no enseña un instructor normal (Pesca, Cocina y Primeros auxilios): Experto sale de un libro
-- que vende un vendedor y Artesano de una misión. Puntos del vendedor / de quien da la misión.
-- e = id del PNJ; manda la posición de aquí (la de los datos de recetas, solo si aquí no hay).
ns.RANK_SOURCES = {
    [356] = {   -- Pesca
        [3] = { kind = "book", item = 16083, en = "Expert Fishing - The Bass and You", npcs = {
            { e = 2626, n = "Old Man Heming", f = "C", map = 1434, x = 27.6, y = 77.4 } } },
        [4] = { kind = "quest", skill = 225, npcs = {
            { e = 12919, n = "Nat Pagle", f = "C", map = 1445, x = 58.6, y = 60.0 } } },
    },
    [185] = {   -- Cocina
        [3] = { kind = "book", item = 16072, en = "Expert Cookbook", npcs = {
            { n = "Shandrina", f = "A", map = 1440, x = 50.2, y = 67.2, wanders = true },
            { e = 12033, n = "Wulan", f = "H", map = 1443, x = 26.2, y = 69.6 } } },
        [4] = { kind = "quest", skill = 225, npcs = {
            { e = 8125, n = "Dirge Quikcleave", f = "C", map = 1446, x = 52.6, y = 28.1 } } },
    },
    [129] = {   -- Primeros auxilios
        [3] = { kind = "book", item = 16084, en = "Expert First Aid - Under Wraps", npcs = {
            { e = 2805, n = "Deneb Walker", f = "A", map = 1417, x = 26.8, y = 58.6 },
            { e = 13476, n = "Balai Lok'Wein", f = "H", map = 1445, x = 36.5, y = 30.4 } } },
        [4] = { kind = "quest", skill = 225, npcs = {
            { e = 12939, n = "Doctor Gustaf VanHowzen", f = "A", map = 1445, x = 67.8, y = 49.0 },
            { e = 12920, n = "Doctor Gregory Victor", f = "H", map = 1417, x = 73.4, y = 36.9 } } },
    },
}

-- Dónde se consigue un rango que no enseña el instructor: pt (para la flecha) y el texto, o nil.
function ns.RankSourcePoint(line, rank)
    local src = ns.RANK_SOURCES[line] and ns.RANK_SOURCES[line][rank]
    if not src then return nil end
    local d = ns.CraftData and ns.CraftData() or { npcs = {} }
    local best, bestScore, bestNpc
    for _, s in ipairs(src.npcs) do
        if ns.SideOK(s.f) then
            -- manda la posición escrita aquí (revisada a mano); la de la base de PNJ solo si falta
            local pt
            if s.map and s.x then
                pt = { map = s.map, x = s.x, y = s.y }
            else
                local npc = s.e and d.npcs[s.e]
                pt = npc and ns.NpcPoint and ns.NpcPoint(npc) or nil
            end
            if pt then
                pt.name = s.n
                local score = ns.Distance(pt) or 2e7
                if not bestScore or score < bestScore then best, bestScore, bestNpc = pt, score, s end
            end
        end
    end
    if not best then return nil end
    local text
    if src.kind == "book" then
        local book = ns.ItemName(src.item, src.en)
        best.name = (ns.L("%s (vende %s)")):format(bestNpc.n, book)
        text = (ns.L("Se aprende con el libro |cffffd100%s|r: lo vende %s, %s, %s.")):format(book, bestNpc.n, ns.PlaceText(best), ns.DistanceText(best))
        if bestNpc.wanders then text = text .. " " .. ns.L("Va caminando por la zona: búscalo cerca.") end
    else
        best.name = (ns.L("%s (misión de %s)")):format(bestNpc.n, ns.ProfName(line))
        text = (ns.L("Se aprende con una misión: la da %s, %s, %s.")):format(bestNpc.n, ns.PlaceText(best), ns.DistanceText(best))
    end
    best.npcName = bestNpc.n
    return best, text
end

-- Habilidad que pide cada rango: con el instructor y los libros, la del rango de antes; las misiones
-- de Artesano de Pesca, Cocina y Primeros auxilios piden 225.
local RANK_SKILL = { 1, 50, 125, 200 }

-- La lupa de la tarjeta: el siguiente rango de la profesión, quién lo enseña, cuánto cuesta y qué pide.
-- Devuelve { head, lines = { ... }, pt } (pt para la flecha; nil si no se sabe dónde).
function ns.NextRankInfo(line)
    local p = ns.profs[line]
    local name = ns.ProfName(line)
    if not p then return nil end
    local nr = ns.NextRank(line)
    if not nr then
        return { head = name, lines = { ns.L("Ya tienes el rango más alto: no hace falta entrenar más.") } }
    end
    local info = { head = (ns.L("%s: siguiente rango %s (hasta %d)")):format(name, ns.Loc(nr.rank), nr.max), lines = {} }
    local L = info.lines
    if ns.TrainReady(line) then L[#L + 1] = "|cff40ff40" .. ns.L("¡Ya puedes entrenarlo!") .. "|r" end
    local function Req(ok, text) L[#L + 1] = (ok and "|cff40ff40" or "|cffff5050") .. text .. "|r" end

    -- quién lo enseña
    local src = ns.RANK_SOURCES[line] and ns.RANK_SOURCES[line][nr.index]
    local pt, any = ns.TrainerPoint(line, nr.index)
    local stext
    if not pt then pt, stext = ns.RankSourcePoint(line, nr.index) end
    if stext then
        L[#L + 1] = stext
    elseif pt then
        L[#L + 1] = (ns.L("Instructor: |cffffd100%s|r, %s, %s.")):format(pt.npcName or pt.name, ns.PlaceText(pt), ns.DistanceText(pt))
    elseif any then
        L[#L + 1] = ns.L("Este rango no lo enseña un instructor normal: se aprende con un libro o una misión.")
    else
        L[#L + 1] = ns.L("No conozco ningún instructor de tu bando para este rango: pregunta a un guardia.")
    end
    info.pt = pt

    -- coste
    local cost = ns.RankCost and ns.RankCost(line, nr.index)
    if cost then
        L[#L + 1] = (ns.L("Coste: %s")):format(ns.Money(cost))
    elseif src and src.kind == "book" then
        L[#L + 1] = ns.L("Coste: lo que pida el vendedor por el libro.")
    elseif src and src.kind == "quest" then
        L[#L + 1] = ns.L("Coste: gratis (es una misión).")
    else
        L[#L + 1] = ns.L("Coste: no lo sé todavía.")
    end

    -- requisitos
    L[#L + 1] = ns.L("Requisitos:")
    local level = UnitLevel("player") or 1
    Req(level >= nr.level, (ns.L("  Nivel %d (eres %d)")):format(nr.level, level))
    local skill = (src and src.skill) or RANK_SKILL[nr.index] or 1
    Req(p.rank >= skill, (ns.L("  %s %d (tienes %d)")):format(name, skill, p.rank))
    if src and src.kind == "book" then
        L[#L + 1] = "  " .. (ns.L("Comprar el libro %s")):format(ns.ItemName(src.item, src.en))
    elseif src and src.kind == "quest" then
        L[#L + 1] = "  " .. ns.L("Hacer la misión (te pedirá materiales)")
        if p.rank < skill then
            L[#L + 1] = "|cffffa040" .. (ns.L("Hasta que no tengas %d no te ofrecerá la misión.")):format(skill) .. "|r"
        end
    end
    return info
end

-- Clic en la lupa: flecha, mapa abierto donde está y el resumen en el chat
function ns.LocateNextRank(line)
    local info = ns.NextRankInfo(line)
    if not info then return end
    ns.Print("|cffffd100" .. info.head .. "|r")
    for _, l in ipairs(info.lines) do ns.Print(l) end
    if info.pt then ns.ShowOnMap(info.pt, true) end
end

-- ¿Conviene ir ya al instructor? Te falta poco para el tope (o estás en él) y tienes el nivel.
-- Es lo que enciende la flecha verde del libro de la tarjeta.
-- Los rangos que se aprenden con una misión (Artesano de Pesca, Cocina y Primeros auxilios) piden además la
-- habilidad de la misión (225): con 224 Dirge Quikcleave aún no te la ofrece.
function ns.RankSkillNeeded(line, index)
    local src = ns.RANK_SOURCES[line] and ns.RANK_SOURCES[line][index]
    return src and src.skill or nil
end
function ns.TrainReady(line)
    local p = ns.profs[line]
    local nr = ns.NextRank(line)
    if not (p and nr) or p.rank < p.max - 25 then return false end
    local need = ns.RankSkillNeeded(line, nr.index)
    if need and p.rank < need then return false end
    return (UnitLevel("player") or 1) >= nr.level
end

-- Aviso al llegar al tope: una ventana con el instructor más cercano y el botón de marcarlo en el mapa.
-- Sale una vez por sesión y profesión (la línea del recuadro sigue en rojo mientras tanto).
ns.capAlerted = {}
function ns.CheckCaps()
    if not ns.char then return end
    for line, p in pairs(ns.profs) do
        local key = line .. ":" .. p.max
        if p.max > 0 and p.rank >= p.max and ns.NextRank(line) and not ns.capAlerted[key] then
            ns.capAlerted[key] = true
            ns.Safe("aviso de tope", ns.CapAlert, line)
        end
    end
end

function ns.CapAlert(line)
    local p = ns.profs[line]
    local nr = ns.NextRank(line)
    if not (p and nr) then return end
    local name = ns.ProfName(line)
    local level = UnitLevel("player") or 1
    local head = (ns.L("¡%s al tope (%d/%d)!")):format(name, p.rank, p.max)
    local body = (ns.L("Ya no ganas puntos: entrena %s (hasta %d)")):format(ns.Loc(nr.rank), nr.max)
    local cost = ns.RankCost and ns.RankCost(line, nr.index)
    if cost then body = body .. (ns.L(" por %s")):format(ns.Money(cost)) end
    body = body .. "."
    if level < nr.level then body = body .. " " .. (ns.L("Pide nivel %d (eres %d).")):format(nr.level, level) end
    local pt, any = ns.TrainerPoint(line, nr.index)
    local stext
    if not pt then pt, stext = ns.RankSourcePoint(line, nr.index) end
    if stext then
        body = body .. "\n" .. ns.L("Este rango no lo enseña un instructor normal.") .. " " .. stext
    elseif pt then
        body = body .. "\n" .. (ns.L("Instructor más cercano: |cffffd100%s|r, %s, %s.")):format(pt.npcName or pt.name, ns.PlaceText(pt), ns.DistanceText(pt))
    elseif any then
        body = body .. "\n" .. ns.L("Este rango no lo enseña un instructor normal: se aprende con un libro o una misión.")
    else
        body = body .. "\n" .. ns.L("No conozco ningún instructor de tu bando para este rango: pregunta a un guardia.")
    end
    ns.Print("|cffff4040" .. head .. "|r " .. body:gsub("\n", " "))
    if RaidNotice_AddMessage and RaidWarningFrame and ChatTypeInfo and ChatTypeInfo.RAID_WARNING then
        pcall(RaidNotice_AddMessage, RaidWarningFrame, head, ChatTypeInfo.RAID_WARNING)
    end
    if PlaySound and SOUNDKIT and SOUNDKIT.RAID_WARNING then pcall(PlaySound, SOUNDKIT.RAID_WARNING) end
    if ns.ShowCapWindow then ns.ShowCapWindow(head, body, pt) end
end

---------------------------------------------------------------------------
-- Ventana de recetas
---------------------------------------------------------------------------
local POINTS = { optimal = 1, medium = 0.7, easy = 0.25, trivial = 0, difficult = 1 }
ns.COLOR_POINTS = POINTS
ns.COLOR_NAME = { optimal = "naranja", medium = "amarilla", easy = "verde", trivial = "gris", difficult = "naranja" }
ns.COLOR_CODE = { optimal = "ff8040", medium = "ffff00", easy = "40c040", trivial = "808080", difficult = "ff8040" }

local function ReadReagents(numFn, infoFn, linkFn, i)
    local list = {}
    local okN, n = pcall(numFn, i)
    for j = 1, (okN and n or 0) do
        local ok, rname, _, count, have = pcall(infoFn, i, j)
        local okL, link = pcall(linkFn, i, j)
        local id = okL and ns.ItemIDFromLink(link)
        if ok and id then list[#list + 1] = { id = id, n = count or 1, name = rname } end
    end
    return list
end

local function Store(line, rank, name, kind, product, made, reagents, index, recipeID)
    local book = ns.char.recipes[line] or {}
    ns.char.recipes[line] = book
    local r = book[name] or {}
    book[name] = r
    r.c, r.at, r.p, r.m, r.r, r.i = kind, rank, product, made, reagents, index
    r.id = recipeID
    -- cuándo la vimos de cada color: sirve para saber cuánto le queda
    r.seen = r.seen or {}
    if not r.seen[kind] or rank < r.seen[kind] then r.seen[kind] = rank end
end

local function ReadTradeSkill()
    if not (GetTradeSkillLine and GetNumTradeSkills and GetTradeSkillInfo) then return end
    local ok, lname, rank = pcall(GetTradeSkillLine)
    local line = ok and LineFromName(lname)
    if not line then
        if ok and type(lname) == "string" and lname ~= "" and lname ~= "UNKNOWN" then Unknown(lname) end
        return
    end
    local n = GetNumTradeSkills() or 0
    local seen = 0
    for i = 1, n do
        local ok2, name, kind = pcall(GetTradeSkillInfo, i)
        if ok2 and name and kind and kind ~= "header" and kind ~= "subheader" then
            local okL, link = pcall(GetTradeSkillItemLink, i)
            local product = okL and ns.ItemIDFromLink(link)
            local made = 1
            if GetTradeSkillNumMade then
                local okM, a, b = pcall(GetTradeSkillNumMade, i)
                if okM and a then made = ((a or 1) + (b or a or 1)) / 2 end
            end
            local reagents = ReadReagents(GetTradeSkillNumReagents, GetTradeSkillReagentInfo,
                GetTradeSkillReagentItemLink, i)
            Store(line, rank or 0, name, kind, product, made, reagents, i)
            seen = seen + 1
        end
    end
    if seen > 0 then
        ns.char.recipesAt = ns.char.recipesAt or {}
        ns.char.recipesAt[line] = time()
        if ns.GearCraftsChanged then ns.GearCraftsChanged() end
        ns.RequestRefresh()
    end
    return line
end

-- Ventana de profesiones moderna (la de WoW Forever): C_TradeSkillUI
local DIFF = { [0] = "optimal", [1] = "medium", [2] = "easy", [3] = "trivial" }
ns.recipesRead = {}   -- [línea] = cuántas recetas se leyeron en esta sesión (para avisar una vez)
local function ReadModern()
    local T = C_TradeSkillUI
    if not (T and T.GetAllRecipeIDs and T.GetRecipeInfo) then return end
    -- la ventana de otro (enlace de profesión, hermandad): no es tuya
    if (T.IsTradeSkillLinked and T.IsTradeSkillLinked()) or (T.IsTradeSkillGuild and T.IsTradeSkillGuild()) then return end
    local base = T.GetBaseProfessionInfo and T.GetBaseProfessionInfo()
    if not base then return end
    local line = (ns.PROFS[base.professionID or 0] and base.professionID) or LineFromName(base.professionName)
        or LineFromName(base.parentProfessionName)
        or (ns.PROFS[base.parentProfessionID or 0] and base.parentProfessionID)
    if not line then
        if base.professionName or base.professionID then
            Unknown(base.professionName, base.parentProfessionName, base.professionID, base.parentProfessionID)
        end
        return
    end
    local ids = T.GetAllRecipeIDs() or {}
    -- justo al cambiar de profesión la lista puede ser aún la de antes: se mira y se reintenta
    if T.GetProfessionInfoByRecipeID and ids[1] then
        local ok, pinfo = pcall(T.GetProfessionInfoByRecipeID, ids[1])
        if ok and pinfo then
            local l2 = (ns.PROFS[pinfo.professionID or 0] and pinfo.professionID) or LineFromName(pinfo.professionName)
                or LineFromName(pinfo.parentProfessionName)
            if l2 and l2 ~= line then return "retry" end
        end
    end
    local rank = (base.skillLevel and base.skillLevel > 0 and base.skillLevel) or (ns.profs[line] and ns.profs[line].rank) or 0
    local seen = 0
    for _, id in ipairs(ids) do
        local ok, info = pcall(T.GetRecipeInfo, id)
        if ok and info and info.learned and info.name and not info.isDummyRecipe then
            local kind = DIFF[info.relativeDifficulty] or "trivial"
            local product, made, reagents = nil, 1, {}
            local okS, sch = pcall(T.GetRecipeSchematic or function() end, id, false)
            if okS and sch then
                product = sch.outputItemID
                if sch.quantityMin and sch.quantityMin > 0 then
                    made = (sch.quantityMin + (sch.quantityMax or sch.quantityMin)) / 2
                end
                for _, slot in ipairs(sch.reagentSlotSchematics or {}) do
                    local basic = not (Enum and Enum.CraftingReagentType) or slot.reagentType == nil
                        or slot.reagentType == Enum.CraftingReagentType.Basic
                    local rg = slot.reagents and slot.reagents[1]
                    if basic and rg and rg.itemID then
                        reagents[#reagents + 1] = { id = rg.itemID, n = slot.quantityRequired or 1 }
                    end
                end
            end
            Store(line, rank, info.name, kind, product, made, reagents, id, id)
            seen = seen + 1
        end
    end
    if seen == 0 then return "retry" end
    ns.char.recipesAt = ns.char.recipesAt or {}
    ns.char.recipesAt[line] = time()
    if ns.GearCraftsChanged then ns.GearCraftsChanged() end
    if ns.recipesRead[line] ~= seen then
        ns.recipesRead[line] = seen
        ns.Print((ns.L("leídas %d recetas de %s: ya puedo aconsejarte con ellas.")):format(seen, ns.ProfName(line)))
    end
    ns.RequestRefresh()
    return line
end

local function ReadCraft()
    if not (GetCraftDisplaySkillLine and GetNumCrafts and GetCraftInfo) then return end
    local ok, lname, rank = pcall(GetCraftDisplaySkillLine)
    local line = ok and LineFromName(lname)
    if not line then return end
    for i = 1, (GetNumCrafts() or 0) do
        local ok2, name, _, kind = pcall(GetCraftInfo, i)
        if ok2 and name and kind and kind ~= "header" then
            local reagents = ReadReagents(GetCraftNumReagents, GetCraftReagentInfo, GetCraftReagentItemLink, i)
            Store(line, rank or 0, name, kind, nil, 1, reagents, i)
        end
    end
    ns.RequestRefresh()
    return line
end

-- Lo que se pidió desde el recuadro: seleccionar esa receta al abrirse la ventana.
-- La ventana de profesiones de Forever (la moderna, ProfessionsFrame) termina de prepararse después de
-- abrirse y vuelve a poner la receta que tenía: por eso se elige, se comprueba y se repite unos segundos.
ns.pendingSelect = nil

-- receta elegida ahora en la ventana moderna (su número)
local function ModernSelected()
    local page = ProfessionsFrame and ProfessionsFrame.CraftingPage
    local form = page and page.SchematicForm
    if form and form.GetRecipeInfo then
        local ok, info = pcall(form.GetRecipeInfo, form)
        if ok and type(info) == "table" and info.recipeID then return info.recipeID end
    end
    if C_TradeSkillUI and C_TradeSkillUI.GetSelectedRecipeID then
        local ok, id = pcall(C_TradeSkillUI.GetSelectedRecipeID)
        if ok then return id end
    end
end

-- Se pide con C_TradeSkillUI.OpenRecipe: el juego la elige y baja la lista él mismo. Elegirla llamando a las
-- funciones de su ventana la marcaría como "del addon", y el juego bloquea lo que venga después (fabricar o
-- usar objetos de las bolsas). Eso queda solo para un cliente que no tenga OpenRecipe.
local function SelectModern(id)
    local T = C_TradeSkillUI
    if ModernSelected() == id then return true end
    if T.OpenRecipe then
        pcall(T.OpenRecipe, id)
        return ModernSelected() == id
    end
    local page = ProfessionsFrame and ProfessionsFrame.CraftingPage
    local ok, info = pcall(T.GetRecipeInfo, id)
    info = ok and info or nil
    -- la lista de recetas: la elige y baja hasta ella
    local list = page and page.RecipeList
    if info and list and list.SelectRecipe then pcall(list.SelectRecipe, list, info, true) end
    if ModernSelected() == id then return true end
    if info and page and page.SelectRecipe then pcall(page.SelectRecipe, page, info) end
    return ModernSelected() == id
end

-- ventana clásica de profesiones (TradeSkillFrame): elegirla y bajar la lista hasta ella
local function SelectClassic(name)
    if not (GetNumTradeSkills and GetTradeSkillInfo) then return end
    for i = 1, GetNumTradeSkills() do
        local ok, rname = pcall(GetTradeSkillInfo, i)
        if ok and rname == name then
            if SelectTradeSkill then pcall(SelectTradeSkill, i) end
            if TradeSkillFrame_SetSelection then pcall(TradeSkillFrame_SetSelection, i) end
            local sf = TradeSkillListScrollFrame
            if sf and FauxScrollFrame_SetOffset and TRADE_SKILL_HEIGHT then
                local shown = TRADE_SKILLS_DISPLAYED or 8
                local offset = math.max(0, math.min(i - 1, GetNumTradeSkills() - shown))
                pcall(FauxScrollFrame_SetOffset, sf, offset)
                local bar = sf.ScrollBar or _G[(sf:GetName() or "") .. "ScrollBar"]
                if bar then pcall(bar.SetValue, bar, offset * TRADE_SKILL_HEIGHT) end
            end
            if TradeSkillFrame_Update then pcall(TradeSkillFrame_Update) end
            return true
        end
    end
end

-- ventana de Encantamiento (CraftFrame)
local function SelectCraftWindow(name)
    if not (GetNumCrafts and GetCraftInfo) then return end
    for i = 1, GetNumCrafts() do
        local ok, rname = pcall(GetCraftInfo, i)
        if ok and rname == name then
            if SelectCraft then pcall(SelectCraft, i) end
            if CraftFrame_SetSelection then pcall(CraftFrame_SetSelection, i) end
            local sf = CraftListScrollFrame
            if sf and FauxScrollFrame_SetOffset and CRAFT_SKILL_HEIGHT then
                local shown = CRAFTS_DISPLAYED or 8
                local offset = math.max(0, math.min(i - 1, GetNumCrafts() - shown))
                pcall(FauxScrollFrame_SetOffset, sf, offset)
                local bar = sf.ScrollBar or _G[(sf:GetName() or "") .. "ScrollBar"]
                if bar then pcall(bar.SetValue, bar, offset * CRAFT_SKILL_HEIGHT) end
            end
            if CraftFrame_Update then pcall(CraftFrame_Update) end
            return true
        end
    end
end

local function SelectPending(line)
    local want = ns.pendingSelect
    if not want or want.line ~= line then return end
    ns.pendingSelect = nil
    local book = ns.char.recipes[line]
    local r = book and book[want.name]
    local id = r and r.id
    local tries = 0
    local function Try()
        tries = tries + 1
        local modern = id and C_TradeSkillUI and C_TradeSkillUI.GetRecipeInfo and ProfessionsFrame and ProfessionsFrame:IsShown()
        if modern then
            -- elegida y comprobada; se repite un poco por si la ventana la cambia al terminar de abrirse
            local ok = SelectModern(id)
            if tries < 6 and (not ok or tries < 3) then ns.After(0.35, Try) end
            return
        end
        if (CraftFrame and CraftFrame:IsShown() and SelectCraftWindow(want.name)) or SelectClassic(want.name) then
            if tries < 2 then ns.After(0.3, Try) end
            return
        end
        if tries < 6 then ns.After(0.35, Try) end   -- la lista aún no está: otra vez en un momento
    end
    Try()
end
ns.SelectPending = SelectPending

-- Profesión que está abierta ahora mismo en su ventana (o nil)
function ns.OpenLine()
    local T = C_TradeSkillUI
    if ProfessionsFrame and ProfessionsFrame:IsShown() and T and T.GetBaseProfessionInfo then
        local ok, base = pcall(T.GetBaseProfessionInfo)
        if ok and base then
            return (ns.PROFS[base.professionID or 0] and base.professionID) or LineFromName(base.professionName)
                or LineFromName(base.parentProfessionName)
        end
    end
    if TradeSkillFrame and TradeSkillFrame:IsShown() and GetTradeSkillLine then
        local ok, lname = pcall(GetTradeSkillLine)
        if ok then return LineFromName(lname) end
    end
    if CraftFrame and CraftFrame:IsShown() and GetCraftDisplaySkillLine then
        local ok, lname = pcall(GetCraftDisplaySkillLine)
        if ok then return LineFromName(lname) end
    end
end

-- Botón de «abrir la profesión» (fila del recuadro o tarjeta): si esa profesión ya está abierta, el clic
-- no lanza el hechizo (lo cerraría) y solo elige la receta. Se pone en PreClick y se deshace en PostClick.
function ns.HookOpenSelect(b)
    b:SetScript("PreClick", function(self, button, down)
        if down or button ~= "LeftButton" or InCombatLockdown() then return end
        local e = self.entry
        if not (e and e.action == "open" and e.select and ns.OpenLine() == e.line) then return end
        self.kbKeepType = self:GetAttribute("type1") or false
        self:SetAttribute("type1", nil)
        ns.pendingSelect = e.select
        ns.Safe("elegir receta", SelectPending, e.line)
    end)
    b:SetScript("PostClick", function(self)
        if self.kbKeepType == nil or InCombatLockdown() then return end
        self:SetAttribute("type1", self.kbKeepType or nil)
        self.kbKeepType = nil
    end)
end

local readPending, retries = false, 0
local function ReadSoon()
    if readPending then return end
    readPending = true
    ns.After(0.5, function()
        readPending = false
        local ok, line = pcall(ReadModern)
        if not ok then ns.Log("leer recetas", line); line = nil end
        if line == "retry" then
            retries = retries + 1
            if retries <= 5 then ns.After(0.6, ReadSoon) end
            return
        end
        retries = 0
        if not line then line = ReadTradeSkill() end
        if line then SelectPending(line) end
    end)
end
ns.On("TRADE_SKILL_SHOW", function() retries = 0; ReadSoon() end)
ns.On("TRADE_SKILL_UPDATE", ReadSoon)
ns.On("TRADE_SKILL_LIST_UPDATE", ReadSoon)
ns.On("TRADE_SKILL_DATA_SOURCE_CHANGED", ReadSoon)
ns.On("CRAFT_SHOW", function() ns.After(0.4, function() local line = ReadCraft(); if line then SelectPending(line) end end) end)
ns.On("CRAFT_UPDATE", function() ns.After(0.4, ReadCraft) end)

---------------------------------------------------------------------------
-- Instructor: qué te puede enseñar y dónde está
---------------------------------------------------------------------------
-- Rango de un servicio del instructor por su nombre ("Artesano", "Artisan Herbalism"...)
local RANK_WORDS = { { "aprendiz", "apprentice" }, { "oficial", "journeyman" }, { "experto", "expert" }, { "artesano", "artisan" } }
local function RankOfService(...)
    local best
    for i = 1, select("#", ...) do
        local v = select(i, ...)
        if type(v) == "string" and not ns.IsSecret(v) then
            local low = Fold(v)
            for r, words in ipairs(RANK_WORDS) do
                for _, w in ipairs(words) do
                    if low:find(w, 1, true) and (not best or r > best) then best = r end
                end
            end
        end
    end
    return best
end

local function ReadTrainer()
    if not (GetNumTrainerServices and GetTrainerServiceInfo) then return end
    local byLine, rankBy = {}, {}
    for i = 1, (GetNumTrainerServices() or 0) do
        local ok, name, sub, category = pcall(GetTrainerServiceInfo, i)
        if ok and name and category ~= "header" then
            local skillName, skillReq
            if GetTrainerServiceSkillReq then
                local okS, sn, sr = pcall(GetTrainerServiceSkillReq, i)
                if okS then skillName, skillReq = sn, sr end
            end
            if not skillName and GetTrainerServiceSkillLine then
                local okL, sl = pcall(GetTrainerServiceSkillLine, i)
                if okL then skillName = sl end
            end
            local line = LineFromName(skillName)
            if line then
                local cost = 0
                if GetTrainerServiceCost then
                    local okC, c = pcall(GetTrainerServiceCost, i)
                    if okC then cost = c or 0 end
                end
                byLine[line] = byLine[line] or {}
                table.insert(byLine[line], { name = name, skill = skillReq or 0, cost = cost, cat = category })
                local r = RankOfService(name, sub)
                if r and (not rankBy[line] or r > rankBy[line]) then rankBy[line] = r end
            end
        end
    end
    for line, list in pairs(byLine) do
        ns.char.trainer[line] = list
        -- dónde está este instructor (para la flecha)
        local x, y, map = ns.PlayerXY()
        if x then
            ns.db.places.trainer = ns.db.places.trainer or {}
            ns.db.places.trainer[line] = ns.db.places.trainer[line] or {}
            local npc = UnitName and UnitName("npc")
            if npc and ns.IsSecret(npc) then npc = nil end
            ns.db.places.trainer[line][map] = { x = x * 100, y = y * 100, t = time(), name = npc, rank = rankBy[line] }
        end
    end
    ns.RequestRefresh()
end
ns.On("TRAINER_SHOW", function() ns.After(0.5, ReadTrainer) end)
ns.On("TRAINER_UPDATE", function() ns.After(0.5, ReadTrainer) end)

-- Recetas que el instructor ya te puede enseñar
function ns.TrainableNow(line)
    local list = ns.char.trainer[line]
    local p = ns.profs[line]
    if not (list and p) then return {} end
    local out = {}
    for _, s in ipairs(list) do
        if s.cat == "available" and (s.skill or 0) <= p.rank then out[#out + 1] = s end
    end
    return out
end

-- El instructor más cercano: los de la base del addon (de tu bando, con el rango que enseñan) y los que
-- has visitado tú (Forever tiene alguno que no está en la base, como Edward Egan en Alterac).
-- rank: el rango que hace falta (opcional). Devuelve el punto y si se conoce algún instructor de la profesión.
function ns.TrainerPoint(line, rank)
    if not rank then
        local nr = ns.NextRank and ns.NextRank(line)
        local p = ns.profs[line]
        if nr and p and p.rank >= p.max - 25 then rank = nr.index end
    end
    rank = rank or 1
    -- rangos que se aprenden con un libro o una misión (Experto y Artesano de Pesca, Cocina y Primeros
    -- auxilios): ningún instructor los enseña, aunque sea de esa profesión. Quien llama usa RankSourcePoint.
    if ns.RANK_SOURCES[line] and ns.RANK_SOURCES[line][rank] then return nil, true end
    local pt, any, npc, dist = nil, false, nil, nil
    if ns.TrainerFor then pt, any, npc, dist = ns.TrainerFor(line, rank) end
    if pt then pt.npcName = npc and npc.n end
    local best, bestScore = pt, pt and (dist or 1e7) or nil
    -- los visitados: si se sabe qué rango enseñan, tiene que llegar; si no se sabe, solo si no hay otro cerca
    for map, v in pairs(ns.db.places.trainer and ns.db.places.trainer[line] or {}) do
        if not v.rank or v.rank >= rank then
            local cand = { map = map, x = v.x, y = v.y, name = v.name and ((ns.L("%s, instructor de %s")):format(v.name, ns.ProfName(line)))
                or (ns.L("Instructor de %s")):format(ns.ProfName(line)), npcName = v.name }
            local d = ns.Distance(cand)
            local score = d and (v.rank and d or d * 1.5) or 2e7
            if not bestScore or score < bestScore then best, bestScore = cand, score end
            any = true
        end
    end
    return best, any
end

---------------------------------------------------------------------------
-- Vendedores: apunta lo que venden y a cuánto (hilos, viales, fundente...)
---------------------------------------------------------------------------
ns.On("MERCHANT_SHOW", function()
    if not (GetMerchantNumItems and GetMerchantItemInfo and GetMerchantItemID) then return end
    ns.db.vendor = ns.db.vendor or {}
    for i = 1, (GetMerchantNumItems() or 0) do
        local ok, _, _, price, qty, avail = pcall(GetMerchantItemInfo, i)
        local okI, id = pcall(GetMerchantItemID, i)
        if ok and okI and id and price and price > 0 and (avail == -1 or avail == nil) then
            ns.db.vendor[id] = math.floor(price / math.max(1, qty or 1))
        end
    end
end)

---------------------------------------------------------------------------
-- Cuándo volver a leer las profesiones
---------------------------------------------------------------------------
for _, e in ipairs({ "SKILL_LINES_CHANGED", "CHAT_MSG_SKILL", "LEARNED_SPELL_IN_TAB", "NEW_RECIPE_LEARNED",
    "PLAYER_LEVEL_UP", "TRADE_SKILL_CLOSE" }) do
    ns.On(e, function() ns.After(0.5, ns.ScanProfessions) end)
end
