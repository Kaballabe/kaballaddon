-- Plan de Encargos: datos y utilidades.
-- Cada encargo es un evento de hermandad con inscripción en el calendario (lo guarda el servidor
-- aunque nadie esté conectado). Su descripción lleva una frase para personas y, al final, una
-- línea de datos para el addon:
--   KB1;código;tipo;objeto;cantidad;profesión;plazas;materiales;para;estado;extra
--   tipo: fab (fabricar) · con (conseguir) · maz (mazmorra) · ayu (ayuda, misión, élite)
--   plazas: "1", o por rol "t1s1d3" (tanque, sanador, daño)
--   estado: ab (abierto) · re (recibido) · ca (cancelado)
--   extra: "s=Ana,Bea" (lo soltaron) & "lv=30" (nivel mínimo)
-- Apuntarse al evento es coger el encargo: manda el orden en que se apuntó cada uno.
local ADDON, ns = ...
local K = Kaballaddon
ns.K = K

ns.VERSION = "1.1.0"
ns.DAY = 86400
ns.TITLE_MAX = 31     -- lo que cabe en el título de un evento
ns.DESC_MAX = 250     -- y en la descripción (bytes)

function ns.Print(msg) K.Print(msg, ns.L("Encargos")) end
function ns.Log(where, err) K.Log("encargos " .. where, err) end
function ns.Pick(t) if type(t) ~= "table" then return t end return K.lang == "es" and t[1] or (t[2] or t[1]) end

---------------------------------------------------------------------------
-- Tipos, materiales y profesiones
---------------------------------------------------------------------------
ns.TYPES = {
    { key = "fab", name = { "Fabricar", "Craft" }, icon = "Interface\\Icons\\Trade_BlackSmithing" },
    { key = "con", name = { "Conseguir", "Get" }, icon = "Interface\\Icons\\INV_Misc_Bag_10" },
    { key = "maz", name = { "Mazmorra", "Dungeon" }, group = true, icon = "Interface\\Icons\\INV_Misc_Key_14" },
    { key = "ayu", name = { "Ayuda o misión", "Help or quest" }, group = true, icon = "Interface\\Icons\\Ability_Warrior_BattleShout" },
}
ns.TYPE = {}
for _, t in ipairs(ns.TYPES) do ns.TYPE[t.key] = t end

ns.MATS = {
    { key = "mios", name = { "con mis materiales", "with my materials" } },
    { key = "tuyos", name = { "con tus materiales", "with your materials" } },
    { key = "medias", name = { "materiales a medias", "materials half and half" } },
}
ns.MAT = {}
for _, m in ipairs(ns.MATS) do ns.MAT[m.key] = m end

ns.PROFS = {
    [171] = { "Alquimia", "Alchemy" }, [164] = { "Herrería", "Blacksmithing" }, [333] = { "Encantamiento", "Enchanting" },
    [202] = { "Ingeniería", "Engineering" }, [165] = { "Peletería", "Leatherworking" }, [197] = { "Sastrería", "Tailoring" },
    [185] = { "Cocina", "Cooking" }, [129] = { "Primeros auxilios", "First Aid" }, [182] = { "Herboristería", "Herbalism" },
    [186] = { "Minería", "Mining" }, [393] = { "Desuello", "Skinning" }, [356] = { "Pesca", "Fishing" },
}
ns.PROF_ORDER = { 171, 164, 333, 202, 165, 197, 185, 129, 182, 186, 393, 356 }
local PROF_NAMES = {
    alquimia = 171, alchemy = 171, herreria = 164, blacksmithing = 164, encantamiento = 333, enchanting = 333,
    ingenieria = 202, engineering = 202, peleteria = 165, marroquineria = 165, leatherworking = 165,
    sastreria = 197, costura = 197, tailoring = 197, cocina = 185, cooking = 185,
    ["primeros auxilios"] = 129, ["first aid"] = 129, herboristeria = 182, herbalism = 182,
    mineria = 186, mining = 186, desuello = 393, desollar = 393, skinning = 393, pesca = 356, fishing = 356,
}
ns.ROLES = { t = { "tanque", "tank" }, s = { "sanador", "healer" }, d = { "daño", "damage" } }

