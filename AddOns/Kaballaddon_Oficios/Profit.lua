-- Kaballaddon · Plan de Oficios: en la ventana de profesiones, debajo de los materiales de la receta,
-- lo que cuestan y lo que ganas vendiéndola, con los precios de «¿Vendo o espero?» y de cuándo son.
--   * Salen las subastas marcadas en las Opciones de esa ventana (db.tipFaction y db.tipNeutral).
--   * Materiales: lo más barato entre la subasta de tu bando y el vendedor.
--   * Beneficio = precio en la subasta × unidades − 5% de comisión − materiales.
--   * La fecha es la del precio más viejo que entra en la cuenta. Ratón encima: la cuenta entera.
local ADDON, ns = ...

local OLD = 3 * ns.DAY -- desde aquí el precio sale apagado, como al pasar el ratón por un objeto
local CUT = 0.95       -- lo que queda tras la comisión de la subasta

local frame

local function Form()
    local page = ProfessionsFrame and ProfessionsFrame.CraftingPage
    return page and page.SchematicForm
end

---------------------------------------------------------------------------
-- La cuenta
---------------------------------------------------------------------------
-- Lo que cuesta un material: precio, hora, de dónde sale («vendedor», «aprox» o de quién es el escaneo)
local function MaterialPrice(id)
    local cur = ns.Market().cur[id]
    local vendor = (ns.db.vendor and ns.db.vendor[id]) or ns.SeedVendorPrice(id)
    if vendor and not (cur and cur.p < vendor) then return vendor, nil, "vendedor" end
    if cur then return cur.p, cur.t, cur.s end
    -- en la de tu bando no ha salido: la neutral, si la has escaneado
    local neutral = ns.db.market.Neutral
    cur = neutral and neutral.cur[id]
    if cur then return cur.p, cur.t, cur.s end
    local sell = ns.VendorSell(id)
    if sell and sell > 0 then return sell * 4, nil, "aprox" end
end

local function Oldest(a, b)
    if a and b then return math.min(a, b) end
    return a or b
end

