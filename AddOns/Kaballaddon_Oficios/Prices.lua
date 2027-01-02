-- Plan de Oficios: precios.
-- De dónde salen, del más nuevo al más viejo: tu escaneo (botón "Escanear" en la subasta),
-- el de Auctionator, los que comparten tus amigos y tu hermandad, y el punto de partida
-- que trae el addon. Cada precio guarda su hora; el más reciente manda.
local ADDON, ns = ...

local DAY = ns.DAY
local KEEP_DAYS = 21
local HIGH, LOW, FALLING = 1.05, 0.92, 0.85 -- vende si +5%, espera si -8%, el mercado baja si -15%

---------------------------------------------------------------------------
-- La base de precios de tu bando
---------------------------------------------------------------------------
local function LoadSeed(m)
    local seed = ns.SEED
    if not seed or seed.faction ~= ns.Faction() or m.seeded == seed.time then return end
    local n = 0
    for entry in seed.prices:gmatch("[^;]+") do
        local id36, p36, days = entry:match("^(%w+):(%w+):(.*)$")
        local id, p = id36 and ns.N36(id36), p36 and ns.N36(p36)
        if id and p then
            local hist = m.days[id] or {}
            m.days[id] = hist
            local newestDay
            for d36, dp36 in days:gmatch("(%w+)=(%w+)") do
                local d, dp = ns.N36(d36), ns.N36(dp36)
                if d and dp and not hist[d] then hist[d] = dp end
                if d and (not newestDay or d > newestDay) then newestDay = d end
            end
            local t = newestDay and math.min(newestDay * DAY + 12 * 3600, seed.time) or seed.time
            local cur = m.cur[id]
            if not cur or cur.t < t then m.cur[id] = { p = p, t = t, s = "semilla" } end
            n = n + 1
        end
    end
    m.seeded = seed.time
    ns.Print((ns.L("cargados %d precios de referencia (escaneo de la Alianza del %s).")):format(n, date("%d/%m", seed.time)))
end

local seedChecked = false
-- Las subastas de los goblins (Bahía del Botín, Gadgetzan, Vista Eterna) son otra subasta, con otros
-- objetos y otros precios: van en su propia tabla y no se mezclan con las de tu bando ni se comparten.
local NEUTRAL_MAPS = { [1434] = true, [1446] = true, [1452] = true }
local atNeutral = false -- ¿la subasta que tienes abierta es de las neutrales?
function ns.AtNeutralAH() return atNeutral end

-- La de la subasta que tienes delante: la neutral si estás en una; si no, la de tu bando
function ns.HereMarket()
    return atNeutral and ns.NeutralMarket() or ns.Market()
end

function ns.NeutralMarket()
    local m = ns.db.market.Neutral
    if not m then
        m = { cur = {}, days = {}, scans = {}, newest = 0 }
        ns.db.market.Neutral = m
    end
    return m
end

function ns.Market()
    local f = ns.Faction()
    local m = ns.db.market[f]
    if not m then
        m = { cur = {}, days = {}, scans = {}, newest = 0 }
        ns.db.market[f] = m
    end
    if not seedChecked then
        seedChecked = true
        ns.Safe("semilla", LoadSeed, m)
    end
    return m
end

-- Apunta un precio visto. t = hora del escaneo, src = quién lo vio.
-- one = un solo objeto (lo que miras en la subasta): no cuenta como escaneo nuevo para «precios de…»
-- m = en qué subasta (si no se dice, la de tu bando)
-- Devuelve true si este precio pasa a ser el actual (era más nuevo que el que tenías).
function ns.Observe(id, price, t, src, one, m)
    if not (id and price and price > 0 and t) then return end
    m = m or ns.Market()
    local cur = m.cur[id]
    local live = src == "yo" or src == "Auctionator" or (type(src) == "string" and src:sub(1, 4) == "red:")
    -- lo que ve un jugador siempre gana al precio de partida
    local overSeed = live and cur and cur.s == "semilla"
    local newer = not cur or overSeed or t >= cur.t
    if newer then m.cur[id] = { p = price, t = t, s = src } end
    local d = math.floor(t / DAY)
    local hist = m.days[id] or {}
    m.days[id] = hist
    if not hist[d] or price < hist[d] then hist[d] = price end
    if live and not one and t > (m.newest or 0) and t <= time() + 300 then m.newest = t; m.newestWho = src end
    return newer