function ns.ProfName(line) return line and ns.PROFS[line] and ns.Pick(ns.PROFS[line]) or nil end

local ACCENTS = { ["á"] = "a", ["é"] = "e", ["í"] = "i", ["ó"] = "o", ["ú"] = "u", ["ü"] = "u", ["ñ"] = "n",
    ["Á"] = "a", ["É"] = "e", ["Í"] = "i", ["Ó"] = "o", ["Ú"] = "u", ["Ü"] = "u", ["Ñ"] = "n" }
function ns.Fold(s)
    s = tostring(s or "")
    for a, b in pairs(ACCENTS) do s = s:gsub(a, b) end
    return s:lower()
end

-- Mis profesiones: { [línea] = puntos }. Las saca de Plan de Oficios si está; si no, del juego.
function ns.MyProfs()
    local o = K.Module("oficios")
    if o and o.profs then
        local t = K.Safe("encargos profesiones", o.profs)
        if type(t) == "table" and next(t) then return t end
    end
    local out = {}
    if GetProfessions and GetProfessionInfo then
        local ok, a, b, c, d, e, f = pcall(GetProfessions)
        if ok then
            for _, idx in ipairs({ a or false, b or false, c or false, d or false, e or false, f or false }) do
                if idx then
                    local ok2, name, _, rank, _, _, _, line = pcall(GetProfessionInfo, idx)
                    if ok2 then
                        line = (ns.PROFS[line or 0] and line) or (type(name) == "string" and PROF_NAMES[ns.Fold(name)])
                        if line then out[line] = rank or 0 end
                    end
                end
            end
        end
    end
    if not next(out) and GetNumSkillLines and GetSkillLineInfo then
        for i = 1, (GetNumSkillLines() or 0) do
            local ok, name, header, _, rank = pcall(GetSkillLineInfo, i)
            local line = ok and not header and type(name) == "string" and PROF_NAMES[ns.Fold(name)]
            if line then out[line] = rank or 0 end
        end
    end
    return out
end

-- ¿Sé hacer este objeto? true / false / nil (no lo sé: Plan de Oficios no ha leído esa profesión)
function ns.KnowsRecipe(line, itemName)
    local o = K.Module("oficios")
    if not (o and o.knows and line and itemName) then return nil end
    return K.Safe("encargos receta", o.knows, line, itemName)
end

---------------------------------------------------------------------------
-- Nombres. Forever añade el apellido ("Hildur Truenopétreo"): la primera palabra es el personaje.
---------------------------------------------------------------------------
function ns.First(name)
    if type(name) ~= "string" or K.IsSecret(name) then return nil end
    return name:match("^([^%s%-]+)")
end
function ns.Same(a, b)
    local x, y = ns.First(a), ns.First(b)
    return x ~= nil and y ~= nil and x:lower() == y:lower()
end
function ns.Me() return UnitName and UnitName("player") or "?" end
function ns.MeFull() return K.selfSender or ns.Me() end
function ns.IsMe(name) return ns.Same(name, ns.Me()) end

---------------------------------------------------------------------------
-- Objetos
---------------------------------------------------------------------------
function ns.ItemIDFromLink(link)
    if type(link) ~= "string" then return nil end
    return tonumber(link:match("item:(%d+)"))
end
function ns.ItemName(id)
    if not id then return nil end
    local name
    if C_Item and C_Item.GetItemNameByID then
        local ok, n = pcall(C_Item.GetItemNameByID, id)
        if ok then name = n end
    end
    if not name and GetItemInfo then
        local ok, n = pcall(GetItemInfo, id)
        if ok then name = n end
    end
    if type(name) == "string" and not K.IsSecret(name) then return name end
    return nil
