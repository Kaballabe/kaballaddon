-- Plan de Encargos: los encargos que conoce este jugador, el calendario y el canal del addon.
--   * El calendario es la fuente de verdad: se repasa al entrar, cada 10 minutos y al abrir el tablón.
--   * El canal oculto del addon da los avisos al momento (nuevo, cogido, hecho, soltado, recibido...).
--   * Crear, apuntarse y editar un evento piden un clic, y editar o apuntarse además que el evento
--     esté abierto: al elegir un encargo en el tablón se abre su evento por detrás, y si al pulsar
--     el botón aún no estaba abierto, se abre y se pide volver a pulsar.
local ADDON, ns = ...
local K = Kaballaddon
local M = "e"   -- módulo en el canal

ns.listeners = {}
function ns.Changed()
    for _, fn in ipairs(ns.listeners) do K.Safe("encargos refrescar", fn) end
end

---------------------------------------------------------------------------
-- Base de datos
---------------------------------------------------------------------------
function ns.InitDB()
    KbEncargosDB = KbEncargosDB or {}
    local db = KbEncargosDB
    db.reqs = db.reqs or {}
    db.dismissed = db.dismissed or {}
    db.popped = db.popped or {}
    db.tips = db.tips or {}
    db.opts = db.opts or {}
    if db.opts.popup == nil then db.opts.popup = true end
    ns.db = db
    -- historial: lo cerrado o caducado hace más de 30 días se olvida
    local old = time() - 30 * ns.DAY
    for code, r in pairs(db.reqs) do
        if (r.date or 0) < old and (r.state ~= "ab" or (r.seen or 0) < old) then
            db.reqs[code] = nil; db.dismissed[code] = nil; db.popped[code] = nil
        end
    end
end

function ns.Get(code) return code and ns.db.reqs[code] end