end

function ns.TrimPrices(m)
    m = m or ns.Market()
    local oldest = math.floor(time() / DAY) - KEEP_DAYS
    for id, hist in pairs(m.days) do
        local any = false
        for d in pairs(hist) do
            if d < oldest then hist[d] = nil else any = true end
        end
        if not any then m.days[id] = nil end
    end
    while #m.scans > 40 do table.remove(m.scans, 1) end
end

---------------------------------------------------------------------------
-- Auctionator (si lo tienes)
---------------------------------------------------------------------------
local CALLER = "PlanDeOficios"
local function AuctionatorAPI()
    local a = rawget(_G, "Auctionator")
    return a and a.API and a.API.v1
end

local function AuctionatorPrice(id)
    local api = AuctionatorAPI()
    if not (api and api.GetAuctionPriceByItemID) then return nil end
    local ok, p = pcall(api.GetAuctionPriceByItemID, CALLER, id)
    if ok and type(p) == "number" and p > 0 then return p end
    return nil
end

local function AuctionatorAge(id)
    local api = AuctionatorAPI()
    if not (api and api.GetAuctionAgeByItemID) then return nil end
    local ok, age = pcall(api.GetAuctionAgeByItemID, CALLER, id)
    if ok and type(age) == "number" then return age end
    return nil
end

local function AuctionatorScanTime()
    local sv = rawget(_G, "AUCTIONATOR_SAVEDVARS")
    return type(sv) == "table" and sv.TimeOfLastBrowseScan or nil
end

-- Objetos que interesan: los de tus recetas, tus nodos, tus bolsas y todo lo que ya tiene precio
local function InterestingIDs()
    local set = {}
    for id in pairs(ns.NODES) do set[id] = true end
    for _, book in pairs(ns.char.recipes) do
        for _, r in pairs(book) do
            if r.p then set[r.p] = true end
            for _, g in ipairs(r.r or {}) do set[g.id] = true end
        end
    end
    for id in pairs(ns.Market().cur) do set[id] = true end
    if C_Container and C_Container.GetContainerNumSlots then
        for _, bag in ipairs(ns.BagList()) do
            for slot = 1, (C_Container.GetContainerNumSlots(bag) or 0) do
                local id = C_Container.GetContainerItemID(bag, slot)
                if id then set[id] = true end
            end
        end
    end
    return set
end

local function ReadAuctionator(scanTime)
    local saved = 0
    for id in pairs(InterestingIDs()) do
        local p = AuctionatorPrice(id)
        if p then
            local age = AuctionatorAge(id)
            if age == nil or age == 0 then
                ns.Observe(id, p, scanTime, "Auctionator")
                saved = saved + 1
            end
        end
    end
    return saved
end

function ns.CheckAuctionator(force)
    local scan = AuctionatorScanTime()
    local m = ns.Market()
    if not scan or (scan == m.lastAuctionator and not force) then return end
    m.lastAuctionator = scan
    -- Auctionator no dice de qué subasta es cada precio: lo que escanea en una neutral no se guarda
    if atNeutral then return end
    local n = ReadAuctionator(scan)
    if n > 0 then
        table.insert(m.scans, { t = scan, n = n, who = "Auctionator" })
        ns.TrimPrices()
        ns.Print((ns.L("he guardado %d precios del escaneo de Auctionator.")):format(n))
        ns.AfterScan()
    end
end

---------------------------------------------------------------------------
-- Escaneo propio: toda la subasta de una vez
---------------------------------------------------------------------------
local scan = { active = false }
ns.scanState = scan

local function AHOpen()
    local f = rawget(_G, "AuctionHouseFrame") or rawget(_G, "AuctionFrame")
    return f and f:IsShown()
end
ns.AHOpen = AHOpen

-- Cuánto lleva el escaneo (0-100). Se compara con las filas del último escaneo completo; la primera vez,
-- con el tiempo que suele tardar. Devuelve el % (o nil si ya ha pasado de lo esperado y no se sabe cuánto
-- falta), si es aproximado y las filas leídas. Si no se está escaneando, no devuelve filas.
local TYPICAL_SECONDS = 30
local function CountRows()
    local AH = C_AuctionHouse
    if AH.GetNumBrowseResults then
        local ok, n = pcall(AH.GetNumBrowseResults)
        if ok and type(n) == "number" and not ns.IsSecret(n) then return n end
    end
    local ok, results = pcall(AH.GetBrowseResults)
    if ok and type(results) == "table" then return #results end
    return 0