end
function ns.ItemIcon(id)
    if not id then return nil end
    if C_Item and C_Item.GetItemIconByID then
        local ok, t = pcall(C_Item.GetItemIconByID, id)
        if ok and t then return t end
    end
    if GetItemIcon then
        local ok, t = pcall(GetItemIcon, id)
        if ok and t then return t end
    end
    return nil
end
-- Lo que se escribe a mano: si es un objeto que el juego conoce, su número
function ns.ItemFromText(text)
    if type(text) ~= "string" or text == "" then return nil end
    local id = ns.ItemIDFromLink(text)
    if id then return id, (text:match("%[(.-)%]") or ns.ItemName(id)) end
    if GetItemInfo then
        local ok, name, link = pcall(GetItemInfo, text)
        if ok and link then return ns.ItemIDFromLink(link), name end
    end
    return nil, text
end

---------------------------------------------------------------------------
-- Texto con tope de bytes sin partir una letra con tilde
---------------------------------------------------------------------------
function ns.Cut(s, max)
    s = tostring(s or "")
    if #s <= max then return s end
    local cut = max
    while cut > 0 do
        local b = s:byte(cut + 1)
        if not b or b < 0x80 or b >= 0xC0 then break end
        cut = cut - 1
    end
    return s:sub(1, cut)
end
function ns.Clean(s) return (tostring(s or ""):gsub("[;\n|&]", " "):gsub("%s+", " "):gsub("^%s+", ""):gsub("%s+$", "")) end

---------------------------------------------------------------------------
-- Plazas por rol
---------------------------------------------------------------------------
function ns.ParseSlots(s)
    s = tostring(s or "1")
    if s:match("^%d+$") then return { total = tonumber(s) } end
    local r = { t = 0, s = 0, d = 0 }
    for k, n in s:gmatch("([tsd])(%d+)") do r[k] = tonumber(n) end
    r.total = r.t + r.s + r.d
    if r.total == 0 then r.total = 1 end
    return r
