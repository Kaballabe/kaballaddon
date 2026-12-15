-- Kaballaddon · Plan de Oficios: cuánto tardas en fabricar.
--   * Ratón encima de «Crear» o «Crear todo» en la ventana de profesiones: una línea con lo que tardará
--     (lo que dura una fabricación, que da el juego, por cuántas vas a hacer).
--   * Mientras fabricas varias seguidas, encima de «Crear todo» sale en pequeño cuánto falta. Al acabar
--     (o si se corta) desaparece.
-- No toca los botones: solo añade texto al cuadro de ayuda y una etiqueta propia.
local ADDON, ns = ...

-- Pausa entre una fabricación y la siguiente con «Crear todo» (depende de la conexión: se suma la latencia)
local BASE_GAP = 0.2

local function Page()
    return ProfessionsFrame and ProfessionsFrame.CraftingPage
end

-- Lo que dura una fabricación de esa receta, en segundos (nil si el juego no lo dice)
local function CastSeconds(recipeID)
    if not recipeID or ns.IsSecret(recipeID) then return nil end
    local ms
    if C_Spell and C_Spell.GetSpellInfo then
        local ok, info = pcall(C_Spell.GetSpellInfo, recipeID)
        if ok and type(info) == "table" then ms = info.castTime end
    end
    if not ms and GetSpellInfo then
        local ok, _, _, _, castTime = pcall(GetSpellInfo, recipeID)
        if ok then ms = castTime end
    end
    if type(ms) ~= "number" or ns.IsSecret(ms) or ms <= 0 then return nil end
    return ms / 1000
end

local function Gap()
    local lat = 0
    if GetNetStats then
        local ok, _, _, home, world = pcall(GetNetStats)
        local v = ok and (world or home)
        if type(v) == "number" and not ns.IsSecret(v) then lat = v / 1000 end
    end
    return BASE_GAP + lat
end

local function Selected()
    local page = Page()
    local form = page and page.SchematicForm
    if form and form.GetRecipeInfo then
        local ok, info = pcall(form.GetRecipeInfo, form)
        if ok and type(info) == "table" and info.recipeID and not ns.IsSecret(info.recipeID) then return info end
    end
    local T = C_TradeSkillUI
    if T and T.GetSelectedRecipeID and T.GetRecipeInfo then
        local ok, id = pcall(T.GetSelectedRecipeID)
        if ok and id and not ns.IsSecret(id) then
            local ok2, info = pcall(T.GetRecipeInfo, id)
            if ok2 and type(info) == "table" then return info end
        end
    end
end

-- Cuántas pide «Crear» (la casilla del número) y cuántas «Crear todo»
local function CountCreate()
    local page = Page()
    local box = page and page.CreateMultipleInputBox
    if box and box.GetValue then
        local ok, v = pcall(box.GetValue, box)
        if ok and type(v) == "number" and not ns.IsSecret(v) and v >= 1 then return math.floor(v) end
    end
    return 1
end

local function CountAll(info)
    local n = info and info.numAvailable
    if type(n) == "number" and not ns.IsSecret(n) and n >= 1 then return math.floor(n) end
    -- si no, el número del botón: «Crear todo [3]»
    local page = Page()
    local b = page and page.CreateAllButton
    local text = b and b.GetText and b:GetText()
    if type(text) == "string" and not ns.IsSecret(text) then
        local m = text:match("%[(%d+)%]")
        if m then return tonumber(m) end
    end
end

local function Total(cast, n)
    return n * cast + (n - 1) * Gap()
end

-- «5 s», «1 min 20 s», «1 h 5 min»
function ns.FormatDuration(sec)
    sec = math.floor(sec + 0.5)
    if sec < 60 then return ("%d s"):format(math.max(1, sec)) end
    local m, s = math.floor(sec / 60), sec % 60
    if m < 60 then
        return s > 0 and ("%d min %d s"):format(m, s) or ("%d min"):format(m)
    end
    local h = math.floor(m / 60); m = m % 60
    return m > 0 and ("%d h %d min"):format(h, m) or ("%d h"):format(h)
end

---------------------------------------------------------------------------
-- Cuadro de ayuda de los botones
---------------------------------------------------------------------------
local function AddTooltip(button, all)
    local info = Selected()
    local cast = info and CastSeconds(info.recipeID)
    if not cast then return end
    local n = all and CountAll(info) or (not all and CountCreate()) or nil
    if not n or n < 1 then return end
    local own = GameTooltip:IsOwned(button) and GameTooltip:IsShown()
    if not own then
        GameTooltip:SetOwner(button, "ANCHOR_TOP")
        GameTooltip:AddLine(ns.L("Plan de Oficios"), 1, 0.82, 0)
    end
    local line
    if n == 1 then
        line = (ns.L("Tarda: %s")):format(ns.FormatDuration(cast))
    else
        line = (ns.L("Tarda: ~%s (%d)")):format(ns.FormatDuration(Total(cast, n)), n)
    end
    GameTooltip:AddLine(line, 1, 1, 1)
    if n > 1 then
        GameTooltip:AddLine((ns.L("%s cada una")):format(ns.FormatDuration(cast)), 0.7, 0.7, 0.7)
    end
    GameTooltip:Show()
    button.kbTimeTip = not own
