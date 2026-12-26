-- Prueba de Plan de Oficios en el simulador: al pulsar una línea «abre la profesión», se elige la receta.
-- Uso: texlua tools/simulador/prueba_receta.lua  (o lua5.1)
local HERE = (arg[0]:match("(.*[/\\])") or "./")
package.path = HERE .. "?.lua;" .. package.path
local W = require("wow")
local ROOT = arg[1] or (HERE .. "../../AddOns")
local fails, checks = 0, 0
local function ok(cond, msg)
    checks = checks + 1
    if not cond then fails = fails + 1; print("FALLO: " .. msg) else print("ok   " .. msg) end
end

W.Load(ROOT, "Kaballaddon")
local ns = W.Load(ROOT, "Kaballaddon_Oficios")
W.Fire("PLAYER_LOGIN")
W.Advance(5)
local COOK = 185
ns.char.recipes[COOK] = ns.char.recipes[COOK] or {}
ns.char.recipes[COOK]["Rockscale Cod"] = { id = 7755, c = "optimal" }

-- 0. Abrir el mapa: se le pide al juego (C_Map.OpenWorldMap), sin tocar su ventana (bloquearía las bolsas)
do
    local asked, touched
    local oldC, oldG = C_Map.OpenWorldMap, OpenWorldMap
    C_Map.OpenWorldMap = function(m) asked = m end
    _G.OpenWorldMap = function() touched = true end
    ns.OpenMap(1446)
    ok(asked == 1446 and not touched, "el mapa lo abre el juego, no el addon")
    C_Map.OpenWorldMap, _G.OpenWorldMap = oldC, oldG
end

-- 1. Ventana moderna (ProfessionsFrame): al terminar de abrirse vuelve a poner la receta de antes
local selected = 1111
local function Info(id) return { recipeID = id, name = "r" .. id } end
_G.C_TradeSkillUI = {
    GetRecipeInfo = function(id) return Info(id) end,
    GetSelectedRecipeID = function() return selected end,
    GetBaseProfessionInfo = function() return { professionID = COOK, professionName = "Cooking" } end,
}
C_TradeSkillUI.OpenRecipe = function(id) selected = id end
local touched = false      -- llamar a las funciones de la ventana la "mancha" y el juego bloquea las bolsas
local page = { RecipeList = { SelectRecipe = function(_, info) touched = true; selected = info.recipeID end },
    SchematicForm = { GetRecipeInfo = function() return Info(selected) end } }
_G.ProfessionsFrame = CreateFrame("Frame")
ProfessionsFrame.CraftingPage = page
ProfessionsFrame:Show()
ns.pendingSelect = { line = COOK, name = "Rockscale Cod" }
ns.SelectPending(COOK)
ok(selected == 7755, "ventana moderna: elige la receta")
W.Advance(0.2)
selected = 1111            -- la ventana termina de abrirse y pone la de antes
W.Advance(1.5)
ok(selected == 7755, "aunque la ventana la cambie al terminar de abrirse, se vuelve a elegir")
ok(ns.pendingSelect == nil, "la petición se gasta")
ok(not touched, "sin llamar a las funciones de la ventana del juego")

-- 2. Ya abierta: el clic no lanza el hechizo (la cerraría), solo elige
selected = 1111
local row = CreateFrame("Button")
row._attr = {}
row.SetAttribute = function(self, k, v) self._attr[k] = v end
row.GetAttribute = function(self, k) return self._attr[k] end
row.entry = { action = "open", line = COOK, select = { line = COOK, name = "Rockscale Cod" } }
row:SetAttribute("type1", "spell")
ns.HookOpenSelect(row)
row._scripts.PreClick(row, "LeftButton", false)
ok(row:GetAttribute("type1") == nil, "con la profesión abierta no se lanza el hechizo")
ok(selected == 7755, "y elige la receta")
row._scripts.PostClick(row, "LeftButton", false)
ok(row:GetAttribute("type1") == "spell", "después vuelve a quedar listo para abrirla")
ProfessionsFrame:Hide()
W.Advance(3)

-- 3. Ventana clásica (TradeSkillFrame)
_G.C_TradeSkillUI = nil
local list = { "Cocina", "Brilliant Smallfish", "Rockscale Cod", "Longjaw Mud Snapper" }
local chosen
_G.GetNumTradeSkills = function() return #list end
_G.GetTradeSkillInfo = function(i) return list[i], i == 1 and "header" or "optimal" end
_G.SelectTradeSkill = function(i) chosen = i end
_G.TradeSkillFrame_SetSelection = function(i) chosen = i end
ns.pendingSelect = { line = COOK, name = "Rockscale Cod" }
ns.SelectPending(COOK)
W.Advance(1)
ok(chosen == 3, "ventana clásica: elige la receta")

-- 4. Encantamiento (CraftFrame)
_G.GetNumTradeSkills = function() return 0 end
_G.CraftFrame = CreateFrame("Frame")
CraftFrame:Show()
local crafts = { "Enchant Bracer - Minor Health", "Enchant Chest - Minor Mana" }
local craftChosen
_G.GetNumCrafts = function() return #crafts end
_G.GetCraftInfo = function(i) return crafts[i] end
_G.SelectCraft = function(i) craftChosen = i end
ns.pendingSelect = { line = 333, name = "Enchant Chest - Minor Mana" }
ns.SelectPending(333)
W.Advance(1)
ok(craftChosen == 2, "Encantamiento: elige la receta")

-- 5. Rango Experto de Primeros auxilios: se aprende con un libro, no con la instructora
W.level = 37
ns.profs[129] = { rank = 148, max = 150 }
ns.db.places.trainer = ns.db.places.trainer or {}
ns.db.places.trainer[129] = { [1453] = { x = 53, y = 44.7, name = "Shaina Fuller" } }   -- instructora visitada
local info = ns.NextRankInfo(129)
ok(info and info.pt and info.pt.npcName == "Deneb Walker", "Experto de Primeros auxilios: flecha a quien vende el libro ("
    .. tostring(info and info.pt and info.pt.npcName) .. ")")
ok(info and info.pt.map == 1417, "en las Tierras Altas de Arathi")
local text = table.concat(info and info.lines or {}, " ")
ok(not text:find("Instructor:") and text:find("libro"), "la ficha no dice «Instructor», dice el libro")
ns.profs[129] = { rank = 70, max = 75 }
info = ns.NextRankInfo(129)
ok(info and info.pt and not tostring(info.pt.npcName):find("Deneb"), "Oficial (instructor normal): sigue yendo al instructor")

-- 6. Artesano de Cocina: la misión de Dirge pide 225; con 224 aún no se puede
W.level = 40
ns.profs[185] = { rank = 224, max = 225 }
ok(not ns.TrainReady(185), "Cocina 224/225: el libro no se pone verde (la misión pide 225)")
info = ns.NextRankInfo(185)
text = table.concat(info and info.lines or {}, " ")
ok(info.pt and info.pt.npcName == "Dirge Quikcleave" and text:find("225"), "la ficha lleva a Dirge y dice que hace falta 225")
ok(tostring(ns.RankHint(185)):find("225"), "el aviso dice que llegues a 225")
ns.profs[185] = { rank = 225, max = 225 }
ok(ns.TrainReady(185), "Cocina 225/225: ya toca ir a por la misión")

ok(#W.errors == 0, "sin errores (" .. #W.errors .. ")")
print(("\n%d comprobaciones, %d fallos"):format(checks, fails))
os.exit(fails == 0 and 0 or 1)