end

-- Cuántas filas se esperan. Las filas guardadas son las de tu último escaneo completo; si aquel trajo muchos
-- menos objetos que los demás (antes de 4.14.0, uno de una subasta neutral se guardaba como de tu bando),
-- se sube en proporción: si no, el % llega al 99 cuando aún falta media subasta.
local function ExpectedRows(m)
    if not (m.lastRows and m.lastRows > 0) then return nil end
    local most, last = 0, nil
    for _, s in ipairs(m.scans) do
        most = math.max(most, s.n or 0)
        if s.who == "yo" and not s.partial then last = s.n end
    end
    if last and last > 0 and last < most * 0.8 then return m.lastRows * most / last end
    return m.lastRows
end

function ns.ScanProgress()
    if not scan.active then return nil end
    local rows = scan.rows or 0
    local pct, approx
    local total = ExpectedRows(ns.HereMarket())
    if total then
        pct = rows / total * 100
    else
        pct, approx = (GetTime() - scan.started) / TYPICAL_SECONDS * 100, true
    end
    -- más de lo esperado: mejor decir cuántas lleva que quedarse clavado en el 99%
    if pct > 100 then return nil, nil, rows end
    return math.max(1, math.min(99, math.floor(pct))), approx, rows
end

local function Progress()
    scan.rows = CountRows()
    if ns.OnScanProgress then ns.Safe("progreso del escaneo", ns.OnScanProgress) end
end

