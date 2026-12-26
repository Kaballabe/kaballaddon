local ADDON, ns = ...
local L = ns.L

-- Tutorials with a drawing per page (512x256 TGA). ns.MakeTutorial is shared with Plan de Mazmorra.
-- Each one opens from its window's "? Tutorial" button, a slash command, once on the first login,
-- and from Kaballaddon (its tutorial and the module page) when the guild hub is installed.

local function Es() return ns.GetLang() == "esES" end
local function Pick(t) return Es() and t[1] or t[2] end
local function K() local k = rawget(_G, "Kaballaddon"); return type(k) == "table" and k.Panel and k or nil end

local function MakeText(parent, size, r, g, b)
    local fs = parent:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    local font = fs:GetFont()
    if font then fs:SetFont(font, size, "") end
    fs:SetTextColor(r, g, b)
    fs:SetJustifyH("LEFT")
    fs:SetJustifyV("TOP")
    return fs
end

-- opts = { name, media ("Interface\\AddOns\\X\\Media\\tut_x_"), pages = { {key, title = {es, en}, text = {es, en}} },
--          head = function() -> text, finish = { {es, en}, function() end }, extra = { [pageKey] = { {es, en}, fn } },
--          seenKey = "tutorialSeen", note1 = function() -> extra text on page 1 or nil }
-- Returns show(page) -> frame. page: number or a page key.
function ns.MakeTutorial(opts)
    local f
    local pages = opts.pages

    local function Build()
        local kb = K()
        if kb then
            f = kb.Panel(opts.name, 544, 500)
        else
            f = CreateFrame("Frame", opts.name, UIParent, "BasicFrameTemplateWithInset")
            f:SetSize(544, 500)
            f:SetClampedToScreen(true)
        end
        f:SetFrameStrata("HIGH")
        f:SetToplevel(true)
        f:SetPoint("CENTER", 0, 30)
        f:EnableMouse(true)
        f:SetMovable(true)
        f:RegisterForDrag("LeftButton")
        f:SetScript("OnDragStart", f.StartMoving)
        f:SetScript("OnDragStop", f.StopMovingOrSizing)
        f:Hide()
        tinsert(UISpecialFrames, opts.name)

        f.head = MakeText(f, 13, 0.2, 0.8, 1)
        f.head:SetPoint("TOPLEFT", 16, kb and -14 or -6)
        if kb then
            local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
            close:SetPoint("TOPRIGHT", -2, -2)
        end
        f.img = f:CreateTexture(nil, "ARTWORK")
        f.img:SetSize(512, 256)
        f.img:SetPoint("TOP", 0, -34)
        f.title = MakeText(f, 16, 1, 0.82, 0)
        f.title:SetPoint("TOPLEFT", 16, -298)
        f.body = MakeText(f, 12, 0.92, 0.92, 0.92)
        f.body:SetPoint("TOPLEFT", f.title, "BOTTOMLEFT", 0, -6)
        f.body:SetWidth(512)
        if f.body.SetSpacing then f.body:SetSpacing(2) end
        f.count = MakeText(f, 11, 0.6, 0.6, 0.6)
        f.count:SetPoint("BOTTOM", 0, 18)

        f.prev = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
        f.prev:SetSize(110, 24)
        f.prev:SetPoint("BOTTOMLEFT", 14, 12)
        f.prev:SetScript("OnClick", function() f.show(f.page - 1) end)
        f.next = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
        f.next:SetSize(170, 24)
        f.next:SetPoint("BOTTOMRIGHT", -14, 12)
        f.next:SetScript("OnClick", function()
            if f.page < #pages then
                f.show(f.page + 1)
            else
                -- open first, then close: with Kaballaddon this way it doesn't jump back to its tutorial
                opts.finish[2]()
                f:Hide()
            end
        end)
        f.extra = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
        f.extra:SetSize(160, 24)
        f.extra:SetPoint("BOTTOMRIGHT", f.next, "BOTTOMLEFT", -6, 0)
        f.extra:SetScript("OnClick", function()
            local x = opts.extra and opts.extra[pages[f.page].key]
            if x then x[2]() end
            f:Hide()
        end)
        f:SetScript("OnHide", function() if PlanDeMisionesDB then PlanDeMisionesDB[opts.seenKey] = true end end)
        if kb and kb.RegisterWindow then kb.RegisterWindow(f) end
    end

    local function show(page)
        if not f then Build(); f.show = show end
        if type(page) == "string" then
            for i, p in ipairs(pages) do if p.key == page then page = i break end end
        end
        page = math.max(1, math.min(#pages, tonumber(page) or 1))
        local pg = pages[page]
        f.page = page
        f.head:SetText(opts.head() .. " · " .. L.TUTORIAL)
        f.img:SetTexture(opts.media .. ("%s_%s"):format(pg.key, Es() and "es" or "en"))
        f.title:SetText(Pick(pg.title))
        local body = Pick(pg.text)
        local note = page == 1 and opts.note1 and opts.note1(K() ~= nil)
        if note then body = body .. "\n\n" .. note end
        f.body:SetText(body)
        f.count:SetText(("%d / %d"):format(page, #pages))
        f.prev:SetText(Es() and "Anterior" or "Back")
        f.prev:SetEnabled(page > 1)
        f.next:SetText(page < #pages and (Es() and "Siguiente" or "Next") or Pick(opts.finish[1]))
        local x = opts.extra and opts.extra[pg.key]
        f.extra:SetShown(x ~= nil)
        if x then f.extra:SetText(Pick(x[1])) end
        f:Show()
        return f
    end

    -- First login: the tutorial once (account-wide). With Kaballaddon it waits its turn behind the hub's windows.
    local ev = CreateFrame("Frame")
    ev:RegisterEvent("PLAYER_LOGIN")
    ev:SetScript("OnEvent", function()
        if not PlanDeMisionesDB or PlanDeMisionesDB[opts.seenKey] then return end
        local kb = K()
        if kb and kb.Intro then
            kb.Intro(opts.priority or 40, function()
                if PlanDeMisionesDB[opts.seenKey] then return nil end
                return show(1)
            end)
        else
            local function busy()
                return InCombatLockdown() or (f and f:IsShown()) or (ns.UI and ns.UI:IsShown())
                    or (ns.DungeonUI and ns.DungeonUI:IsShown())
                    or (PlanDeMisionesTutorial and PlanDeMisionesTutorial:IsShown())
                    or (PlanDeMazmorraTutorial and PlanDeMazmorraTutorial:IsShown())
            end
            local tries = 0
            local function try()
                if PlanDeMisionesDB[opts.seenKey] then return end
                if busy() then
                    -- something else is open: wait for it (up to 5 minutes)
                    tries = tries + 1
                    if tries < 30 then C_Timer.After(10, try) end
                    return
                end
                show(1)
            end
            C_Timer.After(opts.delay or 8, try)
        end
    end)
    return show
end

---------------------------------------------------------------------------
-- Plan de Misiones tutorial: 4 pages (Media\tut_pdm_<page>_<es|en>.tga)
---------------------------------------------------------------------------
local PAGES = {
    { key = "overview",
      title = { "Plan de Misiones", "Quest Plan" },
      text = {
        "Busca entre todas las misiones (con los datos de Questie) las que te dan algo que merece la pena: equipo para tu clase, reputación con una facción o recompensas raras como bolsas, abalorios, mascotas, monturas o recetas.\n\nÁbrelo con el catalejo del minimapa o con |cffffd100/pdm|r.",
        "It searches every quest (using Questie's data) for the ones that give you something worth it: gear for your class, reputation with a faction, or rare rewards like bags, trinkets, pets, mounts or recipes.\n\nOpen it with the minimap spyglass or |cffffd100/pdm|r.",
      } },
    { key = "gear",
      title = { "Equipo que te conviene", "Gear that suits you" },
      text = {
        "En |cffffd100Buscar misiones|r, con |cffffd100Equipo|r elegido en el menú de la izquierda, eliges clase, ranura, armadura y los stats que te importan (el preset de clase los marca solo). Cada misión sale con su recompensa y sus puntos, y |cff40ff40MEJORA|r si supera lo que llevas puesto. Si es de una mazmorra sale una calavera: clic, y se abre Plan de Mazmorra con esa mazmorra.\n\nClic en la misión: flecha al que la da. Clic derecho: a donde se entrega. Pasa el ratón para ver los pasos de una cadena.",
        "In |cffffd100Find quests|r, with |cffffd100Gear|r chosen in the left menu, you pick class, slot, armor and the stats you care about (the class preset ticks them for you). Each quest shows its reward and score, and |cff40ff40UPGRADE|r if it beats what you're wearing. Dungeon quests show a skull: click it to open the Dungeon Plan on that dungeon.\n\nClick a quest: arrow to the giver. Right-click: to the turn-in. Hover it to see the steps of a chain.",
      } },
    { key = "rep",
      title = { "Reputación y recompensas raras", "Reputation and rare rewards" },
      text = {
        "|cffffd100Reputación|r: elige una facción y salen las misiones que más reputación dan con ella, con tu nivel actual con esa facción.\n\n|cffffd100Recompensas raras|r: marca lo que buscas (bolsas, abalorios, mascotas, monturas, calidad rara o épica, recetas) y salen las misiones que lo dan. «Solo usable por mi clase» quita las armas y armaduras que no puedes llevar.\n\n|cffffd100Libranzas|r (pestaña de arriba): las libranzas del artesano que te quedan por hacer, qué dan y dónde se entregan.",
        "|cffffd100Reputation|r: pick a faction and you get the quests that give the most reputation with it, with your current standing.\n\n|cffffd100Rare rewards|r: tick what you're after (bags, trinkets, pets, mounts, rare or epic quality, recipes) and you get the quests that give it. «Only usable by my class» drops weapons and armor you can't wear.\n\n|cffffd100Writs|r (tab at the top): the Craftsman's Writs you still have to do, what they give and where to hand them in.",
      } },
    { key = "bags",
      title = { "Bolsas, flecha y Questie", "Bags, arrow and Questie" },
      text = {
        "Puntos en las bolsas: |cff40ff40verde|r, tienes la misión de ese objeto; |cffff4040rojo|r, objeto de misión sin misión activa (la dejaste, ya la hiciste o no la tienes); |cffffd800amarillo|r, empieza una misión. Pasa el ratón y te dice de qué misión es.\n\nCon TomTom sale la flecha; sin él, la chincheta del mapa. «Questie discreto» (arriba a la derecha) deja Questie solo como base de datos, sin iconos ni rastreador.",
        "Dots in your bags: |cff40ff40green|r, you have that item's quest; |cffff4040red|r, quest item with no active quest (abandoned, done or never taken); |cffffd800yellow|r, it starts a quest. Hover it to see which quest.\n\nWith TomTom you get the arrow; without it, the map pin. «Quiet Questie» (top right) keeps Questie only as a database, with no icons or tracker.",
      } },
}

ns.ShowTutorial = ns.MakeTutorial({
    name = "PlanDeMisionesTutorial", seenKey = "tutorialSeen", priority = 40, delay = 8,
    media = "Interface\\AddOns\\PlanDeMisiones\\Media\\tut_pdm_",
    pages = PAGES,
    head = function() return L.ADDON_NAME end,
    finish = { { "Abrir Plan de Misiones", "Open Quest Plan" }, function() ns.CreateUI():Show() end },
    note1 = function(withKb)
        if not withKb then return nil end
        return Es() and "Como módulo de Kaballaddon también se abre con |cffffd100/kb misiones|r y con el clic derecho de la caballa."
            or "As a Kaballaddon module it also opens with |cffffd100/kb misiones|r and the mackerel's right-click menu."
    end,
})
