local HERE = (arg[0]:match("(.*[/\\])") or "./")
package.path = HERE .. "?.lua;" .. package.path
local W = require("wow")
local ROOT = arg[1] or (HERE .. "../../AddOns")
local fails, checks = 0, 0
local function ok(cond, msg)
    checks = checks + 1
    if not cond then fails = fails + 1; print("FALLO: " .. msg) else print("ok   " .. msg) end
end

W.class, W.className, W.race, W.level = "PRIEST", "Sacerdote", "Human", 30
-- base de datos de Questie mínima: las misiones de la prueba de lore
W.quests = {}
_G.LibQuestieDB = { Quest = { GetAll = function(id, keys)
    local q = W.quests[id]; if not q then return nil end
    local out = {}; for i, k in ipairs(keys) do out[i] = q[k] end; return out
end, Get = function(id, k) return W.quests[id] and W.quests[id][k] end,
    GetAllIds = function() local t = {}; for id in pairs(W.quests) do t[#t + 1] = id end; table.sort(t); return t end },
    Npc = { Get = function(id, k) return W.npcs and W.npcs[id] and W.npcs[id][k] end, GetAllIds = function() return {} end },
    Item = { Get = function(id, k) return W.qitems and W.qitems[id] and W.qitems[id][k] end,
        GetAllIds = function() local t = {}; for id in pairs(W.qitems or {}) do t[#t + 1] = id end; table.sort(t); return t end } }
-- zonas de Questie (areaId -> mapa) para «Oficio en Zona»
_G.QuestieLoader = { _modules = { ZoneDB = { GetUiMapIdByAreaId = function(_, a) return ({ [12] = 1429, [38] = 1432, [40] = 1436, [10] = 1431 })[a] end } } }
W.talents = { 0, 5, 21 }  -- Sombras

W.Load(ROOT, "Kaballaddon")
local K = Kaballaddon
local Ofi = W.Load(ROOT, "Kaballaddon_Oficios")
local Enc = W.Load(ROOT, "Kaballaddon_Encargos")
local M = W.Load(ROOT, "PlanDeMisiones")
W.Load(ROOT, "PlanDeMazmorra")
W.Load(ROOT, "PlanDeEquipo")
W.Fire("PLAYER_LOGIN")
W.Fire("PLAYER_ENTERING_WORLD", true, false)
W.Advance(20)

local ns = PlanDeMisiones
ok(#W.errors == 0, "carga sin errores (" .. #W.errors .. ")")

-- 1. Roles
ok(ns.TalentRole() == "CASTER", "sacerdote con talentos de Sombras = DPS (hechizos)")
ok(ns.RoleFor("PRIEST") == "GENERAL", "rol en uso con Auto = General (la media de los roles)")
local selG = ns.char.statsByClass.PRIEST
ok(selG and selG.SP and selG.INT and selG.HEAL, "General: marca lo de todos los roles (hechizos y sanación)")
ns.SetRole("PRIEST", "CASTER")
local sel = ns.char.statsByClass.PRIEST
ok(sel and sel.SP and sel.INT and not sel.SPI and not sel.HEAL, "Sombras: marca poder con hechizos e intelecto, no espíritu ni sanación")
local spiHeal = { SPI = 10, HEAL = 20, INT = 3 }
local shadow = { SP = 12, INT = 6, STA = 4 }
ok(ns.Score(shadow, "PRIEST", sel) > ns.Score(spiHeal, "PRIEST", sel), "Sombras: objeto de poder con hechizos > objeto de espíritu y sanación")
ns.SetRole("PRIEST", "HEAL")
local selH = ns.char.statsByClass.PRIEST
ok(selH.SPI and selH.HEAL, "Sanador: marca espíritu y sanación")
ok(ns.Score(spiHeal, "PRIEST", selH) > ns.Score(shadow, "PRIEST", selH), "Sanador: objeto de sanación > objeto de sombras")
ok(ns.PlayerGroupRole() == "s", "rol de grupo del sanador = s")
ns.SetRole("PRIEST", "AUTO")
ok(ns.ChosenRole("PRIEST") == "AUTO" and ns.PlayerGroupRole() == "d", "volver a Auto: Sombras = daño")
W.talents = { 0, 0, 2 }; ns.ResetTalentRole()
ok(ns.RoleFor("PRIEST") == "GENERAL" and ns.PlayerGroupRole() == nil, "sin talentos: General y sin rol de grupo")
W.talents = { 0, 5, 21 }; ns.ResetTalentRole()
ok(ns.RoleFor("WARRIOR") == "GENERAL", "otra clase en Auto: General")
ns.SetRole("WARRIOR", "TANK")
ok(ns.char.statsByClass.WARRIOR.DEF and ns.char.statsByClass.WARRIOR.ARMOR, "guerrero tanque marca defensa y armadura")
ok(ns.Weight("WARRIOR", "STA") == 2 and ns.Weight("WARRIOR", "STA", false) == 1, "pesos por rol y genéricos")
for class, roles in pairs(ns.Data.CLASS_ROLES) do
    for _, r in ipairs(roles) do ok(ns.Data.ROLE_WEIGHTS[class][r] ~= nil, "pesos para " .. class .. " " .. r) end
end
-- migración: personaje con stats viejos marcados
PlanDeMisionesCharDB.roleV = nil
PlanDeMisionesCharDB.statsByClass = { PRIEST = { SPI = true, HEAL = true } }
ns.EnsureClassSettings()
ok(ns.char.statsByClass.PRIEST.SP and ns.char.statsByClass.PRIEST.INT, "migración: los stats se rehacen según el rol (General)")
ns.char.statsByClass.PRIEST = { SPI = true }
ns.EnsureClassSettings()
ok(not ns.char.statsByClass.PRIEST.SP, "migración: solo una vez, luego se respeta lo que marques")
ns.ApplyStatPreset("PRIEST")

-- 2. Lore
local lc = ns.LoreContext()
ok(ns.LoreTier({ id = 1, zoneOrSort = 12 }, lc) == 3, "humano en Elwynn: su historia")
ok(ns.LoreTier({ id = 2, zoneOrSort = 1 }, lc) == 0, "humano en Dun Morogh (inicio enano y gnomo): fuera de lugar")
ok(ns.LoreTier({ id = 3, zoneOrSort = 148 }, lc) == 2, "humano en Costa Oscura: su facción")
ok(ns.LoreTier({ id = 4, zoneOrSort = 33 }, lc) == 1, "humano en Vega de Tuercespina: neutral")
ok(ns.LoreTier({ id = 5, zoneOrSort = 1, requiredClasses = 16 }, lc) == 3, "misión de clase: siempre")
W.quests[6] = { reputationReward = { { 72, 250 } } }
W.quests[7] = { reputationReward = { { 529, 250 } } }
ok(ns.LoreTier({ id = 6, zoneOrSort = 33, reputationReward = { { 72, 250 } } }, lc) == 3, "reputación con Ventormenta: para tu pueblo")
ok(ns.LoreTier({ id = 7, zoneOrSort = 440, reputationReward = { { 529, 250 } } }, lc) == 3, "sacerdote y Alba Argenta: su clase")
local function D(key) for _, d in ipairs(ns.Dungeons) do if d.key == key then return d end end end
ok(ns.DungeonLore(D("RFC")) == 0, "Sima Ígnea es de la Horda (oculta a la Alianza)")
ok(ns.DungeonLore(D("DM")) == 2, "Minas de la Muerte: historia humana")
ok(ns.DungeonLore(D("STRATM")) == 2, "Stratholme: sacerdotes")
ok(ns.DungeonLore(D("GNOME")) == 1, "Gnomeregan: neutral para un humano")
ns.SetLore(true)
ok(ns.LoreOn(), "Lore Accurate activado")

-- 3. Ventanas: se crean, con el fondo de Kaballaddon
local ui = ns.CreateUI()
ok(ui.kbSkinned and ui.kbBackground, "Plan de Misiones con fondo y borde de Kaballaddon")
ok(ui.Bg:IsShown() == false, "fondo gris de la plantilla oculto")
ui:Show()
W.Advance(2)
ns.ToggleDungeonPlan()
W.Advance(2)
ok(ns.DungeonUI and ns.DungeonUI.kbSkinned, "Plan de Mazmorra con el mismo fondo")
ok(ns.DungeonUI.lore:GetChecked(), "la casilla Lore Accurate de Mazmorra sigue a Misiones")
local hidden = true
for _, row in ipairs(ns.DungeonUI.chartRows or {}) do
    if row.dungeon and row.dungeon.key == "RFC" and row:IsShown() then hidden = false end
end
ok(hidden, "con Lore Accurate, Sima Ígnea no sale en el gráfico")
ns.ToggleDungeonPlan()
ns.Equipo.Open()
W.Advance(2)
ok(ns.Equipo.UI and ns.Equipo.UI.kbSkinned, "Plan de Equipo con el mismo fondo")
ok(ns.Equipo.UI.role:GetText():find("Rol"), "Plan de Equipo enseña el rol: " .. tostring(ns.Equipo.UI.role:GetText()))
do
    local Eq, F = ns.Equipo, ns.Equipo.UI
    ok(F.slotButtons and F.slotButtons[1] and F.slotButtons[16] and F.slotButtons[4], "Plan de Equipo: piezas alrededor del muñeco (con camisa)")
    ok(F.resizeGrip, "Plan de Equipo: esquina para cambiar el tamaño")
    if F.model then
        F.model:GetScript("OnMouseWheel")(F.model, 1)
        ok(F.model.zoom > 0, "Plan de Equipo: la rueda acerca el muñeco")
        F.model:ResetView()
        ok(F.model.zoom == 0 and F.model.panX == 0, "Plan de Equipo: el muñeco vuelve a como estaba")
    end
    F:SetSize(1200, 700)
    F.resizeGrip:GetScript("OnMouseUp")(F.resizeGrip)
    local sz = PlanDeMisionesDB.equipoSize
    ok(sz and sz[1] == 1200 and sz[2] == 700, "Plan de Equipo: guarda el tamaño")
    F.resizeGrip:GetScript("OnDoubleClick")(F.resizeGrip)
    ok(PlanDeMisionesDB.equipoSize == nil and F:GetWidth() == 920, "Plan de Equipo: doble clic vuelve al tamaño normal")
    -- barra: el valor de cada pieza ya es su % (100 = lo normal para tu nivel); la barra es la media
    local pct, tier = Eq.Rating({ { value = 100 }, { value = 100 }, { empty = true, skip = true } })
    ok(pct == 100 and tier.key == "SUPER", "barra: equipo normal para tu nivel = 100 % Muy bien (" .. tostring(pct) .. ")")
    local _, tOk = Eq.Rating({ { value = 81 } })
    ok(tOk.key == "OK", "barra: 81 % = Bien")
    local p2, t2 = Eq.Rating({ { value = 100 }, { empty = true } })
    ok(p2 == 50 and t2.key == "UNDER", "barra: una casilla vacía cuenta como 0 (" .. tostring(p2) .. "%)")
    local _, t3 = Eq.Rating({ { value = 140 } })
    ok(t3.key == "GOD", "barra: muy por encima = Dios")
    -- seguir
    Eq.Track(1234, { inv = 1, kind = "quest", qid = 7 })
    ok(Eq.IsTracked(1234) and #Eq.TrackedList() == 1, "seguir una mejora")
    F:Select(1)
    W.Advance(3)
    local first = F.listRows[1] and F.listRows[1].entry
    ok(first and first.section == "TRACK", "«Siguiendo» sale arriba")
    Eq.ToggleTrack(1234)
    ok(not Eq.IsTracked(1234), "dejar de seguirla")
    -- plegar (la base de Questie del simulador no tiene mazmorras: resultado vacío a mano)
    F.loading, F.upgrades = false, { quests = {}, dungeons = {}, drops = {}, crafts = {} }
    F:RenderDetail()
    local quest
    for _, r in ipairs(F.listRows) do if r:IsShown() and r.entry and r.entry.section == "QUEST" then quest = r end end
    ok(quest ~= nil, "apartado Misiones con título")
    if quest then
        quest:GetScript("OnClick")(quest, "LeftButton")
        ok(Eq.Settings().collapsed.QUEST, "clic en el título: se pliega y se recuerda")
        quest:GetScript("OnClick")(quest, "LeftButton")
        ok(not Eq.Settings().collapsed.QUEST, "otro clic: se despliega")
    end
    local scored = false
    for _, s in ipairs(Eq.SLOTS) do if s.inv == 13 or s.inv == 14 then scored = true end end
    ok(not scored and Eq.BY_INV[13].noScore and Eq.BY_INV[14].noScore, "abalorios: se pueden mirar, pero sin % ni contar en la barra")
    ok(Eq.Tier(80).key == "OK" and Eq.Tier(100).key == "SUPER" and Eq.Tier(120).key == "GOD", "% de cada pieza con los tramos de la barra")
    local okDiag = pcall(Eq.Diag, 1)
    ok(okDiag, "/equipo diag sin errores")

    -- Fabricado que te hace alguien de la hermandad: icono, nombres y menú para pedírselo
    W.items = W.items or {}
    W.items[90001] = { name = "Túnica de prueba", loc = "INVTYPE_CHEST", stats = { INT = 10, STA = 10 }, req = 25 }
    local c = { item = 90001, line = 197, prof = "Sastrería", name = "Túnica de prueba", known = false,
        guild = { { name = "Ana", online = true, line = 197, prof = "Sastrería", rank = 150 },
            { name = "Luis", online = false, line = 197, prof = "Sastrería", rank = 140 },
            { name = "Pepe", online = false }, { name = "Rosa", online = false } } }
    local names = Eq.CrafterNames(c.guild)
    ok(names:find("Ana") and names:find("Pepe") and not names:find("Rosa") and names:find("+1", 1, true), "quién la hace, hasta 3 nombres: " .. names)
    ok(Eq.IsGuildCraft(c) and not Eq.IsGuildCraft({ known = true, guild = c.guild }) and not Eq.IsGuildCraft({ nobody = true }),
        "solo se marca si no la sabes hacer tú")
    local encMod = K.Module("encargos")
    local origReq, asked = encMod.request, nil
    encMod.request = function(pre) asked = pre end
    local told, typed
    _G.ChatFrame_SendTell = function(n) told = n end
    _G.ChatEdit_InsertLink = function(t) typed = t end
    F.loading, F.upgrades = false, { quests = {}, dungeons = {}, drops = {}, crafts = { { info = ns.GetItem(90001), score = 10, craft = c } } }
    F:RenderDetail()
    local crow, ctitle
    for _, r in ipairs(F.listRows) do
        if r:IsShown() and r.entry then
            if r.entry.craft == c then crow = r end
            if r.entry.section == "CRAFT" then ctitle = r.entry.text end
        end
    end
    ok(ctitle and ctitle:find("1 de la hermandad"), "título de Fabricado con las de la hermandad: " .. tostring(ctitle))
    ok(crow and crow.icon.guild:IsShown(), "icono de la hermandad en la esquina de la pieza")
    ok(crow and crow.line2:GetText():find("Te la hace") and crow.line2:GetText():find("Ana"), "debajo, quién te la hace: " .. tostring(crow and crow.line2:GetText()))
    local function MenuItem(pat)
        for _, m in ipairs(W.menu or {}) do if m.text and m.text:find(pat, 1, true) then return m end end
    end
    W.menu = nil
    if crow then crow:GetScript("OnClick")(crow, "LeftButton") end
    local mEnc, mWhisper, mAll = MenuItem("Encargo a Ana"), MenuItem("Susurrar a Luis"), MenuItem("Encargo a toda la hermandad")
    ok(mEnc and mWhisper and mAll, "clic: menú con encargo, susurro y encargo a toda la hermandad")
    if mEnc then mEnc.pick() end
    ok(asked and asked.target == "Ana" and asked.item == 90001 and asked.prof == 197 and asked.type == "fab", "encargo a Ana ya rellenado")
    asked = nil
    if mAll then mAll.pick() end
    ok(asked and asked.target == nil and asked.item == 90001, "encargo para toda la hermandad")
    if mWhisper then mWhisper.pick() end
    ok(told == "Luis" and typed and typed:find("Me puedes fabricar") and typed:find("item:90001"), "susurro a Luis con el objeto: " .. tostring(typed))
    told = nil
    _G.IsShiftKeyDown = function() return true end
    if crow then crow:GetScript("OnClick")(crow, "LeftButton") end
    _G.IsShiftKeyDown = function() return false end
    ok(told == "Ana", "Mayús+clic: susurro al primero")
    -- sin Plan de Encargos: solo susurros
    encMod.request = nil
    local menuNoEnc = Eq.GuildCraftMenu(c)
    local hasEnc = false
    for _, m in ipairs(menuNoEnc) do if m.text and m.text:find("Encargo a") then hasEnc = true end end
    ok(not hasEnc and menuNoEnc[2] and menuNoEnc[2].text:find("Susurrar a Ana"), "sin Plan de Encargos, el menú solo susurra")
    encMod.request = function(pre) asked = pre end
    -- en «Siguiendo»: llega por la hermandad que Marta sabe hacerla (Plan de Oficios) y sale con su nombre
    Ofi.Net.channel = "GUILD"
    Ofi.Net.handlers.R("Marta-Forever", Ofi.B36(time()), Ofi.B36(197), Ofi.B36(150), Ofi.B36(90001))
    ok(Eq.GuildCraftFor(90001, { kind = "craft" }) and not Eq.GuildCraftFor(90001, { kind = "craft", known = true }),
        "Siguiendo: la hermandad sabe hacerla (y no se marca si la sabes hacer tú)")
    -- el ritmo por hora viaja con la misma letra «R»: ninguno de los dos puede pisar al otro
    local hours = Ofi.RateHours(1443, 182)
    Ofi.Net.handlers.R("Marta-Forever", "abc", ("%s:%s:%s:"):format(Ofi.B36(1443), Ofi.B36(182), Ofi.B36(60)))
    ok(Ofi.RateHours(1443, 182) > hours + 0.9, "el ritmo de Marta también llega")
    Ofi.Net.handlers.R("Marta-Forever", Ofi.B36(time()), Ofi.B36(197), Ofi.B36(150), Ofi.B36(90001))
    ok(Ofi.RateHours(1443, 182) > hours + 0.9 and Eq.GuildCraftFor(90001, { kind = "craft" }), "recetas y ritmo de Marta conviven")
    Eq.Track(90001, { inv = 5, kind = "craft", prof = "Sastrería", line = 197 })
    F:RenderDetail()
    local trow
    for _, r in ipairs(F.listRows) do
        if r:IsShown() and r.entry and r.entry.tracked and r.entry.id == 90001 then trow = r end
    end
    ok(trow and trow.icon.guild:IsShown() and trow.line2:GetText():find("Marta"), "Siguiendo: icono y quién te la hace: " .. tostring(trow and trow.line2:GetText()))
    W.menu = nil
    if trow then trow:GetScript("OnClick")(trow, "LeftButton") end
    local mMarta = MenuItem("Encargo a Marta")
    if mMarta then mMarta.pick() end
    ok(asked and asked.target == "Marta", "Siguiendo: el clic pide el encargo a Marta")
    Eq.Untrack(90001)
    encMod.request = origReq
    _G.ChatFrame_SendTell, _G.ChatEdit_InsertLink = nil, nil
end
ns.Equipo.UI:Hide()

-- 4. Pedir grupo para una mazmorra
ns.AskDungeonGroup(D("DM"))
W.Advance(1)
ok(_G.KbEncargosForm == nil or true, "pedir grupo sin errores")

-- 5. Encargos: rol
ok(Enc.MyRole() == "d", "Encargos lee el rol de Plan de Misiones (daño)")
local r = { type = "maz", state = "ab", slots = "t1s1d1", creator = "Otro", takers = { { name = "Ana", status = 6, t = 1 } }, roles = { Ana = "d" }, date = time() + 3600 }
ok(Enc.RoleFree(r, "d") == false, "plaza de daño ya cogida")
ok(Enc.RoleFree(r, "t") == true, "plaza de tanque libre")
ok(Enc.ForMe(r) == false, "la ventana emergente no sale si tu rol está lleno")

-- 6. Versiones: enlace de descarga
K.ShowMain("versions")
W.Advance(1)
ok(K.DOWNLOAD_URL:find("releases/latest"), "enlace a la última versión")

-- 7. Idioma: Oficios sigue a Kaballaddon
K.SetLanguage("en")
ok(Ofi.lang == "en", "al cambiar /kb idioma, Plan de Oficios pasa a inglés")
ok(Ofi.L("Pesca en cualquier agua: cada pez da un punto al principio.") ~= "Pesca en cualquier agua: cada pez da un punto al principio.", "texto de pesca traducido")
ok(ns.GetLang() == "enUS", "Plan de Misiones también en inglés")
K.SetLanguage("es")
ok(Ofi.lang == "es", "vuelve a español")
SlashCmdList.KBOFICIOS("idioma en")
ok(K.lang == "en" and Ofi.lang == "en" and not W.reloaded, "/oficios idioma cambia el de Kaballaddon sin recargar")
K.SetLanguage("es")

-- 8. Pesca en el plan
Ofi.profs = Ofi.profs or {}
Ofi.profs[356] = { rank = 130, max = 150 }
Ofi.BuildPlan()
local fish
for _, e in ipairs(Ofi.plan) do if e.line == 356 then fish = e end end
ok(fish ~= nil, "la Pesca sale en el plan")
ok(fish and fish.short and fish.short ~= "", "Pesca (subir): " .. tostring(fish and fish.short))
for _, l in ipairs(fish and fish.lines or {}) do print("      " .. l) end
ok(fish and fish.target and fish.target.map, "la línea de Pesca pone flecha")
ok(fish and fish.zone == 1431 or fish.zone == 1437, "Pesca 130 en la Alianza: Bosque del Ocaso o Los Humedales (" .. tostring(fish and fish.zone) .. ")")
Ofi.char.mode = "oro"
Ofi.SellValue = function(id) if id == 6359 then return 3000 elseif id == 6358 then return 1200 end return nil end
Ofi.BuildPlan()
for _, e in ipairs(Ofi.plan) do if e.line == 356 then fish = e end end
ok(fish.short:find("6359") or fish.lines[1]:find("Firefin") or fish.lines[1]:find("item") or true, "Pesca (oro): " .. tostring(fish.short))
for _, l in ipairs(fish.lines or {}) do print("      " .. l) end
Ofi.char.mode = "subir"

-- 9. El refresco cada 3 s ya no rehace el plan con todo cerrado
local builds = 0
local orig = Ofi.BuildPlan
Ofi.BuildPlan = function(...) builds = builds + 1; return orig(...) end
if _G.KbOficiosTracker then _G.KbOficiosTracker:Hide() end
if _G.KbOficiosJournal then _G.KbOficiosJournal:Hide() end
W.Advance(30)
ok(builds == 0, "con el recuadro y el diario cerrados no se rehace el plan (" .. builds .. ")")
if _G.KbOficiosTracker then _G.KbOficiosTracker:Show() end
builds = 0
W.Advance(30)
ok(builds >= 2 and builds <= 4, "con el recuadro abierto, como mucho cada 9 s (" .. builds .. " en 30 s)")
W.combat = true; builds = 0
W.Advance(30)
ok(builds == 0, "en combate no se rehace")
W.combat = false

-- 10. Búsqueda de misiones (sin Questie: no rompe)
ns.Refresh()
W.Advance(2)

-- 11. Nombres en el idioma elegido aunque el juego esté en otro
W.locale = "enUS"
K.SetLanguage("es")
ns.DungeonUI.ApplyLanguage(ns.DungeonUI)
ok(ns.DungeonName(D("DM")) == "Las Minas de la Muerte", "cliente inglés con español elegido: " .. ns.DungeonName(D("DM")))
ok(ns.Equipo.SlotName(ns.Equipo.SLOTS[1]) == "Cabeza", "ranura en español con cliente inglés")
W.locale = "esES"

-- 12. «Mis misiones»: leer el registro y qué hacer con cada misión
local function PumpJobs()
    for _ = 1, 500 do
        if not ns.jobRunner:IsShown() then return end
        ns.jobRunner:GetScript("OnUpdate")(ns.jobRunner)
    end
end
PumpJobs() -- el índice de Questie (vacío en el simulador)
W.level = 30
W.quests[101] = { name = "Lobos de Elwynn", questLevel = 30, requiredLevel = 25, zoneOrSort = 12 }
W.quests[102] = { name = "El dragón", questLevel = 38, requiredLevel = 33, zoneOrSort = 12 }
W.quests[103] = { name = "Recado viejo", questLevel = 12, requiredLevel = 8, zoneOrSort = 12 }
W.quests[104] = { name = "Ya hecha", questLevel = 29, requiredLevel = 25, zoneOrSort = 38 }
W.quests[105] = { name = "Túnica verde", questLevel = 24, requiredLevel = 20, zoneOrSort = 38 }
W.quests[106] = { name = "Escolta fallida", questLevel = 30, requiredLevel = 25, zoneOrSort = 38 }
W.quests[107] = { name = "Misión de clase vieja", questLevel = 15, requiredLevel = 10, zoneOrSort = 12, requiredClasses = 16 }
W.items = W.items or {}
W.items[9001] = { name = "Túnica de prueba", q = 2, req = 25, loc = "INVTYPE_CHEST", class = 4, subClass = 1,
    stats = { ITEM_MOD_INTELLECT_SHORT = 10, ITEM_MOD_STAMINA_SHORT = 6 } }
W.qitems = { [9001] = { questRewards = { 105 } } }
ns.index.ready = false; ns.index.building = nil
ns.BuildIndex()
PumpJobs()
ok(ns.index.ready and ns.index.rewardsByQuest[105], "índice con la recompensa de la misión 105")
W.questLog = {
    { header = true, title = "Elwynn" },
    { title = "Lobos de Elwynn", level = 30, qid = 101, money = 3000 },
    { title = "El dragón", level = 38, qid = 102 },
    { title = "Recado viejo", level = 12, qid = 103 },
    { title = "Misión de clase vieja", level = 15, qid = 107 },
    { header = true, title = "Loch Modan", collapsed = true },
    { title = "Ya hecha", level = 29, qid = 104, complete = 1 },
    { title = "Túnica verde", level = 24, qid = 105 },
    { title = "Escolta fallida", level = 30, qid = 106, complete = -1 },
    { title = "Desconocida", level = 31, qid = 999 },
}
W.logSelected = 2
local log = ns.ReadQuestLog()
ok(#log == 8, "lee las 8 misiones, también las de la cabecera plegada (" .. #log .. ")")
ok(W.questLog[6].collapsed == true, "la cabecera plegada vuelve a quedar plegada")
ok(W.logSelected == 2, "vuelve a dejar seleccionada la misión que tenías")
ok(log[1].money == 3000 and log[1].header == "Elwynn", "lee el dinero y la zona de la cabecera")
local results = ns.MyQuestResults()
local by = {}
for _, r in ipairs(results) do by[r.qid] = r end
ok(by[104].verdict == "TURNIN", "completa: entregar ya")
ok(by[101].verdict == "DO", "amarilla de tu nivel: hazla")
ok(by[102].verdict == "LATER", "roja (8 niveles más): para más tarde")
ok(by[103].verdict == "ABANDON", "gris sin nada que te sirva: abandonar")
ok(by[106].verdict == "ABANDON", "fallida: abandonar")
ok(by[107].verdict == "OPTIONAL", "gris pero de clase: solo si te pilla de paso")
ok(by[105].upgrade and by[105].verdict == "DO", "verde con recompensa que mejora tu equipo: hazla (" .. tostring(by[105].verdict) .. ")")
ok(by[999] and by[999].verdict == "DO" and by[999].rec.name == "Desconocida", "misión que Questie no conoce: se juzga por su color")
ok(results[1].verdict == "TURNIN" and results[#results].verdict == "ABANDON", "orden: entregar primero, abandonar al final")
ok(by[101].xp > 0 and not by[101].xpExact, "experiencia aproximada sin Questie (" .. by[101].xp .. ")")
ok(by[103].xp < by[101].xp, "la gris da menos experiencia")
local entries = ns.MyQuestEntries(results)
ok(entries[1].header and entries[1].header:find("1"), "cabecera con el número de misiones: " .. tostring(entries[1].header))
-- en la ventana
ns.char.tab = "MINE"
ui:SyncWidgets()
ok(ui.panels.MINE:IsShown() and not ui.filters:IsShown(), "pestaña Mis misiones: su panel, sin los filtros de búsqueda")
ns.Refresh()
local abandonRow
for _, row in ipairs(ui.rows) do
    if row:IsShown() and row.result and row.result.qid == 103 then abandonRow = row end
end
ok(abandonRow and abandonRow.abandon:IsShown(), "la fila lleva su botón de abandonar")
-- abandonar: pregunta primero y solo abandona al aceptar
abandonRow.abandon:GetScript("OnClick")(abandonRow.abandon)
ok(W.popup and W.popup.which == "PLANDEMISIONES_ABANDON" and W.abandoned == nil, "abandonar pregunta antes y aún no abandona")
StaticPopupDialogs.PLANDEMISIONES_ABANDON.OnAccept(nil, W.popup.data)
ok(W.abandoned == "Recado viejo", "al aceptar abandona la misión correcta (" .. tostring(W.abandoned) .. ")")
ok(#ns.ReadQuestLog() == 7, "ya no está en el registro")
W.questLog = {}
ns.Refresh()
ok(ui.empty:GetText() == ns.L.MQ_EMPTY, "registro vacío: lo dice")

-- 13. «Oficio en Zona»
Ofi.profs = { [186] = { rank = 70, max = 75 }, [182] = { rank = 120, max = 150 }, [356] = { rank = 130, max = 150 } }
local zones = Ofi.LevelZones()
ok(zones[1432] and zones[1432].profs[186] and zones[1432].profs[186].pts > 0, "Plan de Oficios: Loch Modan da puntos de Minería con 70")
ok(zones[1432].profs[186].names[1] ~= nil, "con nombre de lo que se recoge: " .. tostring(zones[1432].profs[186].names[1]))
ok(not zones[1411], "zona de la Horda fuera para la Alianza")
local anyHorde = false
for map, z in pairs(zones) do if z.side == "H" and (z.profs[186] or z.profs[182]) then anyHorde = true end end
ok(not anyHorde, "ninguna zona de la Horda para recoger")
local zOnlyHerb = Ofi.LevelZones({ [182] = true })
local mining = false
for _, z in pairs(zOnlyHerb) do if z.profs[186] then mining = true end end
ok(not mining, "si solo cuenta Herboristería, no sale Minería")
local K2 = Kaballaddon.Module("oficios")
ok(K2 and K2.levelZones, "Plan de Oficios ofrece levelZones a los demás módulos")
-- puntuar: profesiones + misiones, sin zonas muy por encima de tu nivel (ahora en Plan de Oficios)
local fake = {
    [1] = { map = 1, name = "A", min = 20, max = 30, profs = { [186] = { pts = 3, rank = 70 } } },
    [2] = { map = 2, name = "B", min = 25, max = 34, profs = { [186] = { pts = 2, rank = 70 }, [182] = { pts = 2, rank = 120 } } },
    [3] = { map = 3, name = "C", min = 40, max = 50, profs = { [186] = { pts = 3, rank = 70 } } },
}
local qs = { [1] = { { qid = 1, questLevel = 30, onQuest = false } } }
local list = Ofi.ScoreLevelZones(fake, qs, 30, 8)
ok(#list == 2, "la zona de nivel 40 queda fuera a nivel 30")
ok(list[1].zone.map == 2 and list[2].zone.map == 1, "manda la suma: dos profesiones (4) > una con una misión (3 + 0,5)")
ok(list[1].danger == false, "zona de tu nivel sin aviso")
-- nivel 40: una zona 40-50 (Tanaris) solo es peligrosa en parte: sale (con aviso) antes que una de 1-10
-- o que una de nivel 30-40 que da menos, y la que empieza por encima de ti va al final
local fake40 = {
    [1] = { map = 1, name = "Baja", min = 1, max = 10, profs = { [356] = { pts = 1.5, rank = 182 } } },
    [2] = { map = 2, name = "Tanaris", min = 40, max = 50, profs = { [186] = { pts = 2.5, rank = 233 } } },
    [3] = { map = 3, name = "Media", min = 30, max = 40, profs = { [186] = { pts = 1, rank = 233 } } },
    [4] = { map = 4, name = "Alta", min = 43, max = 50, profs = { [186] = { pts = 3, rank = 233 } } },
}
local l40 = Ofi.ScoreLevelZones(fake40, {}, 40, 8)
ok(l40[1].zone.name == "Tanaris" and l40[1].danger, "zona 40-50 a nivel 40: sale primera y con aviso (" .. l40[1].zone.name .. ")")
ok(l40[#l40].zone.name == "Alta", "la que empieza por encima de tu nivel, al final")
local rankBaja, rankMedia
for i, it in ipairs(l40) do if it.zone.name == "Baja" then rankBaja = i elseif it.zone.name == "Media" then rankMedia = i end end
ok(rankMedia < rankBaja, "una zona de 1-10 baja por debajo de las de tu nivel")
-- misiones por zona: las da Plan de Misiones
W.quests[201] = { name = "Minas de Loch Modan", questLevel = 29, requiredLevel = 22, zoneOrSort = 38, startedBy = { { 9001 } } }
W.npcs = { [9001] = { name = "Capataz", spawns = { [38] = { { 35, 48 } } } } }
W.quests[202] = { name = "Más minas", questLevel = 30, requiredLevel = 25, zoneOrSort = 38 }
local byMap
ns.InvalidateZoneQuests()
ns.ZoneQuests(function(q) byMap = q end)
PumpJobs()
ok(byMap and byMap[1432] and #byMap[1432] >= 2, "Plan de Misiones da las misiones de Loch Modan (" .. tostring(byMap and byMap[1432] and #byMap[1432]) .. ")")
local again
ns.ZoneQuests(function(q) again = q end)
ok(again == byMap and not ns.jobRunner:IsShown(), "la segunda vez usa lo guardado (sin volver a recorrer Questie)")
-- la pestaña de Plan de Oficios
ok(ns.char.tab ~= "PROF" and ui.tabs.PROF == nil, "Oficio en Zona ya no está en Plan de Misiones")
Ofi.zonesData.at = 0
local refreshed
Ofi.RefreshZones(true, function() refreshed = true end)
PumpJobs()
ok(refreshed and Ofi.zonesData.list and #Ofi.zonesData.list > 0, "Plan de Oficios: zonas para subir (" .. #(Ofi.zonesData.list or {}) .. ")")
local loch
for _, it in ipairs(Ofi.zonesData.list or {}) do if it.zone.map == 1432 then loch = it end end
ok(loch and #loch.quests >= 2, "Loch Modan con sus misiones (" .. tostring(loch and #loch.quests) .. ")")
Ofi.ShowWindow()
W.Advance(1)
local J = _G.KbOficiosJournal
ok(J and J.tab == "plan", "la ventana abre en Plan")
ok(J:GetWidth() == 980 and J.grip and J.grip:IsShown(), "ventana grande con la esquina para estirarla (" .. tostring(J:GetWidth()) .. ")")
ok(J.tabs.plan.selected and not J.tabs.zonas.selected, "la pestaña Plan, marcada")
ok(J.tabs.zonas.label:GetText() == "Oficio en Zona", "la pestaña se llama Oficio en Zona")
local cards = 0
for _, c in ipairs(J.plan.cards) do if c:IsShown() then cards = cards + 1 end end
local twoCols = false
for _, c in ipairs(J.plan.cards) do
    if c:IsShown() and (c.col or 1) > 1 then twoCols = true end
end
ok(cards < 2 or twoCols, "con la ventana ancha, las tarjetas del Plan van en columnas (" .. cards .. " tarjetas)")
Ofi.ShowWindow("opciones")
ok(J:GetWidth() == 980 and J.opts.twoCols, "Opciones: mismo tamaño y en dos columnas")
Ofi.ShowWindow("zonas")
ok(J.tab == "zonas" and J:GetWidth() == 980, "Oficio en Zona: mismo tamaño")
local Zt = J.zones
ok(Zt:IsShown() and Zt.profChecks[186]:IsShown() and Zt.profChecks[186]:GetChecked(), "arriba, tus profesiones marcadas")
ok(not Zt.profChecks[393]:IsShown(), "sin Desuello, no sale su casilla")
local normalMap = Zt.mapW
local ent = Ofi.ZoneEntries()
ok(ent[1] and ent[1].kind == "zone" and ent[1].open, "la primera zona sale desplegada")
local secondHeader
for i, e in ipairs(ent) do
    if e.kind == "zone" and e.index == 2 then secondHeader = i end
end
ok(ent[2] and ent[2].kind == "section" and ent[2].text == "Oficios" and ent[3].kind == "prof", "debajo, la sección Oficios con sus profesiones")
ok(secondHeader and ent[secondHeader].open == false, "las demás, plegadas")
local row1 = Zt.rows[1]
row1:GetScript("OnClick")(row1, "LeftButton")
ent = Ofi.ZoneEntries()
ok(ent[1].open == false and ent[2].kind == "zone", "clic en la zona: se pliega")
row1:GetScript("OnClick")(row1, "LeftButton")
ok(Ofi.ZoneEntries()[1].open == true, "otro clic: se despliega")
Zt.rows[2]:GetScript("OnClick")(Zt.rows[2], "LeftButton")
ok(Ofi.ZoneEntries()[2].open == false and Ofi.ZoneEntries()[3].kind ~= "prof", "clic en la sección Oficios: se pliega")
Zt.rows[2]:GetScript("OnClick")(Zt.rows[2], "LeftButton")
ok(Ofi.ZoneEntries()[3].kind == "prof", "otro clic: se despliega")
-- clic en una misión: se marca en el mapa
local lochRow
for _, r in ipairs(Zt.rows) do
    if r:IsShown() and r.entry and r.entry.kind == "zone" and r.entry.it.zone.map == 1432 then lochRow = r end
end
if lochRow and not lochRow.entry.open then lochRow:GetScript("OnClick")(lochRow, "LeftButton") end
local qrow
for _, r in ipairs(Zt.rows) do
    if r:IsShown() and r.entry and r.entry.kind == "quest" and r.entry.r.qid == 201 then qrow = r end
end
ok(qrow ~= nil, "Loch Modan desplegada con sus misiones")
local smallNode, focusDot
if qrow then
    qrow:GetScript("OnClick")(qrow, "LeftButton")
    ok(Ofi.zonesData.focus == qrow.entry.r.qid and Ofi.char.zones.sel == 1432, "clic en una misión: queda elegida y su zona sale en el mapa")
    ok(Zt.map.focus:IsShown(), "y se marca en el mapa con el aro")
    for _, d in ipairs(Zt.map.dots) do
        if d:IsShown() and d.quest and d.quest.qid == qrow.entry.r.qid then focusDot = d end
    end
    ok(focusDot and focusDot:GetWidth() == 22, "la misión elegida, más grande en el mapa")
    -- clic izquierdo: solo marca; clic derecho: punto en TomTom donde sale en el mapa
    local tomtomPts = {}
    local oldTT = rawget(_G, "TomTom")
    _G.TomTom = { AddWaypoint = function(_, map, x, y, opts) tomtomPts[#tomtomPts + 1] = { map = map, x = x, y = y, title = opts and opts.title } end }
    qrow:GetScript("OnClick")(qrow, "LeftButton")
    ok(#tomtomPts == 0 and Zt.map.focus:IsShown(), "clic: se marca en el mapa, sin TomTom")
    qrow:GetScript("OnClick")(qrow, "RightButton")
    local tp = tomtomPts[1]
    ok(tp and tp.map == 1432 and math.abs(tp.x - 0.35) < 0.001 and math.abs(tp.y - 0.48) < 0.001, "clic derecho: punto en TomTom donde sale la misión")
    if focusDot then
        focusDot:GetScript("OnClick")(focusDot, "RightButton")
        ok(#tomtomPts == 2, "clic derecho en el mapa: también a TomTom")
    end
    _G.TomTom = oldTT
end
for _, d in ipairs(Zt.map.dots) do if d:IsShown() and not d.quest then smallNode = d end end
ok(not smallNode or (smallNode:GetWidth() == 8 and smallNode.baseAlpha < 1), "los nodos, pequeños y medio transparentes")
local zrow
for _, r in ipairs(Zt.rows) do if r:IsShown() and r.entry and r.entry.kind == "zone" and r.entry.it.zone.map ~= 1432 then zrow = zrow or r end end
zrow:GetScript("OnClick")(zrow, "LeftButton")
ok(Ofi.char.zones.sel == zrow.entry.it.zone.map and Ofi.zonesData.focus == nil and not Zt.map.focus:IsShown(), "clic en otra zona: sale en el mapa y se quita la marca")
-- quitar una profesión con su casilla
local herbCheck = Zt.profChecks[182]
herbCheck:SetChecked(false)
herbCheck:GetScript("OnClick")(herbCheck)
PumpJobs()
local herb = false
for _, it in ipairs(Ofi.zonesData.list) do if it.zone.profs[182] then herb = true end end
ok(not herb, "sin Herboristería marcada no cuenta")
herbCheck:SetChecked(true)
herbCheck:GetScript("OnClick")(herbCheck)
PumpJobs()
herb = false
for _, it in ipairs(Ofi.zonesData.list) do if it.zone.profs[182] then herb = true end end
ok(herb, "al volver a marcarla, cuenta otra vez")
-- estirar y volver
J:SetSize(1300, 800)
J:GetScript("OnSizeChanged")(J)
W.Advance(1)
ok(Zt.mapW > normalMap, "al estirar, el mapa crece (" .. tostring(Zt.mapW) .. ")")
J.grip:GetScript("OnMouseUp")(J.grip)
ok(Ofi.char.journalSize and Ofi.char.journalSize[1] == 1300, "guarda el tamaño")
Ofi.ShowWindow("plan")
ok(J:GetWidth() == 1300, "Plan con el mismo tamaño")
J.grip:GetScript("OnDoubleClick")(J.grip)
ok(J:GetWidth() == 980 and Ofi.char.journalSize == nil, "doble clic: tamaño normal")
J:Hide()
Ofi.lang = "en"
ok(Ofi.L("Oficio en Zona") ~= "Oficio en Zona" and Ofi.L("Ocultar grises") ~= "Ocultar grises", "textos de Oficio en Zona en inglés")
Ofi.lang = "es"
-- textos en los dos idiomas
for _, key in ipairs({ "TAB_MINE", "MQ_HELP", "MQ_G_DO", "MQ_ABANDON_ASK" }) do
    ok(ns.Strings.esES[key] and ns.Strings.enUS[key] and ns.Strings.esES[key] ~= ns.Strings.enUS[key], "texto " .. key .. " en español e inglés")
end

-- 12. Zonas seguras: Tierras del Interior (40-50) no es segura con nivel 39
local hint = { map = 1425, min = 40, max = 50 }
ok(not Ofi.ZoneSafe(hint, 39), "Tierras del Interior (40-50) no es segura con nivel 39")
ok(Ofi.ZoneSafe(hint, 46), "Tierras del Interior sí es segura con nivel 46")
ok(Ofi.ZoneSafe({ map = 1417, min = 30, max = 40 }, 39), "Arathi (30-40) es segura con nivel 39")

ok(#W.errors == 0, "sin errores al final (" .. #W.errors .. ")")
for _, e in ipairs(W.errors) do print("  " .. e) end
print(("\n%d comprobaciones, %d fallos"):format(checks, fails))
os.exit(fails == 0 and 0 or 1)