local function FinishScan(reason)
    if not scan.active then return end
    scan.active = false
    local AH = C_AuctionHouse
    local ok, results = pcall(AH.GetBrowseResults)
    if not ok or type(results) ~= "table" then results = {} end
    -- ¿Se ha quedado a medias? (has ido a Vender, has cerrado la subasta o se ha acabado el tiempo)
    -- Si se para por tiempo pero ya tiene casi todas las filas de un escaneo completo, cuenta como completo.
    local m = ns.HereMarket()
    local lastRows = ExpectedRows(m)
    local partial = reason ~= "completo" and not (lastRows and #results >= lastRows * 0.9)
    -- cuántas filas trae un escaneo completo: sirve para el % del siguiente
    if #results >= 50 and not partial then m.lastRows = #results end
    local best = {}
    for _, r in ipairs(results) do
        local id = r.itemKey and r.itemKey.itemID
        local p = r.minPrice
        if id and p and p > 0 and not ns.IsSecret(p) then
            if not best[id] or p < best[id] then best[id] = p end
        end
    end
    local n, now = 0, time()
    for id, p in pairs(best) do
        ns.Observe(id, p, now, "yo", nil, m)
        n = n + 1
    end
    if n < 50 and reason == "cerrada" then
        -- has cerrado la subasta a mitad: no es un fallo
        ns.Print(ns.L("escaneo cancelado: has cerrado la casa de subastas."))
    elseif n < 50 and reason == "venta" then
        -- te has puesto a vender: paramos para dejarte la subasta libre
        ns.Print(ns.L("escaneo parado para que puedas poner tu subasta."))
    elseif n < 50 then
        ns.Print((ns.L("el escaneo no ha leído casi nada (%d objetos). Prueba otra vez en unos segundos.")):format(n))
        ns.Log("escaneo", "pocos resultados: " .. n .. " (" .. tostring(reason) .. ")")
    else
        table.insert(m.scans, { t = now, n = n, who = "yo", partial = partial or nil })
        ns.TrimPrices(m)
        if partial then
            ns.Print(ns.L("Escaneo parcial"))
        elseif atNeutral then
            ns.Print((ns.L("escaneo de la subasta neutral terminado: %d objetos con precio. Va aparte de la de tu bando y no se comparte.")):format(n))
        else
            ns.Print((ns.L("escaneo terminado: %d objetos con precio. Se comparte solo con tus amigos y tu hermandad.")):format(n))
        end
        ns.AfterScan()
    end
    if ns.OnScanProgress then ns.Safe("progreso del escaneo", ns.OnScanProgress) end
    ns.RequestRefresh(0.1)
end

-- ¿Está abierta la parte de vender de la subasta? Entonces el escaneo se aparta: la subasta solo
-- deja unas pocas peticiones seguidas y, si se las quedaba el escaneo, «Crear subasta» decía
-- que lo estabas usando demasiado.
local function SellOpen()
    local f = rawget(_G, "AuctionHouseFrame")
    if f then
        for _, k in ipairs({ "ItemSellFrame", "CommoditiesSellFrame", "AuctionsFrame" }) do
            local child = f[k]
            if child and child.IsShown and child:IsShown() then return true end
        end
    end
    local old = rawget(_G, "AuctionFrameAuctions")
    return old and old.IsShown and old:IsShown() or false
end

local function Full()
    local okF, full = pcall(C_AuctionHouse.HasFullBrowseResults)
    return okF and full
end

-- Pide la siguiente tanda. Solo se llama desde el reloj de una vez por segundo (no desde cada
-- aviso del juego), y nunca con la parte de vender abierta.
local function MoreResults()
    if not scan.active then return end
    if Full() then return FinishScan("completo") end
    if SellOpen() then return FinishScan("venta") end
    local AH = C_AuctionHouse
    local ready = true
    if AH.IsThrottledMessageSystemReady then
        local okR, r = pcall(AH.IsThrottledMessageSystemReady)
        ready = okR and r
    end
    if ready then pcall(AH.RequestMoreBrowseResults) end
end

function ns.StartScan()
    if scan.active then ns.Print(ns.L("ya estoy escaneando, espera un momento.")); return end
    if not AHOpen() then ns.Print(ns.L("abre la casa de subastas para escanear.")); return end
    local AH = C_AuctionHouse
    if not (AH and AH.SendBrowseQuery and AH.GetBrowseResults) then
        ns.Print(ns.L("esta versión del juego no deja escanear; uso Auctionator si lo tienes."))
        return
    end
    if SellOpen() then
        ns.Print(ns.L("para escanear ve a la pestaña Comprar de la subasta (mientras vendes no escaneo, para no quitarte sitio)."))
        return
    end
    scan.active, scan.started, scan.lastChange = true, GetTime(), GetTime()
    local ok, err = pcall(AH.SendBrowseQuery, { searchString = "", sorts = {}, filters = {}, itemClassFilters = {} })
    if not ok then
        scan.active = false
        ns.Log("escaneo", err)
        ns.Print(ns.L("la subasta no ha aceptado la búsqueda. Espera unos segundos y vuelve a pulsar."))
        return
    end
    ns.Print(ns.L("escaneando toda la subasta... (unos segundos; no cierres la ventana)"))
    local function Watch()
        if not scan.active then return end
        if not AHOpen() then return FinishScan("cerrada") end
        if GetTime() - scan.started > 90 or GetTime() - scan.lastChange > 15 then return FinishScan("tiempo") end
        MoreResults()
        Progress()
        ns.After(1, Watch)
    end
    scan.rows = 0
    Progress()
    ns.After(1, Watch)
    ns.RequestRefresh(0.1)
end

-- Los avisos del juego solo apuntan que han llegado resultados; las peticiones las hace Watch.
-- (Antes se pedía otra tanda en cada aviso, también en «la subasta vuelve a estar libre», y el
-- escaneo se comía todos los huecos que necesitas para vender.)
local function OnBrowse()
    if not scan.active then return end
    scan.lastChange = GetTime()
    if Full() then return FinishScan("completo") end
    Progress()
end
ns.On("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED", OnBrowse)
ns.On("AUCTION_HOUSE_BROWSE_RESULTS_ADDED", OnBrowse)

-- Lo que miras en la subasta (al vender o al buscar un objeto) también es un precio de ahora mismo.
-- Antes solo contaban los escaneos completos: si el último que tenía ese objeto era de ayer,
-- «¿Vendo o espero?» enseñaba el precio de ayer aunque tuvieras delante la lista de hoy.
local repaint = false
local function SeenNow(id, price)
    if not (id and price and price > 0) or ns.IsSecret(price) then return end
    local m = ns.HereMarket()
    local cur = m.cur[id]
    if cur and cur.p == price and cur.s == "yo" and time() - cur.t < 60 then return end
    ns.Observe(id, price, time(), "yo", true, m)
    if repaint then return end
    repaint = true
    ns.After(0.3, function()
        repaint = false
        if ns.RefreshVentas then ns.RefreshVentas() end
    end)
end

ns.On("COMMODITY_SEARCH_RESULTS_UPDATED", function(id)
    local AH = C_AuctionHouse
    if not (id and AH and AH.GetCommoditySearchResultInfo) then return end
    -- vienen ordenados de más barato a más caro: el primero es el precio de ahora
    local ok, r = pcall(AH.GetCommoditySearchResultInfo, id, 1)
    if ok and type(r) == "table" then SeenNow(id, r.unitPrice) end
end)

ns.On("ITEM_SEARCH_RESULTS_UPDATED", function(itemKey)
    local AH = C_AuctionHouse
    local id = type(itemKey) == "table" and itemKey.itemID
    if not (id and AH and AH.GetNumItemSearchResults and AH.GetItemSearchResultInfo) then return end
    local okN, n = pcall(AH.GetNumItemSearchResults, itemKey)
    if not okN or type(n) ~= "number" or ns.IsSecret(n) then return end
    local best
    for i = 1, math.min(n, 100) do
        local ok, r = pcall(AH.GetItemSearchResultInfo, itemKey, i)
        local each = ok and type(r) == "table" and r.buyoutAmount and r.buyoutAmount > 0
            and not ns.IsSecret(r.buyoutAmount) and math.floor(r.buyoutAmount / math.max(1, r.quantity or 1))
        if each and (not best or each < best) then best = each end
    end
    SeenNow(id, best)
end)

-- Abrir y cerrar la subasta: apunta dónde está, vigila los escaneos de Auctionator
local function PollAuctionator()
    if not AHOpen() then return end
    ns.CheckAuctionator()
    ns.After(5, PollAuctionator)
end
ns.On("AUCTION_HOUSE_SHOW", function()
    atNeutral = NEUTRAL_MAPS[ns.PlayerMap() or 0] or false
    local x, y, map = ns.PlayerXY()
    if x then
        ns.db.places.ah = ns.db.places.ah or {}
        ns.db.places.ah[map] = { x = x * 100, y = y * 100, t = time(), side = ns.Faction() == "Alliance" and "A" or "H" }
    end
    ns.After(5, PollAuctionator)
    if ns.OnAuctionShow then ns.OnAuctionShow() end
end)
ns.On("AUCTION_HOUSE_CLOSED", function()
    if scan.active then FinishScan("cerrada") end
    ns.CheckAuctionator()
    atNeutral = false
    if ns.OnAuctionClosed then ns.OnAuctionClosed() end
end)

-- Después de cualquier escaneo: avisa a los compañeros y repinta
function ns.AfterScan()
    if not atNeutral and ns.Net and ns.Net.Announce then ns.Net.Announce(true) end
    if ns.RefreshVentas then ns.RefreshVentas() end
    if ns.RefreshProfit then ns.RefreshProfit() end
    ns.RequestRefresh(0.2)
end

-- Subasta más cercana
function ns.AuctionPoint()
    local side = ns.Faction() == "Alliance" and "A" or "H"
    local list = {}
    for map, p in pairs(ns.db.places.ah or {}) do
        if p.side == side then list[#list + 1] = { map = map, x = p.x, y = p.y, name = ns.L("Casa de subastas") } end
    end
    for _, a in ipairs(ns.AUCTION) do
        if a.side == side and not (ns.db.places.ah and ns.db.places.ah[a.map]) then
            list[#list + 1] = { map = a.map, x = a.x, y = a.y, name = ns.Loc(a) }
        end
    end
    local best, bestD
    for _, pt in ipairs(list) do
        local d = ns.Distance(pt) or 1e9
        if not best or d < bestD then best, bestD = pt, d end
    end
    return best
end

---------------------------------------------------------------------------
-- Consultas
---------------------------------------------------------------------------
-- Precio de subasta más reciente: precio, hora, de dónde
-- (m = en qué subasta; si no se dice, la de tu bando)
function ns.Price(id, m)
    if not id then return nil end
    local cur = (m or ns.Market()).cur[id]
    if cur then return cur.p, cur.t, cur.s end
    if m and m == ns.db.market.Neutral then return nil end
    local p = AuctionatorPrice(id)
    if p then return p, nil, "Auctionator" end
    return nil
end

-- Lo que cuesta conseguir un material: lo más barato entre subasta y vendedor
function ns.BuyCost(id)
    local ah = ns.Price(id)
    local vendor = (ns.db.vendor and ns.db.vendor[id]) or (ns.SeedVendorPrice and ns.SeedVendorPrice(id))
    if ah and vendor then return math.min(ah, vendor), (vendor <= ah) and "vendedor" or "subasta" end
    if vendor then return vendor, "vendedor" end
    if ah then return ah, "subasta" end
    -- sin datos: lo que suele costar en un vendedor (cuatro veces lo que te da al venderlo)
    local sell = ns.VendorSell(id)
    if sell and sell > 0 then return sell * 4, "aprox" end
    return nil
end

-- Lo que te dan por venderlo: en subasta (menos el 5%) o al vendedor, lo que sea más
function ns.SellValue(id, m)
    local ah = ns.Price(id, m)
    local vendor = ns.VendorSell(id) or 0
    local net = ah and math.floor(ah * 0.95) or 0
    if net >= vendor and net > 0 then return net, "subasta" end
    if vendor > 0 then return vendor, "vendedor" end
    return nil
end

-- De quién es un precio, para enseñarlo
function ns.SourceName(src)
    if src == "yo" then return ns.L("tuyo") end
    if src == "semilla" then return ns.L("precios de referencia") end
    if type(src) == "string" and src:sub(1, 4) == "red:" then return src:sub(5) end
    return src and tostring(src) or nil
end

-- ¿Vendo o espero?
-- Con un precio de hace más de 3 días el consejo sigue saliendo, comparado con la semana anterior a
-- ese precio, pero marcado como viejo (r.old) con la fecha y de quién es: hay que confirmarlo.
function ns.Advice(id, m)
    m = m or ns.Market()
    local current, t, src = ns.Price(id, m)
    if not current then
        return { code = "none", label = ns.L("Sin precio"), color = "888888", detail = ns.L("No ha salido en ningún escaneo todavía.") }
    end
    local old = t and time() - t > 3 * DAY or false
    local today = math.floor((old and t or time()) / DAY)
    local past, recent, older = {}, {}, {}
    for d, p in pairs(m.days[id] or {}) do
        local age = today - d
        if age >= 1 and age <= 7 then past[#past + 1] = p end
        if age >= 0 and age <= 3 then recent[#recent + 1] = p elseif age > 3 and age <= 10 then older[#older + 1] = p end
    end
    local normal = ns.Median(past)
    local r = { current = current, normal = normal, points = #past, t = t, src = src, old = old }
    local function Done()
        if old then
            r.detail = (r.detail or "") .. "\n" .. (ns.L("Ojo: precio de %s (%s). Puede haber cambiado: escanea antes de vender.")):format(
                ns.Ago(t), ns.SourceName(src) or "?")
        end
        return r
    end
    if not normal then
        r.code, r.label, r.color = "learn", ns.L("Sin historial"), "aaaaaa"
        r.detail = ns.L("Aún no hay días anteriores con los que comparar.")
        return Done()
    end
    local ratio = current / normal
    r.ratio = ratio
    local pct = math.floor((ratio - 1) * 100 + 0.5)
    local pctText = (pct >= 0 and "+" or "") .. pct .. "%"
    local few = #past < 3 and ns.L(" (pocos días de datos)") or ""
    local falling = #recent >= 2 and #older >= 2 and ns.Median(recent) < ns.Median(older) * FALLING
    if ratio >= HIGH then
        r.code, r.label, r.color = "sell", ns.L("VENDE"), "40ff40"
        r.detail = (ns.L("%s sobre lo normal de la semana")):format(pctText) .. few
    elseif ratio >= LOW then
        r.code, r.label, r.color = "ok", ns.L("Puedes vender"), "ffff40"
        r.detail = (ns.L("precio normal (%s)")):format(pctText) .. few
    elseif falling then
        r.code, r.label, r.color = "some", ns.L("Vende poco"), "ffa040"
        r.detail = (ns.L("%s, pero lleva días bajando: esperar puede no servir")):format(pctText)
    else
        r.code, r.label, r.color = "wait", ns.L("ESPERA"), "ff4040"
        r.detail = (ns.L("%s bajo lo normal: guárdalo y mira mañana")):format(pctText) .. few
    end
    return Done()
end

-- El último escaneo completo (tuyo o de Auctionator): ni los parciales ni los precios sueltos.
-- Los escaneos de antes de 4.9.3 no llevan la marca de parcial: cuenta como completo si trae
-- al menos el 80% de objetos del mayor escaneo guardado.
function ns.LastCompleteScan(m)
    local scans = (m or ns.HereMarket()).scans
    local most = 0
    for _, s in ipairs(scans) do most = math.max(most, s.n or 0) end
    for i = #scans, 1, -1 do
        local s = scans[i]
        if not s.partial and (s.n or 0) >= most * 0.8 then return s.t, s.who end
    end
    return nil
end

-- Cuándo es el último escaneo que conoces (tuyo, de Auctionator o compartido)
function ns.LastScan(m)
    m = m or ns.Market()
    local last = m.scans[#m.scans]
    local newest = m.newest ~= 0 and m.newest or nil
    local who = last and last.t >= (newest or 0) and last.who
        or (newest and (m.newestWho and ns.SourceName(m.newestWho) or ns.L("compartido")))
    if not newest and m ~= ns.db.market.Neutral and ns.SEED and ns.SEED.faction == ns.Faction() then
        return ns.SEED.time, ns.L("precios de referencia")
    end
    return newest, who
end

---------------------------------------------------------------------------
-- Importar el historial de los addons anteriores (Plan de Oro, Plan de Forja)
---------------------------------------------------------------------------
function ns.ImportOld()
    local imported = 0
    local function Take(prices, src)
        if type(prices) ~= "table" then return end
        for id, hist in pairs(prices) do
            if type(id) == "number" and type(hist) == "table" then
                for _, e in ipairs(hist) do
                    if type(e) == "table" and e.t and e.p then
                        ns.Observe(id, e.p, e.t, src)
                        imported = imported + 1
                    end
                end
            end
        end
    end
    local oro = rawget(_G, "PlanDeOroDB")
    if type(oro) == "table" and not ns.char.importedOro then
        Take(oro.prices, "Plan de Oro")
        ns.char.importedOro = true
    end
    local forja = rawget(_G, "PlanDeForjaDB")
    if type(forja) == "table" and not ns.char.importedForja then
        Take(forja.prices or forja.history, "Plan de Forja")
        ns.char.importedForja = true
    end
    if imported > 0 then ns.Print((ns.L("he traído %d precios de tus addons anteriores.")):format(imported)) end
end

---------------------------------------------------------------------------
-- Precio al pasar el ratón por un objeto: de qué subasta es y de cuándo
-- (se elige en «¿Vendo o espero?»: db.tipFaction y db.tipNeutral)
---------------------------------------------------------------------------
function ns.FactionAHName()
    return ns.L("Sub. facción")
end

-- Qué es cada subasta y dónde está, en corto (para las fichas de «¿Vendo o espero?»)
function ns.AHInfo(neutral)
    if neutral then
        return ns.L("Subasta neutral"), ns.L("La de los goblins: compran y venden los dos bandos."),
            ns.L("Gadgetzan (Tanaris), Bahía del Botín (Tuercespina) y Vista Eterna (Cuna del Invierno)")
    elseif ns.Faction() == "Horde" then
        return ns.L("Subasta de la Horda"), ns.L("La de tu bando, compartida entre sus capitales."),
            ns.L("Orgrimmar, Entrañas y Cima del Trueno")
    end
    return ns.L("Subasta de la Alianza"), ns.L("La de tu bando, compartida entre sus capitales."),
        ns.L("Ventormenta, Forjaz y Darnassus")
end

local function Coins(copper)
    local f = (C_CurrencyInfo and C_CurrencyInfo.GetCoinTextureString) or rawget(_G, "GetCoinTextureString")
    local ok, text = pcall(f or ns.Money, copper)
    return ok and text or ns.Money(copper)
end

ns.Coins = Coins

local function TipLine(tip, label, cur)
    if not cur then return false end
    local old = not cur.t or time() - cur.t > 3 * DAY
    local c = old and 0.6 or 1
    tip:AddDoubleLine(label .. " |cff999999· " .. ns.Ago(cur.t) .. "|r", Coins(cur.p), old and 0.6 or 1, old and 0.6 or 0.82, old and 0.6 or 0, c, c, c)
    return true
end

function ns.AddPriceTip(tip, id, show)
    local db = ns.db
    if not (db and tip and tip.AddDoubleLine) or ns.IsSecret(id) or not id then return end
    if tip.IsForbidden and tip:IsForbidden() then return end
    -- solo lo apuntado por nosotros: el precio de Auctionator puede ser de cualquiera de las dos
    local any = db.tipFaction and TipLine(tip, ns.L("S. facción"), ns.Market().cur[id])
    local neutral = db.market.Neutral
    if db.tipNeutral and neutral then any = TipLine(tip, ns.L("S. neutral"), neutral.cur[id]) or any end
    if any and show then tip:Show() end
end

-- Los precios de Auctionator (la línea «Subasta» al pasar el ratón y el coste y beneficio de las recetas): son
-- opciones suyas, aquí solo se encienden y se apagan, las dos cosas a la vez. No distinguen entre la subasta de tu
-- bando y la neutral, así que vienen apagadas (una sola vez: luego manda lo que elijas).
local function AuctionatorConfig()
    local a = rawget(_G, "Auctionator")
    local c = a and a.Config
    if c and c.Get and c.Set and c.Options and c.Options.AUCTION_TOOLTIPS and rawget(_G, "AUCTIONATOR_CONFIG") then
        return c, c.Options.AUCTION_TOOLTIPS
    end
end
function ns.AuctionatorTip()
    local c, key = AuctionatorConfig()
    if not c then return nil end
    return c.Get(key) and true or false
end
function ns.SetAuctionatorTip(on)
    local c, key = AuctionatorConfig()
    if not c then return end
    c.Set(key, on and true or false)
    ns.SetAuctionatorCraft(on)
end
-- Coste y beneficio de Auctionator en la ventana de profesiones (su botón de buscar materiales no se toca).
-- Devuelve true si ha cambiado algo.
function ns.SetAuctionatorCraft(on)
    local c = AuctionatorConfig()
    if not c then return false end
    on = on and true or false
    local changed = false
    for _, name in ipairs({ "CRAFTING_INFO_SHOW_COST", "CRAFTING_INFO_SHOW_PROFIT" }) do
        local key = c.Options[name]
        if key and (c.Get(key) and true or false) ~= on then
            c.Set(key, on)
            changed = true
        end
    end
    local f = rawget(_G, "AuctionatorCraftingInfoProfessionsFrame")
    if changed and f and f.UpdateTotal and f:IsVisible() then pcall(f.UpdateTotal, f) end
    return changed
end
ns.On("PLAYER_LOGIN", function()
    ns.After(3, function()
        local db = ns.db
        if not db or (db.auctionatorTipOff and db.auctionatorCraftOff) then return end
        local on = ns.AuctionatorTip()
        if on == nil then return end
        -- quien ya eligió en 4.14 la encendió a propósito: se le respeta también en las recetas
        local chosen = db.auctionatorTipOff and on
        local tipNow = on and not chosen
        db.auctionatorTipOff, db.auctionatorCraftOff = true, true
        if chosen then return end
        local craftNow = ns.SetAuctionatorCraft(false)
        if tipNow then
            ns.SetAuctionatorTip(false)
            ns.Print(ns.L("he apagado los precios de Auctionator al pasar el ratón y en las recetas: no distinguen la subasta neutral. Se encienden en «¿Vendo o espero?»."))
        elseif craftNow then
            ns.Print(ns.L("he apagado el coste y beneficio de Auctionator en las recetas: ahora salen con nuestros precios. Se enciende en «¿Vendo o espero?»."))
        end
    end)
end)

local function TipItem(tip, data)
    if data and data.id then return data.id end
    local link = tip.GetItem and select(2, tip:GetItem())
    if not link or ns.IsSecret(link) then return nil end
    return tonumber(link:match("item:(%d+)"))
end

local function HookPriceTip()
    if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
        TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tip, data)
            if tip ~= GameTooltip and tip ~= rawget(_G, "ItemRefTooltip") then return end
            ns.Safe("precio (ratón)", function() ns.AddPriceTip(tip, TipItem(tip, data)) end)
        end)
        return
    end
    for _, tt in ipairs({ GameTooltip, rawget(_G, "ItemRefTooltip") }) do
        pcall(tt.HookScript, tt, "OnTooltipSetItem", function(self)
            ns.Safe("precio (ratón)", function() ns.AddPriceTip(self, TipItem(self), true) end)
        end)
    end
end
ns.Safe("precio (ratón)", HookPriceTip)
