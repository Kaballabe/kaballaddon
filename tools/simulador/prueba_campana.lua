-- Campana de Plan de Equipo. Uso: lua5.1 tools/simulador/prueba_campana.lua [AddOns]
local HERE = (arg[0]:match("(.*[/\\])") or "./")
package.path = HERE .. "?.lua;" .. package.path
local W = require("wow")
local ROOT = arg[1] or (HERE .. "../../AddOns")
local fails, checks = 0, 0
local function ok(cond, msg)
    checks = checks + 1
    if not cond then fails = fails + 1; print("FALLO: " .. msg) else print("ok   " .. msg) end
end
local near, asked, sounds, always = {}, {}, 0, false
TargetUnit = function(name)
    asked[#asked + 1] = name
    if always or near[name] then W.Fire("ADDON_ACTION_FORBIDDEN", "PlanDeEquipo", "TargetUnit()") end
end
PlaySound = function() sounds = sounds + 1 end
local inside = false
IsInInstance = function() return inside end
local function Count(n) local c = 0; for _, a in ipairs(asked) do if a == n then c = c + 1 end end return c end

for _, f in ipairs({ "Kaballaddon", "PlanDeMisiones", "PlanDeMazmorra", "PlanDeEquipo" }) do W.Load(ROOT, f) end
W.Fire("PLAYER_LOGIN")
W.Fire("PLAYER_ENTERING_WORLD", true, false)
W.Advance(10)
local ns = PlanDeMisiones
local E, B = ns.Equipo, ns.Equipo.Bell
ns.NGet = function(id, k) return k == "name" and ({ [7] = "Rasgon", [8] = "Lobo" })[id] or nil end
local rare = { id = 7, name = "Rasgon", rank = 4 }

ok(#asked == 0, "sin campanas no se pregunta nada")
B.Cycle({ id = 8, name = "Lobo", rank = 0 })
ok(not B.Seconds(8), "un bicho normal no lleva campana")
B.Cycle(rare) ok(B.Seconds(7) == 10, "primer clic: 10 s")
asked = {} W.Advance(60)
ok(Count("Rasgon") >= 5 and Count("Rasgon") <= 7, "pregunta cada 10 s: " .. Count("Rasgon"))
ok(sounds == 0, "si no está, no suena")
B.Cycle(rare) ok(B.Seconds(7) == 5, "segundo clic: 5 s")
asked = {} W.Advance(60)
ok(Count("Rasgon") >= 10 and Count("Rasgon") <= 13, "pregunta cada 5 s: " .. Count("Rasgon"))
near.Rasgon = true W.Advance(10)
ok(sounds == 3, "aparece: suena tres veces: " .. sounds)
W.Advance(300) ok(sounds == 3, "mientras siga ahí (o su cadáver) no repite")
near.Rasgon = nil W.Advance(130) near.Rasgon = true W.Advance(10)
ok(sounds == 6, "vuelve a salir: suena otra vez: " .. sounds)
asked = {} W.combat = true W.Advance(30) ok(#asked == 0, "en combate no busca") W.combat = false
inside = true W.Advance(30) ok(#asked == 0, "en mazmorra tampoco") inside = false
SlashCmdList.PLANDEEQUIPO("campana prueba Rasgon")
ok(asked[#asked] == "Rasgon", "la prueba respeta las mayúsculas")

-- el botón
local row = CreateFrame("Button"); row.entry = { npc = rare }
local btn = B.CreateButton(row, function() end)
btn:Update(rare) ok(btn:IsShown() and btn.sec:GetText() == "5", "el botón enseña los segundos")
btn._scripts.OnClick(btn) ok(not B.Seconds(7), "tercer clic: apagada")
btn:Update({ id = 8, rank = 0 }) ok(not btn:IsShown(), "sin botón en bichos normales")
btn:Update(nil) ok(not btn:IsShown(), "ni en filas sin bicho")
asked = {} W.Advance(30) ok(#asked == 0, "apagada no pregunta")

-- cliente que responde a cualquier nombre
B.works, always = nil, true
B.Cycle(rare) ok(not B.Seconds(7), "si el juego responde a todo, no se enciende")
ok(#W.errors == 0, "sin errores" .. (W.errors[1] and (": " .. W.errors[1]) or ""))
print(("%d comprobaciones, %d fallos"):format(checks, fails))
os.exit(fails == 0 and 0 or 1)