end
function ns.SlotsText(s)
    local r = ns.ParseSlots(s)
    if not r.t then return tostring(r.total) end
    local parts = {}
    for _, k in ipairs({ "t", "s", "d" }) do
        if r[k] > 0 then parts[#parts + 1] = r[k] .. " " .. ns.Pick(ns.ROLES[k]) end
    end
    return table.concat(parts, ", ")
end

---------------------------------------------------------------------------
-- Línea de datos
---------------------------------------------------------------------------
function ns.Encode(r)
    local extra = {}
    if r.drop and #r.drop > 0 then extra[#extra + 1] = "s=" .. table.concat(r.drop, ",") end
    if r.lv then extra[#extra + 1] = "lv=" .. r.lv end
    local label = r.label and ns.Cut((tostring(r.label):gsub("[;&,\n|]", " ")), 40)
    if label and label ~= "" then extra[#extra + 1] = "n=" .. label end
    local f = { "KB1", r.code, r.type, r.item or "", r.qty or 1, r.prof or "", r.slots or "1", r.mats or "",
        r.target and ns.First(r.target) or "", r.state or "ab", table.concat(extra, "&") }
    return table.concat(f, ";")
end

function ns.Decode(desc)
    if type(desc) ~= "string" or K.IsSecret(desc) then return nil end
    local line = desc:match("(KB1;[^\n]*)%s*$") or desc:match("(KB1;[^\n]*)")
    if not line then return nil end
    local f = {}
    for p in (line .. ";"):gmatch("([^;]*);") do f[#f + 1] = p end
    if f[2] == "prueba" then return nil end    -- los eventos de prueba del núcleo
    local r = { code = f[2], type = f[3], item = tonumber(f[4] or ""), qty = tonumber(f[5] or "") or 1,
        prof = tonumber(f[6] or ""), slots = (f[7] ~= "" and f[7]) or "1", mats = (f[8] ~= "" and f[8]) or nil,
        target = (f[9] ~= "" and f[9]) or nil, state = (f[10] ~= "" and f[10]) or "ab", drop = {} }
    if not (r.code and r.code:match("^%w+$") and ns.TYPE[r.type or ""]) then return nil end
    for pair in (f[11] or ""):gmatch("[^&]+") do
        local k, v = pair:match("^(%w+)=(.*)$")
        if k == "s" then for n in v:gmatch("[^,]+") do r.drop[#r.drop + 1] = n end
        elseif k == "lv" then r.lv = tonumber(v)
        elseif k == "n" and v ~= "" then r.label = v end
    end
    if r.state ~= "ab" and r.state ~= "re" and r.state ~= "ca" then r.state = "ab" end
    return r
end

-- Lo que se lee en el título: "20x Poción de maná"
function ns.Label(r)
    local base = r.label or ns.ItemName(r.item) or "?"
    if (r.type == "fab" or r.type == "con") and (r.qty or 1) > 1 then return r.qty .. "x " .. base end
    return base
end

local MARK = { re = { "(hecho) ", "(hecho) " }, ca = { "(cancelado) ", "(cancelado) " } }
function ns.Title(r)
    local mark = MARK[r.state] and MARK[r.state][1] or ""
    return ns.Cut("[KB] " .. mark .. ns.Label(r), ns.TITLE_MAX)
end

-- Del título se saca la etiqueta (sin "[KB]", la marca ni la cantidad)
function ns.ParseTitle(title)
    if type(title) ~= "string" or K.IsSecret(title) then return nil end
    local rest = title:match("^%[KB%]%s*(.*)$")
    if not rest then return nil end
    rest = rest:gsub("^%(hecho%)%s*", ""):gsub("^%(cancelado%)%s*", "")
    local qty, label = rest:match("^(%d+)x (.+)$")
    return label or rest, tonumber(qty)
end

-- La frase para quien lo lea en el calendario del juego (sin el addon)
function ns.Sentence(r, note)
    local who = ns.First(r.creator) or ns.Me()
    local label = ns.Label(r)
    local s
    if r.type == "fab" then
        local bits = {}
        if r.prof then bits[#bits + 1] = ns.PROFS[r.prof] and ns.PROFS[r.prof][1] end
        if r.mats and ns.MAT[r.mats] then bits[#bits + 1] = ns.MAT[r.mats].name[1] end
        s = ("%s pide que le fabriquen %s%s."):format(who, label, #bits > 0 and (" (" .. table.concat(bits, ", ") .. ")") or "")
    elseif r.type == "con" then
        s = ("%s busca %s."):format(who, label)
    elseif r.type == "maz" then
        s = ("%s busca grupo para %s (%s)."):format(who, label, ns.SlotsText(r.slots))
    else
        s = ("%s pide ayuda: %s (%s)."):format(who, label, ns.SlotsText(r.slots))
    end
    if r.target then s = s .. (" Para %s."):format(ns.First(r.target)) end
    note = ns.Clean(note)
    if note ~= "" then s = s .. " " .. note end
    s = s .. " Apúntate para cogerlo (con Kaballaddon)."
    return s
end

function ns.Description(r)
    local data = ns.Encode(r)
    local room = ns.DESC_MAX - #data - 1
    return ns.Cut(ns.Sentence(r, r.note), math.max(0, room)) .. "\n" .. data
end

function ns.NewCode()
    return K.B36(math.random(36 ^ 3, 36 ^ 4 - 1))
end

---------------------------------------------------------------------------
-- Quién lo tiene: los apuntados por orden de llegada (sin quien lo pidió ni quien lo soltó)
---------------------------------------------------------------------------
local VALID = { [0] = 3, [1] = 2, [3] = 1, [6] = 1, [8] = 4 }   -- estado -> prioridad (menor, antes)

function ns.IsDropped(r, name)
    for _, n in ipairs(r.drop or {}) do if ns.Same(n, name) then return true end end
    return false
end

function ns.Takers(r)
    local list = {}
    for _, v in ipairs(r.takers or {}) do
        local prio = VALID[v.status or 6]
        if prio and not ns.Same(v.name, r.creator) and not ns.IsDropped(r, v.name) then
            list[#list + 1] = { name = v.name, t = v.t or 1e12, prio = prio, role = r.roles and r.roles[ns.First(v.name) or ""] }
        end
    end
    table.sort(list, function(a, b)
        if a.prio ~= b.prio and (a.prio == 4 or b.prio == 4) then return a.prio < b.prio end
        return a.t < b.t
    end)
    local slots = ns.ParseSlots(r.slots).total
    local got, wait = {}, {}
    for _, v in ipairs(list) do
        if #got < slots then got[#got + 1] = v else wait[#wait + 1] = v end
    end
    return got, wait
end

function ns.HasTaken(r, name)
    local got, wait = ns.Takers(r)
    for _, v in ipairs(got) do if ns.Same(v.name, name) then return "got" end end
    for _, v in ipairs(wait) do if ns.Same(v.name, name) then return "wait" end end
    return nil
end

-- Estado para enseñar: abierto, cogido, entregado, recibido, cancelado, caducado
function ns.Status(r)
    if r.state == "re" then return "recibido" end
    if r.state == "ca" then return "cancelado" end
    local got = ns.Takers(r)
    local slots = ns.ParseSlots(r.slots).total
    if r.date and r.date < time() - (ns.TYPE[r.type] and ns.TYPE[r.type].group and 3 * 3600 or 0) then
        if #got == 0 or ns.TYPE[r.type].group then return "caducado" end
    end
    if #got > 0 then
        for _, v in ipairs(got) do if r.done and r.done[ns.First(v.name) or ""] then return "entregado" end end
        if #got >= slots then return "cogido" end
        return "abierto"
    end
    return "abierto"
end

function ns.IsMine(r) return ns.Same(r.creator, ns.Me()) end

-- Mi rol de grupo ("t" tanque, "s" sanador, "d" daño), del rol de la build en Plan de Misiones. nil si no se sabe.
function ns.MyRole()
    local m = K.Module and K.Module("misiones")
    if m and m.role then
        local ok, letter = pcall(m.role)
        if ok and (letter == "t" or letter == "s" or letter == "d") then return letter end
    end
    return nil
end

-- ¿Queda plaza para ese rol? (encargos de grupo con plazas por rol)
function ns.RoleFree(r, role)
    local slots = ns.ParseSlots(r.slots)
    if not slots.t or not role then return true end
    local need = slots[role] or 0
    if need <= 0 then return false end
    local got = ns.Takers(r)
    local have = 0
    for _, v in ipairs(got) do if v.role == role then have = have + 1 end end
    return have < need
end

-- ¿Me sale a mí? (para la ventana emergente)
function ns.ForMe(r)
    if ns.IsMine(r) or r.state ~= "ab" then return false end
    if ns.Status(r) ~= "abierto" then return false end
    if ns.HasTaken(r, ns.Me()) or ns.IsDropped(r, ns.Me()) then return false end
    if r.target then return ns.Same(r.target, ns.Me()) end
    local level = UnitLevel and UnitLevel("player") or 1
    if r.lv and level < r.lv then return false end
    if r.type == "fab" then
        if not r.prof then return true end
        local mine = ns.MyProfs()
        if not mine[r.prof] then return false end
        local knows = ns.KnowsRecipe(r.prof, r.label or ns.ItemName(r.item))
        return knows ~= false
    elseif r.type == "con" then
        if not r.prof then return true end
        return ns.MyProfs()[r.prof] ~= nil
    elseif ns.TYPE[r.type] and ns.TYPE[r.type].group then
        -- grupo con plazas por rol: solo si queda sitio para el tuyo (si se sabe tu rol)
        return ns.RoleFree(r, ns.MyRole())
    end
    return true
end

function ns.Deadline(r)
    if not r.date then return "" end
    local d = r.date - time()
    if ns.TYPE[r.type] and ns.TYPE[r.type].group then return date("%d/%m %H:%M", r.date) end
    if d <= 0 then return ns.L("caducado") end
    if d < ns.DAY then return ns.L("hoy") end
    return (ns.L("%d días")):format(math.floor(d / ns.DAY + 0.5))
end