-- Junta lo que llega (del calendario o del canal) con lo que ya se sabía
function ns.Merge(r, from)
    if not (r and r.code) then return nil end
    local cur = ns.db.reqs[r.code]
    if not cur then
        cur = { code = r.code, drop = {}, done = {}, roles = {}, takers = {} }
        ns.db.reqs[r.code] = cur
        cur.new = true
    end
    for _, k in ipairs({ "type", "item", "qty", "prof", "slots", "mats", "target", "lv", "label", "creator", "date", "note" }) do
        if r[k] ~= nil then cur[k] = r[k] end
    end
    -- el estado solo avanza (abierto -> recibido o cancelado)
    if r.state and (cur.state == nil or cur.state == "ab") then cur.state = r.state end
    for _, n in ipairs(r.drop or {}) do
        if not ns.IsDropped(cur, n) then cur.drop[#cur.drop + 1] = n end
    end
    if from == "cal" and r.takers then
        -- los del calendario mandan; los que solo conocíamos por el canal se quedan si son recientes
        local keep = {}
        for _, v in ipairs(cur.takers) do
            if v.net and (time() - (v.t or 0)) < 600 then
                local found = false
                for _, w in ipairs(r.takers) do if ns.Same(w.name, v.name) then found = true end end
                if not found then keep[#keep + 1] = v end
            end
        end
        cur.takers = {}
        for _, v in ipairs(r.takers) do cur.takers[#cur.takers + 1] = v end
        for _, v in ipairs(keep) do cur.takers[#cur.takers + 1] = v end
        cur.cal = time()
        cur.net = nil
    end
    cur.seen = time()
    return cur
end

function ns.AddTaker(r, name, role)
    if not (r and name) then return end
    for _, v in ipairs(r.takers) do if ns.Same(v.name, name) then
        if role then r.roles[ns.First(name)] = role end
        return
    end end
    r.takers[#r.takers + 1] = { name = name, status = 6, t = time(), net = true }
    if role then r.roles[ns.First(name)] = role end
end

---------------------------------------------------------------------------
-- Calendario
---------------------------------------------------------------------------
ns.cal = { busy = false, last = nil, openCode = nil }

local function CalendarUIOpen()
    local f = rawget(_G, "CalendarFrame")
    return f and f.IsShown and f:IsShown()
end

local function Usable()
    return K.Cal and K.Cal.Scan and C_Calendar and not (K.Cal.Missing and K.Cal.Missing())
end

local function EpochOf(t)
    if type(t) ~= "table" or K.IsSecret(t.hour) or not t.year or t.year < 2000 then return nil end
    return time({ year = t.year, month = t.month, day = t.monthDay or t.day, hour = t.hour or 0, min = t.minute or 0, sec = 0 })
end

-- Lee el evento que está abierto
local function ReadOpen()
    local okI, info = pcall(C_Calendar.GetEventInfo)
    if not (okI and type(info) == "table") then return nil end
    local d = { title = info.title, desc = info.description, creator = info.creator, takers = {} }
    if K.IsSecret(d.desc) or K.IsSecret(d.title) then return nil end
    local st = type(info.time) == "table" and info.time or (type(info.startTime) == "table" and info.startTime) or nil
    d.date = EpochOf(st)
    local okN, n = pcall(C_Calendar.GetNumInvites)
    for i = 1, (okN and type(n) == "number" and math.min(n, 40) or 0) do
        local okV, inv = pcall(C_Calendar.EventGetInvite, i)
        if okV and type(inv) == "table" and type(inv.name) == "string" and not K.IsSecret(inv.name) then
            local e = { name = inv.name, status = not K.IsSecret(inv.inviteStatus) and inv.inviteStatus or nil }
            if C_Calendar.EventGetInviteResponseTime then
                local okT, t = pcall(C_Calendar.EventGetInviteResponseTime, i)
                if okT then e.t = EpochOf(t) end
            end
            d.takers[#d.takers + 1] = e
        end
    end
    return d
end

-- De un evento leído, el encargo (o nil si no es un encargo)
local function FromEvent(ev, d)
    if not d then return nil end
    local r = ns.Decode(d.desc)
    if not r then return nil end
    local label = ns.ParseTitle(d.title or ev.title)
    r.label = r.label or label
    r.creator = d.creator
    r.takers = d.takers
    if not d.date and ev.year and ev.month then
        d.date = time({ year = ev.year, month = ev.month, day = ev.day, hour = ev.hour or 21, min = ev.minute or 0, sec = 0 })
    end
    r.date = d.date
    return r
end

-- Abre un evento y espera a que el juego lo cargue
local function OpenEv(ev, cb)
    local ok = pcall(C_Calendar.OpenEvent, ev.off, ev.day, ev.i)
    if not ok then cb(nil) return end
    K.Cal.Wait("CALENDAR_OPEN_EVENT", 4, function()
        local d = ReadOpen()
        local r = FromEvent(ev, d)
        ns.cal.openCode = r and r.code or nil
        cb(r, d)
    end)
end

local function KBEvents()
    local out = {}
    for _, ev in ipairs(K.Cal.Scan(40)) do
        if ev.read == "legible" and type(ev.title) == "string" and ev.title:find("^%[KB%]")
            and not ev.title:find("Prueba Kaballaddon", 1, true) then
            out[#out + 1] = ev
        end
    end
    return out
end

-- Repasa todos los encargos del calendario. cb(número leídos)
function ns.Sync(cb, quiet)
    if not Usable() or not (IsInGuild and IsInGuild()) then if cb then cb(nil) end return end
    if ns.cal.busy or CalendarUIOpen() or (InCombatLockdown and InCombatLockdown()) then
        if cb then K.After(5, function() ns.Sync(cb, quiet) end) end
        return
    end
    ns.cal.busy = true
    pcall(C_Calendar.OpenCalendar)
    K.Cal.Wait("CALENDAR_UPDATE_EVENT_LIST", 4, function()
        local list = KBEvents()
        local found = {}
        local function Next(k)
            local ev = list[k]
            if not ev then
                ns.cal.busy = false
                ns.cal.last = time()
                ns.db.lastSync = time()
                -- los abiertos que ya no están en el calendario (y aún no han pasado): borrados a mano
                for code, r in pairs(ns.db.reqs) do
                    if not found[code] and r.cal and r.state == "ab" and (r.date or 0) > time() then r.gone = true end
                end
                if C_Calendar.CloseEvent then pcall(C_Calendar.CloseEvent) end
                ns.cal.openCode = nil
                ns.Changed()
                if cb then cb(#list) end
                return
            end
            K.After(k > 1 and 0.8 or 0, function()
                OpenEv(ev, function(r)
                    if r then
                        found[r.code] = true
                        local cur = ns.Merge(r, "cal")
                        if cur then cur.gone = nil end
                    end
                    Next(k + 1)
                end)
            end)
        end
        Next(1)
    end)
end

-- Busca y abre el evento de un encargo. cb(ok)
function ns.OpenRequest(rec, cb)
    if not (Usable() and rec) then if cb then cb(false) end return end
    if ns.cal.openCode == rec.code and C_Calendar.IsEventOpen and C_Calendar.IsEventOpen() then
        if cb then cb(true) end
        return
    end
    if ns.cal.busy then if cb then cb(false, "busy") end return end
    ns.cal.busy = true
    pcall(C_Calendar.OpenCalendar)
    K.Cal.Wait("CALENDAR_UPDATE_EVENT_LIST", 4, function()
        local list = KBEvents()
        -- primero los del mismo día y con el mismo título
        local want = rec.date and date("*t", rec.date)
        table.sort(list, function(a, b)
            local sa = (want and a.day == want.day and a.month == want.month) and 0 or 1
            local sb = (want and b.day == want.day and b.month == want.month) and 0 or 1
            if sa ~= sb then return sa < sb end
            return (a.off * 40 + a.day) < (b.off * 40 + b.day)
        end)
        local function Next(k)
            local ev = list[k]
            if not ev then ns.cal.busy = false; ns.cal.openCode = nil; if cb then cb(false) end return end
            local label = ns.ParseTitle(ev.title)
            if rec.label and label and not (rec.label:find(label, 1, true) or label:find(rec.label, 1, true)) then
                Next(k + 1) return
            end
            K.After(k > 1 and 0.5 or 0, function()
                OpenEv(ev, function(r)
                    if r and r.code == rec.code then
                        ns.Merge(r, "cal")
                        ns.cal.busy = false
                        ns.Changed()
                        if cb then cb(true) end
                    else
                        Next(k + 1)
                    end
                end)
            end)
        end
        Next(1)
    end)
end

-- Deja abierto por detrás el evento de un encargo, para que el próximo clic funcione a la primera
function ns.Preopen(rec)
    if rec and ns.cal.openCode ~= rec.code and not ns.cal.busy then ns.OpenRequest(rec) end
end

local function IsOpen(rec)
    return ns.cal.openCode == rec.code and C_Calendar.IsEventOpen and C_Calendar.IsEventOpen()
end

-- Hace algo con el evento abierto; si no lo estaba, lo abre, lo intenta y, si no se deja,
-- pide volver a pulsar. fn() devuelve true si cree que lo ha hecho; check() lo comprueba.
local function WithEvent(rec, what, fn, check, done)
    local function Verify()
        K.After(1.2, function()
            ns.cal.openCode = nil
            ns.OpenRequest(rec, function(ok)
                local good = ok and check()
                if done then done(good) end
                ns.Changed()
            end)
        end)
    end
    if IsOpen(rec) then
        if fn() then Verify() return end
    end
    ns.OpenRequest(rec, function(ok, why)
        if not ok then
            ns.Print(why == "busy" and ns.L("estoy leyendo el calendario: vuelve a pulsar en unos segundos.")
                or ns.L("no encuentro este encargo en el calendario."))
            if done then done(false, "nofound") end
            return
        end
        -- intento sin clic: si el juego lo pide, se ve al comprobar
        fn()
        K.After(1.2, function()
            ns.cal.openCode = nil
            ns.OpenRequest(rec, function(ok2)
                if ok2 and check() then
                    if done then done(true) end
                else
                    ns.Print((ns.L("ya está abierto: vuelve a pulsar «%s» para terminar.")):format(what))
                    if done then done(false, "again") end
                end
                ns.Changed()
            end)
        end)
    end)
end

---------------------------------------------------------------------------
-- Publicar (pide un clic: llamarlo desde el botón)
---------------------------------------------------------------------------
-- spec = { type, item, label, qty, prof, mats, target, days, dayOffset, hour, minute, slots, lv, note }
function ns.Publish(spec)
    local r = {
        code = ns.NewCode(), type = spec.type, item = spec.item, label = ns.Cut(ns.Clean(spec.label), 60),
        qty = spec.qty or 1, prof = spec.prof, mats = spec.mats, target = spec.target, slots = spec.slots or "1",
        lv = spec.lv, note = ns.Cut(ns.Clean(spec.note), 80), state = "ab", creator = ns.MeFull(), drop = {},
    }
    if r.label == "" then return false, ns.L("Escribe qué necesitas.") end
    local group = ns.TYPE[r.type] and ns.TYPE[r.type].group
    local when
    if group then
        local base = date("*t", time() + (spec.dayOffset or 0) * ns.DAY)
        when = time({ year = base.year, month = base.month, day = base.day, hour = spec.hour or 21, min = spec.minute or 0, sec = 0 })
        if when < time() then when = when + ns.DAY end
    else
        local base = date("*t", time() + (spec.days or 7) * ns.DAY)
        when = time({ year = base.year, month = base.month, day = base.day, hour = 21, min = 0, sec = 0 })
    end
    r.date = when
    local tm = date("*t", when)
    local okCan, can = pcall(C_Calendar.CanAddEvent)
    local created, err = false, nil
    if Usable() and (not okCan or can ~= false) then
        local steps = {
            function() C_Calendar.CreateGuildSignUpEvent() end,
            function() C_Calendar.EventSetTitle(ns.Title(r)) end,
            function() C_Calendar.EventSetDescription(ns.Description(r)) end,
            function() C_Calendar.EventSetDate(tm.month, tm.day, tm.year) end,
            function() C_Calendar.EventSetTime(tm.hour, tm.min) end,
            function()
                local E = Enum and Enum.CalendarEventType
                if E and E.Other and C_Calendar.EventSetType then C_Calendar.EventSetType(E.Other) end
            end,
            function() C_Calendar.AddEvent() end,
        }
        created = true
        for n, fn in ipairs(steps) do
            local ok, e = pcall(fn)
            if not ok then created = false; err = e; ns.Log("publicar " .. n, e); break end
        end
    end
    local rec = ns.Merge(r, "me")
    if not created then rec.net = true end
    rec.new = nil
    ns.db.popped[rec.code] = true
    ns.Send("N", rec)
    if created then
        ns.Print((ns.L("encargo publicado: %s. Está en el calendario de la hermandad (%s).")):format(ns.Label(rec), ns.Deadline(rec)))
        -- se comprueba al rato que de verdad está
        K.After(4, function() ns.Sync() end)
    else
        ns.Print(ns.L("no he podido ponerlo en el calendario (puede que tu rango no pueda crear eventos de hermandad). Lo verán los que estén conectados con el addon; pide a un oficial que lo publique si quieres que quede guardado."))
    end
    ns.Changed()
    return true, rec, err
end

---------------------------------------------------------------------------
-- Coger, soltar, hecho, recibido, cancelar
---------------------------------------------------------------------------
function ns.Take(rec, role)
    if not rec or ns.IsMine(rec) then return end
    if ns.IsDropped(rec, ns.Me()) then
        ns.Print(ns.L("ya soltaste este encargo: no puedes volver a cogerlo.")) return
    end
    if rec.net then
        -- solo existe en el canal (no se pudo guardar en el calendario)
        ns.AddTaker(rec, ns.MeFull(), role)
        ns.Send("T", rec, role or "")
        ns.AfterTake(rec)
        return
    end
    WithEvent(rec, ns.L("Coger"),
        function()
            local ok = pcall(C_Calendar.EventSignUp)
            return ok
        end,
        function() return ns.HasTaken(rec, ns.Me()) ~= nil end,
        function(ok)
            if ok then
                ns.Send("T", rec, role or "")
                if role then rec.roles[ns.Me()] = role end
                ns.AfterTake(rec)
            end
        end)
end

function ns.AfterTake(rec)
    local where = ns.HasTaken(rec, ns.Me())
    if where == "got" then
        ns.Print((ns.L("es tuyo: %s. Cuando lo tengas, pulsa «Hecho» en el tablón.")):format(ns.Label(rec)))
    elseif where == "wait" then
        local got = ns.Takers(rec)
        ns.Print((ns.L("lo ha cogido %s antes que tú: quedas en lista de espera por si lo suelta.")):format(ns.First(got[1] and got[1].name) or "?"))
    end
    ns.Changed()
end

function ns.Drop(rec)
    if not rec then return end
    if not ns.IsDropped(rec, ns.Me()) then rec.drop[#rec.drop + 1] = ns.Me() end
    if rec.done then rec.done[ns.Me()] = nil end
    ns.Send("S", rec)
    ns.Print((ns.L("has soltado %s. Sigues apuntado en el calendario, pero ya no cuenta: pasa al siguiente.")):format(ns.Label(rec)))
    ns.Changed()
end

function ns.Done(rec)
    if not rec then return end
    rec.done[ns.Me()] = time()
    ns.Send("H", rec)
    ns.Print((ns.L("le he dicho a %s que ya está hecho. Dáselo en mano (comercio) o por correo.")):format(ns.First(rec.creator) or "?"))
    ns.Changed()
end

-- Recibido o cancelado: lo guarda quien lo pidió en el evento (título y descripción).
-- Si el juego pide otro clic, el encargo queda con rec.want y el botón dice «Terminar».
local function Close(rec, state, word, after)
    local copy = {}
    for k, v in pairs(rec) do copy[k] = v end
    copy.state = state
    local function Finish(ok)
        if ok then
            rec.state = state
            rec.want = nil
            ns.Send(state == "re" and "R" or "C", rec)
            if after then after() end
        else
            rec.want = state
        end
        ns.Changed()
    end
    if rec.net then Finish(true) return end
    WithEvent(rec, word,
        function()
            local ok1 = pcall(C_Calendar.EventSetTitle, ns.Title(copy))
            local ok2 = pcall(C_Calendar.EventSetDescription, ns.Description(copy))
            local ok3 = pcall(C_Calendar.UpdateEvent)
            return ok1 and ok2 and ok3
        end,
        function() return ns.lastRead == state end,
        Finish)
end

function ns.Received(rec)
    if not rec or not ns.IsMine(rec) then return end
    Close(rec, "re", ns.L("Recibido"), function()
        ns.Print((ns.L("%s marcado como recibido.")):format(ns.Label(rec)))
        local got = ns.Takers(rec)
        local who = got[1] and got[1].name
        if who and ns.ShowTip then ns.ShowTip(rec, who) end
    end)
end

function ns.Cancel(rec)
    if not rec or not ns.IsMine(rec) then return end
    Close(rec, "ca", ns.L("Cancelar"), function()
        ns.Print((ns.L("%s cancelado.")):format(ns.Label(rec)))
    end)
end

-- Lo que se cambió por el canal (soltados) se guarda en el evento cuando el que lo pidió pulsa
function ns.SaveChanges(rec)
    if not rec or not ns.IsMine(rec) then return end
    WithEvent(rec, ns.L("Guardar"),
        function()
            local ok1 = pcall(C_Calendar.EventSetDescription, ns.Description(rec))
            local ok2 = pcall(C_Calendar.UpdateEvent)
            return ok1 and ok2
        end,
        function() return true end,
        function(ok) if ok then rec.dirty = nil end end)
end

---------------------------------------------------------------------------
-- Canal del addon
---------------------------------------------------------------------------
function ns.Send(kind, rec, a, b, channel, target)
    if not (K.Comm and rec) then return end
    if kind == "N" then
        K.Comm.Send(M, "N", { ns.Encode(rec), rec.label or "", rec.creator or ns.MeFull(), rec.date or 0, rec.note or "", rec.net and 1 or 0 }, channel, target)
    else
        K.Comm.Send(M, kind, { rec.code, a or "", b or "" }, channel, target)
    end
end

local function OnNew(sender, data, label, creator, when, note, net)
    local r = ns.Decode(data)
    if not r then return end
    r.label = label ~= "" and label or nil
    r.creator = (creator ~= "" and creator) or sender
    r.date = tonumber(when)
    r.note = note ~= "" and note or nil
    local known = ns.Get(r.code)
    local rec = ns.Merge(r, "net")
    if net == "1" and not rec.cal then rec.net = true end
    if not known and ns.OnNewRequest then ns.OnNewRequest(rec) end
    ns.Changed()
end

local handlers = {
    N = OnNew,
    T = function(sender, code, role)
        local rec = ns.Get(code); if not rec then return end
        ns.AddTaker(rec, sender, role ~= "" and role or nil)
        if ns.IsMine(rec) then
            local where = ns.HasTaken(rec, sender)
            ns.Print((where == "got" and ns.L("%s ha cogido tu encargo: %s.") or ns.L("%s se ha apuntado en espera a tu encargo: %s.")):format(ns.First(sender), ns.Label(rec)))
        end
        ns.Changed()
    end,
    S = function(sender, code)
        local rec = ns.Get(code); if not rec then return end
        if not ns.IsDropped(rec, sender) then rec.drop[#rec.drop + 1] = ns.First(sender) end
        if ns.IsMine(rec) then
            rec.dirty = true
            ns.Print((ns.L("%s ha soltado tu encargo: %s. Pasa al siguiente de la lista.")):format(ns.First(sender), ns.Label(rec)))
        end
        ns.Changed()
    end,
    H = function(sender, code)
        local rec = ns.Get(code); if not rec then return end
        rec.done[ns.First(sender)] = time()
        if ns.IsMine(rec) then
            ns.Print((ns.L("%s dice que ya ha hecho tu encargo: %s. Cuando te llegue, pulsa «Recibido».")):format(ns.First(sender), ns.Label(rec)))
            if ns.AskReceived then ns.AskReceived(rec, sender) end
        end
        ns.Changed()
    end,
    R = function(sender, code)
        local rec = ns.Get(code); if not rec or not ns.Same(sender, rec.creator) then return end
        rec.state = "re"
        if ns.HasTaken(rec, ns.Me()) == "got" then
            ns.Print((ns.L("%s ha recibido tu encargo: %s. ¡Gracias!")):format(ns.First(sender), ns.Label(rec)))
        end
        ns.Changed()
    end,
    C = function(sender, code)
        local rec = ns.Get(code); if not rec or not ns.Same(sender, rec.creator) then return end
        rec.state = "ca"
        if ns.HasTaken(rec, ns.Me()) then
            ns.Print((ns.L("%s ha cancelado el encargo que tenías: %s.")):format(ns.First(sender), ns.Label(rec)))
        end
        ns.Changed()
    end,
    P = function(sender, code, amount)
        local rec = ns.Get(code)
        local g = tonumber(amount) or 0
        ns.Print((ns.L("%s te ha dado %s de propina por %s. ¡Bien hecho!")):format(ns.First(sender),
            GetCoinTextureString and GetCoinTextureString(g) or (math.floor(g / 10000) .. " oro"), rec and ns.Label(rec) or "?"))
    end,
    -- alguien acaba de entrar y pregunta: le cuento lo que sé que el calendario no guarda
    Q = function(sender)
        local delay = 1 + math.random() * 3
        K.After(delay, function()
            for _, rec in pairs(ns.db.reqs) do
                if rec.state == "ab" and (rec.date or 0) > time() - ns.DAY then
                    if ns.IsMine(rec) and (rec.net or not rec.cal) then ns.Send("N", rec, nil, nil, "WHISPER", sender) end
                    local mine = ns.HasTaken(rec, ns.Me())
                    if mine then ns.Send("T", rec, rec.roles[ns.Me()] or "", nil, "WHISPER", sender) end
                    if rec.done[ns.Me()] then ns.Send("H", rec, nil, nil, "WHISPER", sender) end
                    if ns.IsDropped(rec, ns.Me()) then ns.Send("S", rec, nil, nil, "WHISPER", sender) end
                end
            end
        end)
    end,
}

function ns.InitNet()
    for kind, fn in pairs(handlers) do
        K.Comm.Register(M, kind, function(sender, ...)
            if K.IsMe(sender) then return end
            fn(sender, ...)
        end)
    end
end

-- Para comprobar Close: el último estado leído del calendario
local merge = ns.Merge
ns.Merge = function(r, from)
    if from == "cal" then ns.lastRead = r.state end
    return merge(r, from)
end
