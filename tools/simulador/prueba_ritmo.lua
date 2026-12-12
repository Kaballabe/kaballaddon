-- Prueba del ritmo por hora de Plan de Oficios: texlua tools/simulador/prueba_ritmo.lua
local HERE = (arg[0]:match("(.*[/\\])") or "./")
package.path = HERE .. "?.lua;" .. package.path
local W = require("wow")
local ROOT = arg[1] or (HERE .. "../../AddOns")
local fails, checks = 0, 0
local function ok(cond, msg)
    checks = checks + 1
    if not cond then fails = fails + 1; print("FALLO: " .. msg) else print("ok   " .. msg) end
end

W.class, W.race, W.level, W.map = "WARRIOR", "Human", 50, 1416
W.Load(ROOT, "Kaballaddon")
local Ofi = W.Load(ROOT, "Kaballaddon_Oficios")
W.Fire("PLAYER_LOGIN"); W.Fire("PLAYER_ENTERING_WORLD", true, false)
W.Advance(30)
ok(#W.errors == 0, "carga sin errores")

local WINTER, GROMS = 3819, 8846       -- Invernalia (Alterac), Gromsanguina (Desolace)
local ALTERAC, DESOLACE = 1416, 1443
Ofi.char.mode, Ofi.char.zoneMode = "oro", "seguro"
Ofi.profs = { [182] = { rank = 290, max = 300 } }
-- precios: la Gromsanguina vale el triple
Ofi.SellValue = function(id) if id == WINTER then return 3000 elseif id == GROMS then return 9000 end return nil end

local function Herb()
    Ofi.BuildPlan()
    for _, e in ipairs(Ofi.plan) do if e.line == 182 then return e end end
end
local function Show(e)
    print("      -> " .. tostring(e.short))
    for _, l in ipairs(e.lines) do if l:find("Ritmo") or l:find("Medido") or l:find("Estimado") then print("         " .. l) end end
end

-- 1. Sin datos: estimación por zona (con tope) repartida por los puntos de cada planta
local function Est(map, key)
    local P, pk = 0, 0
    for _, n in pairs(Ofi.db.nodes[map] or {}) do
        local info = Ofi.NodeInfo(n.k)
        if info and info.prof == 182 and (info.skill or 1) <= 290 then
            P = P + 1
            if n.k == key then pk = pk + 1 end
        end
    end
    return Ofi.RatePrior(P) * pk / math.max(1, P), P, pk
end
local w, P1, k1 = Est(ALTERAC, WINTER)
local g, P2, k2 = Est(DESOLACE, GROMS)
print(("      Alterac: %d de %d puntos son Invernalia · Desolace: %d de %d son Gromsanguina"):format(k1, P1, k2, P2))
ok(w > g, ("estimación: Invernalia en Alterac %.1f/h, Gromsanguina en Desolace %.1f/h"):format(w, g))
local e = Herb()
Show(e)
ok(e.rateHours == 0, "sin medir: dice que es estimado")
ok((e.rate or 0) <= 36, ("estimación con tope realista: %.0f nodos/h en la zona"):format(e.rate or 0))

-- 2. Medir: 1 h en Desolace con 3 Gromsanguinas y 1 h en Alterac con 16 Invernalias
local function Farm(map, key, n, minutes)
    W.map = map
    local step = minutes * 60 / n
    for i = 1, n do
        Ofi.RateGather(map, key, 182)
        W.Advance(step)
    end
end
-- planta escasa, una cada 20 min, y el plan te tiene en Desolace: el rato buscando también cuenta
local realPlan = Ofi.PlanZoneFor
Ofi.PlanZoneFor = function() return DESOLACE end
Farm(DESOLACE, GROMS, 3, 60)
W.Advance(45 * 60)          -- sin recoger más: la sesión se cierra
Ofi.PlanZoneFor = realPlan
local hD = Ofi.RateHours(DESOLACE, 182)
ok(hD > 0.95 and hD < 1.75, ("Desolace: %.2f h medidas para 3 Gromsanguinas (una cada 20 min)"):format(hD))
Farm(ALTERAC, WINTER, 16, 60)
W.Advance(15 * 60)
local rg = Ofi.NodeRate(DESOLACE, GROMS, 182, g)
local rw = Ofi.NodeRate(ALTERAC, WINTER, 182, w)
ok(rg < 3.5, ("Gromsanguina medida: %.1f/h (3 en una hora)"):format(rg))
print(("      horas Alterac %.2f"):format(Ofi.RateHours(ALTERAC, 182)))
ok(rw > 9, ("Invernalia medida: %.1f/h (16 en una hora)"):format(rw))
e = Herb()
Show(e)
ok(e.zone == ALTERAC, "en oro elige Alterac: 16 Invernalias por hora dan más que 3 Gromsanguinas aunque valgan el triple")
ok(e.rateHours and e.rateHours > 0.5, "dice que es medido")

-- 3. En grifo o fuera de la zona no cuenta
local before = Ofi.RateHours(ALTERAC, 182)
_G.UnitOnTaxi = function() return true end
W.map = ALTERAC
Ofi.RateGather(ALTERAC, WINTER, 182)
W.Advance(5 * 60)
_G.UnitOnTaxi = nil
ok(Ofi.RateHours(ALTERAC, 182) - before < 0.02, "en grifo no se suma tiempo")
W.map = DESOLACE
W.Advance(5 * 60)
ok(Ofi.RateHours(ALTERAC, 182) - before < 0.02, "al cambiar de zona se deja de contar")

-- 4. Compartir: lo que manda uno lo recibe otro
W.sent = {}
local n = Ofi.RateShare()
ok(n >= 1, "se comparte con la hermandad (" .. n .. " mensajes)")
local msg
for _, m in ipairs(W.sent) do if tostring(m[2]):sub(1, 2) == "R\t" then msg = m[2] end end
ok(msg and #msg <= 250, "mensaje R de menos de 250 caracteres: " .. tostring(msg))
local f = {}
for x in (msg .. "\t"):gmatch("(.-)\t") do f[#f + 1] = x end
local mine = Ofi.RateHours(ALTERAC, 182)
Ofi.Net.handlers.R("Compañero", f[2], f[3])
ok(math.abs(Ofi.RateHours(ALTERAC, 182) - 2 * mine) < 0.1, ("lo del compañero se suma: %.2f h -> %.2f h"):format(mine, Ofi.RateHours(ALTERAC, 182)))
Ofi.Net.handlers.R("Compañero", f[2], f[3])
ok(math.abs(Ofi.RateHours(ALTERAC, 182) - 2 * mine) < 0.1, "el mismo envío dos veces no cuenta doble")
Ofi.Net.handlers.R("Raro", "x", "basura;1:2;zz:zz:zz:zz=zz")
ok(#W.errors == 0, "un mensaje mal formado no rompe nada")

-- 5. Lo viejo pesa menos: a los 14 días, la mitad
local h0 = Ofi.RateHours(ALTERAC, 182)
W.now = W.now + 14 * 86400   -- dos semanas después (sin pasar por los temporizadores)
local h1 = Ofi.RateHours(ALTERAC, 182)
ok(math.abs(h1 - h0 / 2) < 0.05, ("a los 14 días cuenta la mitad: %.2f h -> %.2f h"):format(h0, h1))

-- 6. Subir: puntos por hora
Ofi.char.mode = "subir"
e = Herb()
Show(e)
ok(e.short ~= nil and e.lines[1] ~= nil, "en subir también sale el ritmo")

-- 7. Informe e inglés
Ofi.Report()
W.Advance(1)
Kaballaddon.SetLanguage("en")
e = Herb()
local en = false
for _, l in ipairs(e.lines) do if l:find("Pace") then en = true end end
ok(en, "en inglés: «Pace»")

ok(#W.errors == 0, "sin errores (" .. #W.errors .. ")")
for _, x in ipairs(W.errors) do print("  " .. x) end
print(("\n%d comprobaciones, %d fallos"):format(checks, fails))
os.exit(fails == 0 and 0 or 1)
