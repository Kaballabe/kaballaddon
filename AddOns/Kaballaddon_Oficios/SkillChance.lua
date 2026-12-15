-- Kaballaddon · Plan de Oficios: en la ventana de profesiones, al lado de cada receta que da puntos
-- (la de la flechita verde), un «75%» pequeño con la probabilidad de subir un punto al fabricarla.
-- Ratón encima: cuántas veces de media hay que fabricarla por punto y a qué nivel deja de dar puntos.
-- Se apaga en Opciones → Plan («% de subir en la ventana de profesiones»).
local ADDON, ns = ...

-- colores de la ventana del juego: naranja, amarilla, verde
local COLORS = { [0] = { 1, 0.5, 0.25 }, [1] = { 1, 1, 0 }, [2] = { 0.25, 0.75, 0.25 } }

local function On() return ns.char and ns.SettingOn("skillChance") end

-- Tu habilidad en la profesión que está abierta
local function Rank()
    local T = C_TradeSkillUI
    if not (T and T.GetBaseProfessionInfo) then return end
    local ok, base = pcall(T.GetBaseProfessionInfo)
    local s = ok and base and base.skillLevel
    if s and not ns.IsSecret(s) and s > 0 then return s end
end

-- Probabilidad (0 a 1) de subir un punto con habilidad s: segura hasta la amarilla y baja
-- en línea recta hasta 0 en la gris (como en el juego). nil si no conocemos la receta.
function ns.CraftChance(rec, s)
    if not (rec and s) then return nil end
    local y, g = rec.y or 0, rec.g or 0
    if g <= 0 then return nil end
    if y <= 0 or y > g then y = g end
    if s < y then return 1 end
    if s >= g then return 0 end
    return (g - s) / (g - y)
end

-- La probabilidad de una receta de la lista: { ch, gris } o nil si no se pone nada
local function ChanceFor(frame, info)
    if not (info and info.recipeID) or info.learned == false then return end
    if ns.IsSecret(info.recipeID) then return end
    -- solo las que llevan la flechita de «da puntos»
    local arrow = frame.SkillUps
    local diff = info.relativeDifficulty
    if diff ~= nil and ns.IsSecret(diff) then diff = nil end
    if arrow and arrow.IsShown then
        if not arrow:IsShown() then return end
    elseif diff == nil or diff >= 3 then
        return
    end
    local rec = ns.CraftData().bySpell[info.recipeID]
    local ch = ns.CraftChance(rec, Rank())
    -- naranja siempre es seguro, aunque no tengamos la receta en la base
    if diff == 0 then ch = 1 end
    if not ch or ch <= 0 then return end
    return ch, rec and rec.g, diff
end

local function Label(frame)
    local t = frame.kbChance
    if t then return t end
    t = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    local font, _, flags = t:GetFont()
    if font then t:SetFont(font, 9, flags) end
    t:SetPoint("RIGHT", frame, "RIGHT", -6, 0)
    t:SetJustifyH("RIGHT")
    t:SetAlpha(0.85)
    frame.kbChance = t
    return t
end

local function Decorate(frame, node)
    local data = node and type(node) == "table" and node.GetData and node:GetData()
    local info = type(data) == "table" and data.recipeInfo or nil
    local ch, gray, diff
    if On() then ch, gray, diff = ChanceFor(frame, info) end
    frame.kbChanceInfo = ch and { ch = ch, gray = gray } or nil
    if not ch then
        if frame.kbChance then frame.kbChance:Hide() end
        return
    end
    local t = Label(frame)
    local c = COLORS[diff] or COLORS[ch >= 1 and 0 or 1]
    t:SetText(("%d%%"):format(math.floor(ch * 100 + 0.5)))
    t:SetTextColor(c[1], c[2], c[3])
    t:Show()
end

local function OnEnter(frame)
    local i = frame.kbChanceInfo
    if not (i and On()) then return end
    local own = GameTooltip:IsOwned(frame) and GameTooltip:IsShown()
    if not own then
        GameTooltip:SetOwner(frame, "ANCHOR_RIGHT")
        GameTooltip:AddLine("Plan de Oficios", 1, 0.82, 0)
    else
        GameTooltip:AddLine(" ")
    end
    GameTooltip:AddLine((ns.L("%d%% de subir un punto")):format(math.floor(i.ch * 100 + 0.5)), 1, 1, 1)
    if i.ch < 1 then
        GameTooltip:AddLine((ns.L("unas %s fabricaciones por punto")):format(("%.1f"):format(1 / i.ch)), 0.85, 0.85, 0.85)
    end
    if i.gray then
        GameTooltip:AddLine((ns.L("deja de dar puntos a %d")):format(i.gray), 0.6, 0.6, 0.6)
    end
    GameTooltip:Show()
end

local hooked = setmetatable({}, { __mode = "k" })
local function HookFrame(frame)
    if hooked[frame] then return end
    hooked[frame] = true
    if type(frame.Init) == "function" then
        hooksecurefunc(frame, "Init", function(self, node) ns.Safe("% de subir", Decorate, self, node) end)
    end
    if frame.HookScript then
        frame:HookScript("OnEnter", function(self) ns.Safe("% de subir", OnEnter, self) end)
    end
end

local function ScrollBox()
    local page = ProfessionsFrame and ProfessionsFrame.CraftingPage
    local list = page and page.RecipeList
    return list and list.ScrollBox
end

-- Vuelve a pintar las recetas que se ven (al subir de nivel, al cambiar la opción...)
function ns.RefreshSkillChance()
    local box = ScrollBox()
    if not (box and box.ForEachFrame) then return end
    pcall(box.ForEachFrame, box, function(frame, node)
        HookFrame(frame)
        ns.Safe("% de subir", Decorate, frame, node or (frame.GetElementData and frame:GetElementData()))
    end)
end

local function Setup()
    local box = ScrollBox()
    if not box then return end
    if not box.kbChanceHooked then
        box.kbChanceHooked = true
        if ScrollUtil and ScrollUtil.AddAcquiredFrameCallback then
            pcall(ScrollUtil.AddAcquiredFrameCallback, box, function(_, frame, node)
                HookFrame(frame)
                ns.Safe("% de subir", Decorate, frame, node)
            end, ns, true)
        end
    end
    ns.RefreshSkillChance()
end

local function Soon() ns.After(0.1, function() ns.Safe("% de subir", Setup) end) end
ns.On("TRADE_SKILL_SHOW", Soon)
ns.On("TRADE_SKILL_LIST_UPDATE", Soon)
ns.On("SKILL_LINES_CHANGED", Soon)