end

local function OnLeave(button)
    if button.kbTimeTip and GameTooltip:IsOwned(button) then GameTooltip:Hide() end
    button.kbTimeTip = nil
end

---------------------------------------------------------------------------
-- Cuenta atrás mientras fabricas varias
---------------------------------------------------------------------------
local run          -- { id, left, cast, castEnd, waitUntil }
local label, ticker

local function Label()
    if label then return label end
    local page = Page()
    local b = page and page.CreateAllButton
    if not b then return end
    label = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    label:SetPoint("BOTTOM", b, "TOP", 0, 3)
    label:SetTextColor(0.85, 0.85, 0.85)
    label:Hide()
    return label
end

local function Stop()
    run = nil
    if label then label:Hide() end
    if ticker then ticker:SetScript("OnUpdate", nil) end
end

local function Remaining()
    local now = GetTime()
    local cur = 0
    if run.castEnd and run.castEnd > now then cur = run.castEnd - now end
    -- las que faltan después de la que está en marcha
    local after = run.castEnd and (run.left - 1) or run.left
    if after < 0 then after = 0 end
    return cur + after * (run.cast + Gap())
end

local elapsed = 0
local function Tick(_, dt)
    elapsed = elapsed + dt
    if elapsed < 0.2 then return end
    elapsed = 0
    if not run then return Stop() end
    -- no ha empezado la siguiente cuando debía: se ha parado
    if not run.castEnd and run.waitUntil and GetTime() > run.waitUntil then return Stop() end
    local l = Label()
    if not l then return end
    l:SetText((ns.L("Faltan ~%s")):format(ns.FormatDuration(Remaining())))
    l:Show()
end

local function Start(all)
    local info = Selected()
    local cast = info and CastSeconds(info.recipeID)
    if not cast then return end
    local n = all and CountAll(info) or (not all and CountCreate()) or nil
    -- con una sola no hace falta cuenta atrás
    if not n or n < 2 then return Stop() end
    run = { id = info.recipeID, left = n, cast = cast, waitUntil = GetTime() + 3 }
    ticker = ticker or CreateFrame("Frame")
    elapsed = 1
    ticker:SetScript("OnUpdate", Tick)
end

local function IsOurs(spellID)
    if not run then return false end
    if spellID and not ns.IsSecret(spellID) then return spellID == run.id end
    -- sin número de hechizo: vale cualquier fabricación tuya
    if UnitCastingInfo then
        local ok, _, _, _, _, _, isTrade = pcall(UnitCastingInfo, "player")
        return ok and isTrade and true or false
    end
    return false
end

ns.On("UNIT_SPELLCAST_START", function(unit, _, spellID)
    if unit ~= "player" or not IsOurs(spellID) then return end
    local endMS
    if UnitCastingInfo then
        local ok, _, _, _, _, e = pcall(UnitCastingInfo, "player")
        if ok and type(e) == "number" and not ns.IsSecret(e) then endMS = e end
    end
    run.castEnd = endMS and endMS / 1000 or (GetTime() + run.cast)
    run.waitUntil = nil
end)

ns.On("UNIT_SPELLCAST_SUCCEEDED", function(unit, _, spellID)
    if unit ~= "player" or not run or not IsOurs(spellID) then return end
    run.left = run.left - 1
    run.castEnd = nil
    if run.left <= 0 then return Stop() end
    run.waitUntil = GetTime() + 2 + Gap()
end)

local function Cut(unit, _, spellID)
    if unit == "player" and run and (spellID == nil or ns.IsSecret(spellID) or spellID == run.id) then Stop() end
end
ns.On("UNIT_SPELLCAST_INTERRUPTED", Cut)
ns.On("UNIT_SPELLCAST_FAILED", Cut)
ns.On("TRADE_SKILL_CLOSE", Stop)

---------------------------------------------------------------------------
-- Enganchar los botones (la ventana se crea al abrirla por primera vez)
---------------------------------------------------------------------------
local function HookButton(b, all)
    if not b or b.kbTimeHooked or not b.HookScript then return end
    b.kbTimeHooked = true
    b:HookScript("OnEnter", function(self) ns.Safe("tiempo de fabricar", AddTooltip, self, all) end)
    b:HookScript("OnLeave", function(self) ns.Safe("tiempo de fabricar", OnLeave, self) end)
    b:HookScript("OnClick", function() ns.Safe("tiempo de fabricar", Start, all) end)
end

local function Setup()
    local page = Page()
    if not page then return end
    HookButton(page.CreateButton, false)
    HookButton(page.CreateAllButton, true)
end

ns.On("TRADE_SKILL_SHOW", function() ns.After(0.1, Setup) end)
