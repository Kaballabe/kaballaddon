-- Prueba de «otras zonas» de Plan de Oficios: texlua tools/simulador/prueba_zonas.lua
-- Recolección, desuello y pesca ofrecen varias zonas (por si en la mejor hay mucha gente);
-- la rueda o Ctrl+clic en el recuadro y el botón del diario cambian de una a otra.
local HERE = (arg[0]:match("(.*[/\\])") or "./")
package.path = HERE .. "?.lua;" .. package.path
local W = require("wow")
local ROOT = arg[1] or (HERE .. "../../AddOns")
local fails, checks = 0, 0
local function ok(cond, msg)
    checks = checks + 1
    if not cond then fails = fails + 1; print("FALLO: " .. msg) else print("ok   " .. msg) end
end

W.class, W.race, W.level, W.map = "WARRIOR", "Human", 22, 1429   -- Elwynn
W.Load(ROOT, "Kaballaddon")
local Ofi = W.Load(ROOT, "Kaballaddon_Oficios")
W.Fire("PLAYER_LOGIN"); W.Fire("PLAYER_ENTERING_WORLD", true, false)
W.Advance(60)   -- que carguen los sitios de desuello
ok(#W.errors == 0, "carga sin errores")

Ofi.char.mode, Ofi.char.zoneMode = "subir", "seguro"
Ofi.profs = { [182] = { rank = 100, max = 150 }, [393] = { rank = 100, max = 150 }, [356] = { rank = 130, max = 150 } }
local function Entry(line)
    Ofi.BuildPlan()
    for _, e in ipairs(Ofi.plan) do if e.line == line then return e end end
end
local function Names(e)
    local t = {}
    for i, m in ipairs(e.altMaps or {}) do t[i] = Ofi.MapName(m) end
    return table.concat(t, ", ")
end
local function HasList(e, title)
    for _, l in ipairs(e.tip and e.tip.lists or {}) do if l.title == title and #l.items > 0 then return l end end
end
local function HasLine(e, pat)
    for _, l in ipairs(e.lines or {}) do if l:find(pat, 1, true) then return true end end
end

-- 1. Herboristería: varias zonas, la mejor primero, todas seguras para nivel 22
local e = Entry(182)
print("      herboristería: " .. Names(e))
ok(e.altMaps and #e.altMaps >= 2 and #e.altMaps <= 4, ("herboristería: %d zonas para elegir"):format(e.altMaps and #e.altMaps or 0))
ok(e.altIdx == 1 and e.zone == e.altMaps[1], "por defecto, la mejor")
local seen, dup = {}, false
for _, m in ipairs(e.altMaps) do if seen[m] then dup = true end; seen[m] = true end
ok(not dup, "sin zonas repetidas")
local allSafe = true
for _, c in ipairs(e.alts) do if not c.z.learned and not Ofi.ZoneSafe(c.z, 22) then allSafe = false end end
ok(allSafe, "en modo seguro, todas las opciones son de tu nivel")
local best = e.alts[1].pts
local allGood = true
for _, c in ipairs(e.alts) do if c.pts < best * 0.2 then allGood = false end end
ok(allGood, "ninguna opción da menos de una quinta parte que la mejor")
local l = HasList(e, "Otras zonas, por si hay mucha gente")
ok(l and #l.items == #e.altMaps - 1, "la ficha enseña las otras zonas")
ok(l and l.items[1].right and l.items[1].right:find("puntos/h"), "con lo que dan por hora: " .. tostring(l and l.items[1].right))
ok(HasLine(e, "Otras zonas:"), "y el diario también")
ok(not e.short:find("/%d"), "la línea corta no marca nada si vas a la mejor")

-- 2. Elegir la segunda zona
local second = e.altMaps[2]
ok(Ofi.CycleZone(e, 1), "cambiar de zona")
ok(Ofi.char.altZone[182] and Ofi.char.altZone[182].map == second, "se guarda la elegida")
e = Entry(182)
ok(e.altIdx == 2 and e.zone == second, "el plan te manda a la segunda: " .. Ofi.MapName(second))
ok(e.target and e.target.map == second, "la flecha va a la segunda")
ok(e.short:find("(2/", 1, true), "la línea corta lo marca: " .. e.short)
ok(HasLine(e, "Has elegido esta zona"), "el diario dice que la has elegido tú")
l = HasList(e, "Otras zonas, por si hay mucha gente")
ok(l and l.items[1].text:find("(la mejor)", 1, true), "entre las otras sale la mejor, marcada")
ok(Ofi.PlanZoneFor(182) == second, "el ritmo se mide en la zona elegida")

-- 3. Hacia atrás vuelve a la mejor y se borra la elección
ok(Ofi.CycleZone(e, -1), "rueda hacia arriba")
ok(Ofi.char.altZone[182] == nil, "volver a la mejor borra la elección")
e = Entry(182)
ok(e.altIdx == 1, "otra vez la mejor")

-- 4. Dar la vuelta: desde la mejor hacia atrás va a la última
Ofi.CycleZone(e, -1)
e = Entry(182)
ok(e.altIdx == #e.altMaps, "desde la mejor, hacia atrás, la última")

-- 5. Caduca a las 3 horas
Ofi.char.altZone[182].t = time() - Ofi.ALT_TTL - 5
e = Entry(182)
ok(e.altIdx == 1 and Ofi.char.altZone[182] == nil, "a las 3 horas vuelve sola a la mejor")

-- 6. Si la zona elegida ya no está entre las opciones, la mejor
Ofi.char.altZone[182] = { map = 999999, t = time() }
e = Entry(182)
ok(e.altIdx == 1, "zona elegida que ya no vale: la mejor")
Ofi.char.altZone[182] = nil

-- 7. El recuadro: ficha con la pista, rueda y Ctrl+clic
Ofi.Refresh()
local row
for i = 1, 12 do
    local r = _G["KbOficiosRow" .. i]
    if r and r.entry and r.entry.line == 182 then row = r end
end
ok(row ~= nil, "fila de Herboristería en el recuadro")
if row then
    local said
    local add = GameTooltip.AddLine
    GameTooltip.AddLine = function(self, t, ...) if t and tostring(t):find("Ctrl+clic", 1, true) then said = t end; return add(self, t, ...) end
    Ofi.RowTooltip(row)
    GameTooltip.AddLine = add
    ok(said and said:find("otra zona (1 de", 1, true), "la ficha explica la rueda: " .. tostring(said))
    local wheel = row:GetScript("OnMouseWheel")
    ok(wheel ~= nil, "la fila escucha la rueda")
    if wheel then
        wheel(row, -1)
        ok(row.entry and row.entry.line == 182 and row.entry.altIdx == 2, "rueda hacia abajo: la segunda zona")
        wheel(row, 1)
        ok(row.entry and row.entry.altIdx == 1, "rueda hacia arriba: otra vez la mejor")
    end
    _G.IsControlKeyDown = function() return true end
    local click = row:GetScript("OnClick")
    if click then click(row, "LeftButton", false) end
    _G.IsControlKeyDown = function() return false end
    ok(row.entry and row.entry.altIdx == 2, "Ctrl+clic: la siguiente zona")
    Ofi.char.altZone[182] = nil
end

-- 8. Desuello
e = Entry(393)
print("      desuello: " .. Names(e))
ok(e.altMaps and #e.altMaps >= 2, ("desuello: %d zonas"):format(e.altMaps and #e.altMaps or 0))
local sl = HasList(e, "Otras zonas, por si hay mucha gente")
ok(sl and sl.items[1].right and sl.items[1].right:find("bichos"), "con cuántos bichos hay: " .. tostring(sl and sl.items[1].right))
local unsafe = false
for _, zz in ipairs(e.alts) do if zz.unsafe then unsafe = true end end
ok(not unsafe, "desuello en modo seguro: ninguna zona peligrosa")
local s2 = e.altMaps[2]
Ofi.CycleZone(e, 1)
e = Entry(393)
ok(e.zone == s2 and e.target and e.target.map == s2, "desuello: la flecha va al mejor sitio de la zona elegida")
Ofi.char.altZone[393] = nil

-- 9. Pesca
e = Entry(356)
print("      pesca: " .. Names(e))
ok(e.altMaps and #e.altMaps >= 2, ("pesca: %d zonas"):format(e.altMaps and #e.altMaps or 0))
local f2 = e.altMaps and e.altMaps[2]
if f2 then
    Ofi.CycleZone(e, 1)
    e = Entry(356)
    ok(e.zone == f2, "pesca: la zona elegida")
    Ofi.char.altZone[356] = nil
end

-- 10. Lo que no es de zona no se toca
Ofi.profs[197] = { rank = 50, max = 75 }
e = Entry(197)
ok(not Ofi.HasAltZones(e), "Sastrería no tiene otras zonas")

-- 11. Inglés
Ofi.SetLanguage("en")
e = Entry(182)
ok(HasList(e, "Other zones, in case it's crowded"), "en inglés: «Other zones»")
ok(HasLine(e, "Other zones:"), "en inglés, en el diario")
Ofi.SetLanguage("es")

ok(#W.errors == 0, "sin errores (" .. #W.errors .. ")")
for _, er in ipairs(W.errors) do print("   " .. tostring(er)) end
print(("\n%d comprobaciones, %d fallos"):format(checks, fails))
os.exit(fails == 0 and 0 or 1)