-- mats = { { id, n } }, out = objeto que sale (nil en un encantamiento), made = cuántos salen
function ns.RecipeProfit(mats, out, made)
    local r = { mats = {}, cost = 0, sales = {} }
    for _, m in ipairs(mats) do
        local p, t, src = MaterialPrice(m.id)
        r.mats[#r.mats + 1] = { id = m.id, n = m.n, p = p, t = t, src = src }
        if p then
            r.cost = r.cost + p * m.n
            r.t = Oldest(r.t, t)
            if src == "aprox" then r.approx = true end
        else
            r.missing = true
        end
    end
    local function Sale(label, market)
        local cur = market and market.cur[out]
        local s = { label = label, made = made or 1 }
        if cur then
            s.p, s.src, s.soldAt = cur.p, cur.s, cur.t
            s.net = math.floor(cur.p * s.made * CUT)
            if not r.missing then s.profit = math.floor(s.net - r.cost) end
            s.t = Oldest(cur.t, r.t)
        end
        r.sales[#r.sales + 1] = s
    end
    if out then
        if ns.db.tipFaction then Sale("S. facción", ns.Market()) end
        if ns.db.tipNeutral then Sale("S. neutral", ns.db.market.Neutral) end
    end
    return r
end

-- La receta que se ve en la ventana: materiales, lo que sale y cuántos
local function Recipe(form)
    local ok, info = pcall(form.GetRecipeInfo, form)
    local id = ok and type(info) == "table" and info.recipeID
    if not id or ns.IsSecret(id) then return end
    local T = C_TradeSkillUI
    local rec = ns.CraftData().bySpell[id]
    local mats, out, made = {}, nil, nil
    local okS, sch = pcall(function() return T.GetRecipeSchematic(id, false) end)
    if okS and type(sch) == "table" then
        local basic = Enum and Enum.CraftingReagentType and Enum.CraftingReagentType.Basic
        for _, slot in ipairs(sch.reagentSlotSchematics or {}) do
            local first = slot.reagents and slot.reagents[1]
            if first and first.itemID and (basic == nil or slot.reagentType == basic) then
                mats[#mats + 1] = { id = first.itemID, n = slot.quantityRequired or 1 }
            end
        end
        made = sch.quantityMin
    end
    if #mats == 0 and rec then mats = rec.r end
    if #mats == 0 then return end
    local okO, data = pcall(function() return T.GetRecipeOutputItemData(id) end)
    if okO and type(data) == "table" then
        out = data.itemID or (type(data.hyperlink) == "string" and not ns.IsSecret(data.hyperlink)
            and tonumber(data.hyperlink:match("item:(%d+)"))) or nil
    end
    if not made or made < 1 then made = rec and rec.m or 1 end
    return mats, out or (rec and rec.p), made
end

---------------------------------------------------------------------------
-- En la ventana
---------------------------------------------------------------------------
local function Signed(copper, old)
    if copper < 0 then return "|cffff5050-" .. ns.Coins(-copper) .. "|r" end
    return (old and "|cff999999" or "|cffffffff") .. ns.Coins(copper) .. "|r"
end

local function Line(label, value, t)
    return "|cffffd100" .. label .. ":|r " .. value .. (t and (" |cff999999· " .. ns.Ago(t) .. "|r") or "")
end

local function IsOld(t) return t and time() - t > OLD or false end

local function BuildText(r)
    local about = r.approx and "~" or ""
    local lines = {}
    local cost = r.missing and ("|cff999999" .. ns.L("falta algún precio") .. "|r") or (about .. Signed(r.cost, IsOld(r.t)))
    lines[1] = Line(ns.L("Materiales"), cost, not r.missing and r.t or nil)
    for _, s in ipairs(r.sales) do
        local label = ns.L("Beneficio") .. " (" .. ns.L(s.label) .. ")"
        if not s.p then
            lines[#lines + 1] = Line(label, "|cff999999" .. ns.L("sin precio de venta") .. "|r")
        elseif s.profit then
            lines[#lines + 1] = Line(label, about .. Signed(s.profit, IsOld(s.t)), s.t)
        end
    end
    return table.concat(lines, "\n")
end

-- «hace 48 min (02/01 14:30) · tuyo»
local function When(t, src)
    if src == "vendedor" then return ns.L("al vendedor") end
    if src == "aprox" then return ns.L("aproximado: no ha salido en la subasta") end
    local who = ns.SourceName(src)
    return (t and (ns.Ago(t) .. " (" .. date("%d/%m %H:%M", t) .. ")") or "?") .. (who and (" · " .. who) or "")
end

local function ShowTip(self)
    local r = self.result
    if not r then return end
    local tip = GameTooltip
    tip:SetOwner(self, "ANCHOR_RIGHT")
    tip:AddLine(ns.L("De dónde sale el beneficio"), 1, 0.82, 0)
    for _, m in ipairs(r.mats) do
        tip:AddDoubleLine(("%d x %s"):format(m.n, ns.ItemName(m.id)), m.p and ns.Coins(m.p * m.n) or "?", 1, 1, 1, 1, 1, 1)
        if m.p then tip:AddLine("   " .. When(m.t, m.src), 0.6, 0.6, 0.6) end
    end
    for _, s in ipairs(r.sales) do
        tip:AddLine(" ")
        tip:AddLine(ns.L(s.label), 1, 0.82, 0)
        if s.p then
            tip:AddDoubleLine((ns.L("Vender %d")):format(s.made), ns.Coins(s.p * s.made), 1, 1, 1, 1, 1, 1)
            tip:AddLine("   " .. When(s.soldAt, s.src), 0.6, 0.6, 0.6)
            tip:AddDoubleLine(ns.L("Comisión de la subasta (5%)"), "-" .. ns.Coins(s.p * s.made - s.net), 1, 1, 1, 1, 1, 1)
            if s.profit then
                tip:AddDoubleLine(ns.L("Materiales"), "-" .. ns.Coins(r.cost), 1, 1, 1, 1, 1, 1)
                tip:AddDoubleLine(ns.L("Beneficio"), Signed(s.profit), 1, 0.82, 0, 1, 1, 1)
            end
        else
            tip:AddLine(ns.L("No ha salido en ningún escaneo todavía."), 0.7, 0.7, 0.7, true)
        end
    end
    tip:AddLine(" ")
    tip:AddLine(ns.L("No cuenta el depósito. Se quita en las Opciones de «¿Vendo o espero?»."), 0.6, 0.6, 0.6, true)
    tip:Show()
end

-- Debajo de los materiales; si Auctionator enseña ahí sus líneas o su botón de buscar, debajo de ellos
local function Place(form)
    local low = form.Reagents
    local function Lower(f)
        if f and f.IsShown and f:IsShown() and f:GetBottom() and low and low:GetBottom() and f:GetBottom() < low:GetBottom() then low = f end
    end
    Lower(form.OptionalReagents)
    for _, f in ipairs(form.extraSlotFrames or {}) do Lower(f) end
    local a = rawget(_G, "AuctionatorCraftingInfoProfessionsFrame")
    if a and a:IsShown() then
        local text = a.Total and a.Total:GetText()
        if (text and text ~= "") or (a.SearchButton and a.SearchButton:IsShown()) then low = a end
    end
    frame:ClearAllPoints()
    if not low then frame:SetPoint("BOTTOMLEFT", form, "BOTTOMLEFT", 30, 60) return end
    local x = 0
    if form.Reagents and low ~= form.Reagents and form.Reagents:GetLeft() and low:GetLeft() then
        x = form.Reagents:GetLeft() - low:GetLeft()
    end
    frame:SetPoint("TOPLEFT", low, "BOTTOMLEFT", x, -5)
end

local function Paint()
    local form = Form()
    if not form then return end
    local mats, out, made
    if ns.db and (ns.db.tipFaction or ns.db.tipNeutral) then mats, out, made = Recipe(form) end
    if not mats then
        if frame then frame:Hide() end
        return
    end
    if not frame then
        frame = CreateFrame("Frame", "KbOficiosBeneficio", form)
        frame:SetFrameLevel((form:GetFrameLevel() or 1) + 20)
        frame.text = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        frame.text:SetPoint("TOPLEFT")
        frame.text:SetJustifyH("LEFT")
        if frame.text.SetSpacing then frame.text:SetSpacing(2) end
        frame:EnableMouse(true)
        frame:SetScript("OnEnter", function(self) ns.Safe("beneficio de la receta", ShowTip, self) end)
        frame:SetScript("OnLeave", function() GameTooltip:Hide() end)
        -- mientras está a la vista se pone al día («hace 5 min», precios que llegan de un compañero...)
        local wait = 0
        frame:SetScript("OnUpdate", function(_, dt)
            wait = wait + dt
            if wait < 20 then return end
            wait = 0
            ns.RefreshProfit()
        end)
    end
    frame.result = ns.RecipeProfit(mats, out, made)
    frame.text:SetText(BuildText(frame.result))
    frame:SetSize(math.max(60, frame.text:GetStringWidth() or 0), math.max(14, frame.text:GetStringHeight() or 0))
    Place(form)
    frame:Show()
end

function ns.RefreshProfit()
    ns.Safe("beneficio de la receta", Paint)
end

local function Setup()
    local form = Form()
    if not form then return end
    if not form.kbProfitHooked and type(form.Init) == "function" then
        form.kbProfitHooked = true
        -- un instante después: la ventana (y Auctionator) ya han colocado lo suyo
        hooksecurefunc(form, "Init", function() ns.After(0, ns.RefreshProfit) end)
    end
    ns.RefreshProfit()
end
ns.On("TRADE_SKILL_SHOW", function() ns.After(0.1, function() ns.Safe("beneficio de la receta", Setup) end) end)
-- al abrir o cerrar la subasta, Auctionator pone o quita su botón de buscar
ns.On("AUCTION_HOUSE_SHOW", function() ns.After(0.1, ns.RefreshProfit) end)
ns.On("AUCTION_HOUSE_CLOSED", function() ns.After(0.1, ns.RefreshProfit) end)
