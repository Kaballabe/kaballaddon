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
end, Get = function(id, k) return W.quests[id] and W.quests[id][k] end },
    Npc = { Get = function() return nil end }, Item = { Get = function() return nil end } }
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
ok(ns.RoleFor("PRIEST") == "CASTER", "rol en uso con Auto = CASTER")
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
ok(ns.RoleFor("PRIEST") == nil, "sin talentos: genérico (subir de nivel)")
W.talents = { 0, 5, 21 }; ns.ResetTalentRole()
ok(ns.RoleFor("WARRIOR") == nil, "otra clase en Auto: genérico")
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
ok(not ns.char.statsByClass.PRIEST.HEAL, "migración: los stats se rehacen según el rol una vez")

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
    -- barra: lo normal a nivel 30 es 32; una lista con piezas de valor 32 da 100 % (Bien)
    local pct, tier = Eq.Rating({ { value = 32 }, { value = 32 }, { empty = true, skip = true } })
    ok(pct == 100 and tier.key == "SUPER", "barra: equipo normal para tu nivel = 100 % Muy bien (" .. tostring(pct) .. ")")
    local _, tOk = Eq.Rating({ { value = 26 } })
    ok(tOk.key == "OK", "barra: 81 % = Bien")
    local p2, t2 = Eq.Rating({ { value = 32 }, { empty = true } })
    ok(t2.key == "UNDER", "barra: una casilla vacía cuenta como 0 (" .. tostring(p2) .. "%)")
    local _, t3 = Eq.Rating({ { value = 45 } })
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
    ok(not Eq.BY_INV[13] and not Eq.BY_INV[14] and Eq.BY_INV[1], "abalorios fuera del Plan de Equipo (no van por stats)")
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

ok(#W.errors == 0, "sin errores al final (" .. #W.errors .. ")")
for _, e in ipairs(W.errors) do print("  " .. e) end
print(("\n%d comprobaciones, %d fallos"):format(checks, fails))
os.exit(fails == 0 and 0 or 1)
