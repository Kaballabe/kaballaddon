-- Kaballaddon: prueba del historial del chat de hermandad.
-- Los encargos usarán el historial del chat de hermandad (lo guarda el servidor) para que se
-- vean aunque quien los publicó ya no esté conectado. Antes de construir eso hay que saber, en
-- Forever, si el addon puede leer ese historial y hasta cuántos días atrás llega.
--   /kb historial          lee el historial y dice hasta dónde llega
--   /kb historial prueba   además manda una línea de prueba al chat de hermandad y la busca
-- El resultado queda en KaballaddonDB.historyDiag (se puede mirar fuera del juego).
local ADDON, K = ...

local H = {}
K.History = H

local MAX_ROUNDS = 25
local WANT_DAYS = 10
local running

local function Need(name)
    return C_Club and C_Club[name] ~= nil
end

local function Report(text)
    K.Print(text)
    if running and running.lines then running.lines[#running.lines + 1] = text end
end

local function GuildStream(clubId)
    local ok, streams = pcall(C_Club.GetStreams, clubId)
    if not ok or type(streams) ~= "table" then return nil end
    local want = Enum and Enum.ClubStreamType and Enum.ClubStreamType.Guild
    for _, s in ipairs(streams) do
        if want ~= nil and s.streamType == want then return s.streamId end
    end
    -- sin Enum: el primero que no sea el de oficiales
    local officer = Enum and Enum.ClubStreamType and Enum.ClubStreamType.Officers
    for _, s in ipairs(streams) do
        if officer == nil or s.streamType ~= officer then return s.streamId end
    end
    return nil
end

local function Epoch(id) -- microsegundos -> segundos
    return id and id.epoch and (id.epoch / 1000000) or nil
end

local function Collect(st)
    local okR, ranges = pcall(C_Club.GetMessageRanges, st.club, st.stream)
    if not okR or type(ranges) ~= "table" then return end
    for _, r in ipairs(ranges) do
        local okM, msgs = pcall(C_Club.GetMessagesInRange, st.club, st.stream, r.oldestMessageId, r.newestMessageId)
        if okM and type(msgs) == "table" then
            for _, m in ipairs(msgs) do
                local id = m.messageId
                local key = id and (tostring(id.epoch) .. ":" .. tostring(id.position))
                if key and not st.seen[key] then
                    st.seen[key] = true
                    st.n = st.n + 1
                    local t = Epoch(id)
                    if t then
                        if not st.oldest or t < st.oldest then st.oldest, st.oldestId = t, id end
                        if not st.newest or t > st.newest then st.newest = t end
                    end
                    local content = m.content
                    if t and (not st.lastT or t >= st.lastT) then
                        st.lastT = t
                        local who = m.author and m.author.name
                        st.last = { t = t, who = (not K.IsSecret(who)) and who or "?",
                            text = (type(content) == "string" and not K.IsSecret(content)) and content:sub(1, 80) or "(oculto)" }
                    end
                    if K.IsSecret(content) then st.secret = true
                    elseif type(content) == "string" and content:find("^|K.-|k$") then
                        -- Forever guarda el texto del historial como una referencia protegida (|K...|k):
                        -- se ve al pintarla en el chat, pero el addon no puede leer lo que dice
                        st.protected = (st.protected or 0) + 1
                    elseif type(content) == "string" then
                        if content:find("[KB", 1, true) then st.kb = st.kb + 1 end
                        if st.code and content:find(st.code, 1, true) then st.found = true end
                    end
                end
            end
        end
    end
end

local function Day(t)
    return t and date("%d/%m %H:%M", math.floor(t)) or "?"
end

local function Finish(st)
    running = nil
    if st.focused and C_Club.UnfocusStream then pcall(C_Club.UnfocusStream, st.club, st.stream) end
    local diag = { t = time(), n = st.n, kb = st.kb, secret = st.secret, protected = st.protected, rounds = st.rounds, test = st.code and (st.found or false) }
    if st.n == 0 then
        diag.summary = "0"
        Report(K.L("historial: no ha llegado ningún mensaje antiguo."))
    else
        local back = (time() - (st.oldest or time())) / K.DAY
        diag.oldest, diag.newest, diag.days = st.oldest, st.newest, math.floor(back * 10 + 0.5) / 10
        diag.summary = ("%d msg, %.1f d"):format(st.n, back)
        Report((K.L("historial: %d mensajes, del %s al %s (%s días). Líneas [KB]: %d.")):format(
            st.n, Day(st.oldest), Day(st.newest), ("%.1f"):format(back), st.kb))
        if st.secret then Report(K.L("el texto de los mensajes llega oculto (valor secreto): el addon no lo puede leer.")) end
        if st.protected then
            diag.summary = diag.summary .. ", protegido"
            Report((K.L("el texto de %d mensajes llega protegido (|K...|k): se ve en el chat, pero el addon no puede leer lo que dice.")):format(st.protected))
            Report(K.L("No sirve para guardar los encargos: el addon solo ve que hay mensajes, no su contenido."))
        elseif back >= 7 then Report(K.L("Llega a 7 días o más: sirve para guardar los encargos."))
        else Report(K.L("Llega a menos de 7 días: los encargos se guardarán solo en las copias de cada uno.")) end
    end
    if st.last then
        diag.last = st.last
        Report((K.L("último mensaje del historial: %s %s: %s")):format(Day(st.last.t), tostring(st.last.who), tostring(st.last.text)))
    end
    if st.code and st.protected and not st.found then
        Report(K.L("la línea de prueba está en el historial, pero protegida: el addon no la puede leer."))
    elseif st.code then
        Report(st.found and K.L("la línea de prueba SÍ aparece en el historial.") or K.L("la línea de prueba NO aparece en el historial."))
    end
    K.db.historyDiag = diag
    if K.RefreshMain then K.RefreshMain() end
end

local function Step(st)
    if running ~= st then return end
    local before = st.n
    Collect(st)
    st.rounds = st.rounds + 1
    local back = st.oldest and (time() - st.oldest) / K.DAY or 0
    if back >= WANT_DAYS or st.rounds >= MAX_ROUNDS or (st.rounds > 2 and st.n == before and st.waited) then
        Finish(st)
        return
    end
    st.waited = false
    local ok, already = pcall(C_Club.RequestMoreMessagesBefore, st.club, st.stream, st.oldestId, 100)
    if ok and already then
        st.waited = true
        K.After(0.2, function() Step(st) end)
    else
        -- espera al aviso de que han llegado mensajes, o 4 segundos
        st.waiting = true
        K.After(4, function()
            if st.waiting then st.waiting = false; st.waited = true; Step(st) end
        end)
    end
end

K.On("CLUB_MESSAGE_HISTORY_RECEIVED", function(clubId, streamId)
    local st = running
    if st and st.waiting and clubId == st.club and streamId == st.stream then
        st.waiting = false
        st.waited = true
        K.After(0.3, function() Step(st) end)
    end
end)

local function Start(code)
    for _, fn in ipairs({ "GetGuildClubId", "GetStreams", "RequestMoreMessagesBefore", "GetMessageRanges", "GetMessagesInRange" }) do
        if not Need(fn) then
            Report((K.L("esta versión del juego no deja leer el historial (falta %s)."):format("C_Club." .. fn)))
            K.db.historyDiag = { t = time(), missing = fn, summary = "falta " .. fn }
            return
        end
    end
    if not (IsInGuild and IsInGuild()) then Report(K.L("no estás en una hermandad.")); return end
    if K.Comm.Locked() then Report(K.L("ahora no se puede leer el chat (combate o encuentro). Prueba fuera de combate.")); return end
    local okC, club = pcall(C_Club.GetGuildClubId)
    local stream = okC and club and GuildStream(club)
    if not stream then
        Report(K.L("no encuentro el canal de la hermandad en las comunidades."))
        K.db.historyDiag = { t = time(), summary = "sin canal" }
        return
    end
    local st = { club = club, stream = stream, n = 0, kb = 0, seen = {}, rounds = 0, code = code, lines = {} }
    if C_Club.FocusStream then st.focused = pcall(C_Club.FocusStream, club, stream) end
    running = st
    Report(K.L("leyendo el historial del chat de hermandad... (unos segundos)"))
    Step(st)
end

local function SendGuild(text)
    if C_ChatInfo and C_ChatInfo.SendChatMessage then
        return pcall(C_ChatInfo.SendChatMessage, text, "GUILD")
    elseif SendChatMessage then
        return pcall(SendChatMessage, text, "GUILD")
    end
    return false
end

function H.Check(test)
    if running then Report(K.L("ya estoy leyendo el historial, espera un momento.")); return end
    if test then
        if not (IsInGuild and IsInGuild()) then Report(K.L("no estás en una hermandad.")); return end
        local code = "KB-" .. K.B36(math.random(36 ^ 3, 36 ^ 4 - 1))
        Report(K.L("mando una línea de prueba al chat de hermandad y la busco en 15 segundos."))
        SendGuild("[KB] " .. K.L("Prueba de historial de Kaballaddon (se puede ignorar)") .. " " .. code)
        K.After(15, function() Start(code) end)
    else
        Start(nil)
    end
end

function H.Running() return running ~= nil end

---------------------------------------------------------------------------
-- Prueba del calendario de hermandad (para Plan de Encargos)
---------------------------------------------------------------------------
-- El calendario lo guarda el servidor. La idea: cada encargo es un evento de hermandad con
-- inscripción; quien lo coge se apunta, y el servidor guarda a qué hora se apuntó cada uno.
-- Antes hay que saber si en Forever el addon puede leer el título, la descripción y la lista
-- de apuntados (o si llegan protegidos, como el historial del chat), y si puedes crear eventos.
--   /kb calendario           lee los eventos de los próximos 30 días
--   /kb calendario prueba    crea un evento "[KB] Prueba Kaballaddon" para mañana y lo vuelve a leer
--   /kb calendario borrar    borra los eventos de prueba que hayas creado tú
-- El resultado queda en KaballaddonDB.calendarDiag.
local Cal = {}
K.Calendar = Cal
local calBusy
local TEST_TITLE = "[KB] Prueba Kaballaddon"
local DONE_TITLE = "[KB] (hecho) Prueba Kaballaddon"
local function IsTest(title) return title == TEST_TITLE or title == DONE_TITLE end

local function CReport(text) K.Print(text, K.L("Calendario")) end

local function Readable(v)
    if v == nil then return "nil" end
    if K.IsSecret(v) then return "secreto" end
    if type(v) ~= "string" then return type(v) end
    if v:find("^|K.-|k$") then return "protegido" end
    return "legible"
end

-- Esperas de un solo uso a eventos del calendario
local waiters = {}
local function Wait(event, timeout, fn)
    local done = false
    local function finish(...)
        if done then return end
        done = true
        K.Safe("calendario", fn, ...)
    end
    waiters[event] = waiters[event] or {}
    table.insert(waiters[event], finish)
    K.After(timeout, finish)
end
for _, e in ipairs({ "CALENDAR_UPDATE_EVENT_LIST", "CALENDAR_OPEN_EVENT", "CALENDAR_NEW_EVENT" }) do
    K.On(e, function(...)
        local list = waiters[e]
        waiters[e] = nil
        if list then for _, fn in ipairs(list) do fn(...) end end
    end)
end

local function Missing()
    if not C_Calendar then return "C_Calendar" end
    for _, fn in ipairs({ "OpenCalendar", "SetAbsMonth", "GetMonthInfo", "GetNumDayEvents", "GetDayEvent", "OpenEvent", "GetEventInfo", "CanAddEvent" }) do
        if not C_Calendar[fn] then return "C_Calendar." .. fn end
    end
    if not (C_DateAndTime and C_DateAndTime.GetCurrentCalendarTime) then return "C_DateAndTime.GetCurrentCalendarTime" end
    return nil
end

-- Eventos (no festivos) de hoy a dentro de `days` días
local function Scan(days)
    local now = C_DateAndTime.GetCurrentCalendarTime()
    pcall(C_Calendar.SetAbsMonth, now.month, now.year)
    local out = {}
    local off, day = 0, now.monthDay
    local okM, mi = pcall(C_Calendar.GetMonthInfo, 0)
    local numDays = okM and mi and mi.numDays or 31
    for _ = 0, days do
        if day > numDays then
            off, day = off + 1, 1
            local ok2, mi2 = pcall(C_Calendar.GetMonthInfo, off)
            numDays = ok2 and mi2 and mi2.numDays or 31
        end
        local okN, cnt = pcall(C_Calendar.GetNumDayEvents, off, day)
        local okI, minfo = pcall(C_Calendar.GetMonthInfo, off)
        for i = 1, (okN and type(cnt) == "number" and cnt or 0) do
            local okE, ev = pcall(C_Calendar.GetDayEvent, off, day, i)
            if okE and type(ev) == "table" and ev.calendarType ~= "HOLIDAY" and ev.calendarType ~= "RAID_LOCKOUT" then
                local st = type(ev.startTime) == "table" and ev.startTime or nil
                out[#out + 1] = { off = off, day = day, i = i, title = ev.title, type = ev.calendarType,
                    read = Readable(ev.title),
                    month = okI and minfo and minfo.month or nil, year = okI and minfo and minfo.year or nil,
                    hour = st and st.hour or nil, minute = st and st.minute or nil }
            end
        end
        day = day + 1
    end
    return out
end

-- Abre un evento y lee su descripción, quién lo creó y la lista de apuntados
local function Detail(ev, cb)
    local okO = pcall(C_Calendar.OpenEvent, ev.off, ev.day, ev.i)
    if not okO then cb(nil) return end
    Wait("CALENDAR_OPEN_EVENT", 4, function()
        local d = {}
        local okI, info = pcall(C_Calendar.GetEventInfo)
        if okI and type(info) == "table" then
            d.desc, d.descRead = info.description, Readable(info.description)
            d.creator, d.creatorRead = info.creator, Readable(info.creator)
            d.type = info.calendarType
        end
        local okN, n = pcall(C_Calendar.GetNumInvites)
        d.invites = okN and type(n) == "number" and n or 0
        d.list = {}
        for k = 1, math.min(d.invites, 20) do
            local e = {}
            if C_Calendar.EventGetInvite then
                local okV, inv = pcall(C_Calendar.EventGetInvite, k)
                if okV and type(inv) == "table" then
                    e.read = Readable(inv.name)
                    e.name = e.read == "legible" and inv.name or e.read
                    e.status = not K.IsSecret(inv.inviteStatus) and inv.inviteStatus or nil
                end
            end
            if C_Calendar.EventGetInviteResponseTime then
                local okT, t = pcall(C_Calendar.EventGetInviteResponseTime, k)
                if okT and type(t) == "table" and not K.IsSecret(t.hour) and (t.year or 0) > 2000 then
                    e.resp = ("%02d/%02d %02d:%02d"):format(t.monthDay or 0, t.month or 0, t.hour or 0, t.minute or 0)
                end
            end
            d.list[#d.list + 1] = e
        end
        local first = d.list[1]
        if first then d.inviteName, d.inviteRead, d.inviteStatus = first.name, first.read, first.status end
        for _, e in ipairs(d.list) do if e.resp then d.response = e.resp; break end end
        if C_Calendar.EventCanEdit then
            local okC, c = pcall(C_Calendar.EventCanEdit)
            d.canEdit = okC and c or false
        end
        if C_Calendar.CloseEvent then pcall(C_Calendar.CloseEvent) end
        cb(d)
    end)
end

-- Para los módulos (Plan de Encargos): las mismas herramientas del calendario
K.Cal = K.Cal or {}
K.Cal.Wait, K.Cal.Readable, K.Cal.Scan, K.Cal.Missing = Wait, Readable, Scan, Missing

local function CanCreate()
    local okA, can = pcall(C_Calendar.CanAddEvent)
    local guild
    local fn = rawget(_G, "CanEditGuildEvent")
    if fn then
        local okG, g = pcall(fn)
        if okG then guild = g and true or false end
    end
    return okA and can and true or false, guild
end

-- Estado de cada apuntado (Enum.CalendarStatus)
local STATUS = { [0] = "invitado", [1] = "disponible", [2] = "no va", [3] = "confirmado", [4] = "fuera",
    [5] = "en espera", [6] = "inscrito", [7] = "no inscrito", [8] = "provisional" }

local function Run(code)
    local events = Scan(30)
    local guildN, read, prot, secret = 0, 0, 0, 0
    local pick
    for _, ev in ipairs(events) do
        if ev.type == "GUILD_EVENT" or ev.type == "GUILD_ANNOUNCEMENT" then guildN = guildN + 1 end
        if ev.read == "legible" then read = read + 1 elseif ev.read == "protegido" then prot = prot + 1 elseif ev.read == "secreto" then secret = secret + 1 end
        if code and ev.read == "legible" and IsTest(ev.title) then pick = ev end
    end
    -- sin código: los eventos de prueba (todos); si no hay, el primero de hermandad
    local tests = {}
    for _, ev in ipairs(events) do if ev.read == "legible" and IsTest(ev.title) then tests[#tests + 1] = ev end end
    if not pick then pick = tests[1] end
    if not pick then
        for _, ev in ipairs(events) do
            if (ev.type == "GUILD_EVENT" or ev.type == "GUILD_ANNOUNCEMENT") and not pick then pick = ev end
        end
    end
    local canAdd, canGuild = CanCreate()
    local diag = { t = time(), events = #events, guild = guildN, titleRead = read, titleProt = prot, titleSecret = secret,
        canAdd = canAdd, canGuild = canGuild }
    CReport((K.L("%d eventos en los próximos 30 días (%d de hermandad). Títulos: %d legibles, %d protegidos, %d secretos.")):format(
        #events, guildN, read, prot, secret))
    CReport((K.L("¿Puedes crear eventos? %s · ¿de hermandad? %s")):format(canAdd and K.L("sí") or K.L("no"),
        canGuild == nil and "?" or (canGuild and K.L("sí") or K.L("no"))))
    local function Done(d)
        calBusy = false
        if d then
            diag.desc, diag.creator, diag.invite, diag.invites, diag.response = d.descRead, d.creatorRead, d.inviteRead, d.invites, d.response
            diag.testFound = nil
            if code then
                for _, dd in ipairs(d.all or { d }) do
                    if dd.desc and dd.descRead == "legible" and dd.desc:find(code, 1, true) then diag.testFound = true end
                end
            end
            CReport((K.L("Evento \"%s\": descripción %s · creador %s · apuntados %d (el primero: %s, a las %s)")):format(
                pick.read == "legible" and pick.title or pick.read, tostring(d.descRead), tostring(d.creatorRead), d.invites or 0,
                tostring(d.inviteRead or "-"), tostring(d.response or "-")))
            if d.descRead == "legible" and d.desc then CReport(K.L("descripción: ") .. d.desc:sub(1, 120)) end
            diag.list = {}
            for n, dd in ipairs(d.all or { d }) do
                CReport((K.L("evento de prueba %d: %d apuntados")):format(n, dd.invites or 0))
                for _, e in ipairs(dd.list or {}) do
                    diag.list[#diag.list + 1] = { name = e.name, status = e.status, resp = e.resp }
                    CReport(("  · %s: %s%s"):format(tostring(e.name or "?"), K.L(STATUS[e.status] or ("estado " .. tostring(e.status))),
                        e.resp and ((K.L(", contestó el %s")):format(e.resp)) or ""))
                end
            end
        end
        local ok = (read > 0 or (d and d.descRead == "legible")) and prot == 0 and secret == 0
        if events == nil or #events == 0 then
            diag.summary = K.L("sin eventos")
            CReport(K.L("No hay eventos que leer. Crea uno de prueba para comprobarlo."))
        elseif ok and d and d.descRead == "legible" then
            diag.summary = K.L("legible")
            CReport(K.L("El addon SÍ puede leer el calendario: sirve para guardar los encargos."))
        else
            diag.summary = K.L("no legible")
            CReport(K.L("El addon NO puede leer bien el calendario: no sirve tal cual para los encargos."))
        end
        if code then
            if diag.testFound then CReport(K.L("El evento de prueba se ha creado y se lee bien. Bórralo con /kb calendario borrar."))
            else CReport(K.L("No he encontrado el evento de prueba (o no se lee su descripción).")) end
        end
        K.db.calendarDiag = diag
        if K.RefreshMain then K.RefreshMain() end
    end
    -- lee todos los eventos de prueba, uno detrás de otro, y junta sus apuntados
    local queue = (#tests > 0) and tests or (pick and { pick } or {})
    local all = {}
    local function Next(k)
        local ev = queue[k]
        if not ev then
            local d = all[1]
            if d then d.all = all end
            Done(d)
            return
        end
        -- entre un evento y otro, un respiro para que el juego cierre el anterior
        K.After(k > 1 and 1 or 0, function()
            Detail(ev, function(d)
                if d then d.title = ev.title; all[#all + 1] = d end
                Next(k + 1)
            end)
        end)
    end
    Next(1)
end

local function Start(code)
    local miss = Missing()
    if miss then
        CReport((K.L("esta versión del juego no deja usar el calendario (falta %s)."):format(miss)))
        K.db.calendarDiag = { t = time(), summary = "falta " .. miss }
        return
    end
    if not (IsInGuild and IsInGuild()) then CReport(K.L("no estás en una hermandad.")); return end
    if K.Comm.Locked() then CReport(K.L("ahora no se puede leer (combate o encuentro). Prueba fuera de combate.")); return end
    calBusy = true
    CReport(K.L("leyendo el calendario de la hermandad..."))
    pcall(C_Calendar.OpenCalendar)
    Wait("CALENDAR_UPDATE_EVENT_LIST", 4, function() Run(code) end)
end

function Cal.Check()
    if calBusy then CReport(K.L("ya estoy con el calendario, espera un momento.")); return end
    Start(nil)
end

function Cal.Test()
    if calBusy then CReport(K.L("ya estoy con el calendario, espera un momento.")); return end
    local miss = Missing()
    if miss then Start(nil) return end
    if not (IsInGuild and IsInGuild()) then CReport(K.L("no estás en una hermandad.")); return end
    local canAdd, canGuild = CanCreate()
    if not canAdd then CReport(K.L("el juego dice que ahora no puedes crear eventos.")); return end
    if canGuild == false then CReport(K.L("tu rango no puede crear eventos de hermandad: pídeselo a un oficial o pruébalo con quien pueda.")) end
    local code = "KB-" .. K.B36(math.random(36 ^ 3, 36 ^ 4 - 1))
    local tm = date("*t", time() + K.DAY)
    local steps = {
        function() C_Calendar.CreateGuildSignUpEvent() end,
        function() C_Calendar.EventSetTitle(TEST_TITLE) end,
        function() C_Calendar.EventSetDescription("KB1;prueba;" .. code .. ";" .. K.L("Evento de prueba de Kaballaddon: se puede borrar.")) end,
        function() C_Calendar.EventSetDate(tm.month, tm.day, tm.year) end,
        function() C_Calendar.EventSetTime(21, 0) end,
        function()
            local E = Enum and Enum.CalendarEventType
            if E and E.Other then C_Calendar.EventSetType(E.Other) end
        end,
        function() C_Calendar.AddEvent() end,
    }
    for n, fn in ipairs(steps) do
        local ok, err = pcall(fn)
        if not ok then
            K.Log("calendario prueba " .. n, err)
            CReport((K.L("no he podido crear el evento (paso %d): %s")):format(n, tostring(err)))
            K.db.calendarDiag = { t = time(), summary = "no se pudo crear (paso " .. n .. ")" }
            return
        end
    end
    calBusy = true
    CReport((K.L("evento de prueba creado para mañana a las 21:00 (%s). Lo leo en unos segundos...")):format(code))
    Wait("CALENDAR_UPDATE_EVENT_LIST", 6, function()
        K.After(1, function()
            pcall(C_Calendar.OpenCalendar)
            Wait("CALENDAR_UPDATE_EVENT_LIST", 4, function() Run(code) end)
        end)
    end)
end

-- Editar y borrar piden un clic o una tecla (como crear) y además que el evento esté ya abierto
-- (OpenEvent tarda un momento). Por eso van en dos pasos: la primera vez se abre el evento de
-- prueba, y la segunda (otro clic o la misma orden) se guarda el cambio o se borra.
local function TestEvents()
    local out = {}
    for _, ev in ipairs(Scan(30)) do
        if ev.read == "legible" and IsTest(ev.title) then out[#out + 1] = ev end
    end
    return out
end

local function OpenTestInfo()
    if not (C_Calendar.IsEventOpen and C_Calendar.IsEventOpen()) then return nil end
    local ok, info = pcall(C_Calendar.GetEventInfo)
    if ok and type(info) == "table" and IsTest(info.title) then return info end
    return nil
end

local function OpenFirstTest(what)
    local list = TestEvents()
    if #list == 0 then
        pcall(C_Calendar.OpenCalendar)
        CReport(K.L("no veo eventos de prueba. Si acabas de entrar, espera unos segundos y vuelve a intentarlo."))
        return false
    end
    local ev = list[#list]
    pcall(C_Calendar.OpenEvent, ev.off, ev.day, ev.i)
    Wait("CALENDAR_OPEN_EVENT", 4, function()
        if OpenTestInfo() then CReport((K.L("evento de prueba abierto. Vuelve a usar la orden (o el botón) para %s."):format(what)))
        else CReport(K.L("no he podido abrir el evento de prueba.")) end
    end)
    return true
end

-- /kb calendario editar: añade "cogido por <tú> a las <hora>" a la descripción del evento de prueba
function Cal.Edit()
    if calBusy then CReport(K.L("ya estoy con el calendario, espera un momento.")); return end
    if Missing() or not (C_Calendar.UpdateEvent and C_Calendar.EventSetDescription) then
        CReport(K.L("esta versión del juego no deja editar eventos desde un addon."))
        return
    end
    local info = OpenTestInfo()
    if not info then OpenFirstTest(K.L("guardar el cambio")) return end
    local before = info.description or ""
    local mark = ";cogido;" .. (UnitName("player") or "?") .. ";" .. date("%H:%M")
    local newDesc = (before:gsub(";cogido;.*$", "")) .. mark
    local ok1, e1 = pcall(C_Calendar.EventSetDescription, newDesc)
    local ok2, e2 = pcall(C_Calendar.UpdateEvent)
    if not (ok1 and ok2) then K.Log("calendario editar", tostring(e1 or e2)) end
    calBusy = true
    CReport(K.L("guardando el cambio en el evento de prueba..."))
    K.After(1, function()
        if C_Calendar.CloseEvent then pcall(C_Calendar.CloseEvent) end
        pcall(C_Calendar.OpenCalendar)
        Wait("CALENDAR_UPDATE_EVENT_LIST", 4, function()
            local list = TestEvents()
            local ev = list[#list]
            if not ev then calBusy = false; CReport(K.L("no encuentro el evento de prueba.")) return end
            pcall(C_Calendar.OpenEvent, ev.off, ev.day, ev.i)
            Wait("CALENDAR_OPEN_EVENT", 4, function()
                calBusy = false
                local okI, now = pcall(C_Calendar.GetEventInfo)
                local d = okI and type(now) == "table" and now.description or ""
                if type(d) == "string" and d:find(mark, 1, true) then
                    CReport(K.L("El addon SÍ puede editar el evento: sirve para marcar encargos como cogidos o hechos."))
                    CReport(K.L("descripción: ") .. d:sub(1, 140))
                    K.db.calendarDiag = K.db.calendarDiag or {}
                    K.db.calendarDiag.edit = true
                else
                    CReport(K.L("El addon NO ha podido editar el evento."))
                    K.Log("calendario editar", "sin cambio: " .. tostring(d):sub(1, 80))
                    K.db.calendarDiag = K.db.calendarDiag or {}
                    K.db.calendarDiag.edit = false
                end
                if C_Calendar.CloseEvent then pcall(C_Calendar.CloseEvent) end
            end)
        end)
    end)
end

-- /kb calendario titulo: cambia el título del evento de prueba a "[KB] (hecho) ..." (o lo devuelve),
-- para saber si un encargo cerrado puede marcarse también en el título. Dos pasos, como editar.
function Cal.Title()
    if calBusy then CReport(K.L("ya estoy con el calendario, espera un momento.")); return end
    if Missing() or not (C_Calendar.UpdateEvent and C_Calendar.EventSetTitle) then
        CReport(K.L("esta versión del juego no deja editar eventos desde un addon."))
        return
    end
    local info = OpenTestInfo()
    if not info then OpenFirstTest(K.L("cambiar el título")) return end
    local newTitle = (info.title == DONE_TITLE) and TEST_TITLE or DONE_TITLE
    local before = #TestEvents()
    local ok1, e1 = pcall(C_Calendar.EventSetTitle, newTitle)
    local ok2, e2 = pcall(C_Calendar.UpdateEvent)
    if not (ok1 and ok2) then K.Log("calendario titulo", tostring(e1 or e2)) end
    calBusy = true
    CReport(K.L("cambiando el título del evento de prueba..."))
    K.After(1, function()
        if C_Calendar.CloseEvent then pcall(C_Calendar.CloseEvent) end
        pcall(C_Calendar.OpenCalendar)
        Wait("CALENDAR_UPDATE_EVENT_LIST", 4, function()
            calBusy = false
            local found = false
            for _, ev in ipairs(TestEvents()) do if ev.title == newTitle then found = true end end
            K.db.calendarDiag = K.db.calendarDiag or {}
            if found and #TestEvents() >= before then
                CReport(K.L("El addon SÍ puede cambiar el título: los encargos cerrados pueden llevar \"(hecho)\" en el título."))
                CReport(K.L("título: ") .. newTitle)
                K.db.calendarDiag.title = true
            else
                CReport(K.L("El addon NO ha podido cambiar el título."))
                K.Log("calendario titulo", "sin cambio")
                K.db.calendarDiag.title = false
            end
        end)
    end)
end

-- /kb calendario borrar: borra un evento de prueba tuyo (en dos pasos, como editar)
function Cal.Clean()
    if calBusy then CReport(K.L("ya estoy con el calendario, espera un momento.")); return end
    if Missing() then
        CReport(K.L("esta versión del juego no deja borrar eventos desde un addon: bórralo a mano en el calendario."))
        return
    end
    local before = #TestEvents()
    local info = OpenTestInfo()
    if not info then OpenFirstTest(K.L("borrarlo")) return end
    local tried = {}
    if C_Calendar.RemoveEvent then
        local okR, eR = pcall(C_Calendar.RemoveEvent)
        tried[#tried + 1] = "RemoveEvent " .. tostring(okR) .. (eR and (" " .. tostring(eR)) or "")
    end
    calBusy = true
    K.After(1, function()
        pcall(C_Calendar.OpenCalendar)
        Wait("CALENDAR_UPDATE_EVENT_LIST", 4, function()
            calBusy = false
            local left = #TestEvents()
            if left < before then
                CReport((K.L("evento de prueba borrado. Quedan %d."):format(left)))
                K.db.calendarDiag = K.db.calendarDiag or {}
                K.db.calendarDiag.remove = true
            else
                K.Log("calendario borrar", table.concat(tried, " · "))
                CReport(K.L("el juego no ha dejado borrarlo desde el addon: bórralo a mano en el calendario (clic derecho en el evento > Borrar)."))
                K.db.calendarDiag = K.db.calendarDiag or {}
                K.db.calendarDiag.remove = false
            end
        end)
    end)
end
