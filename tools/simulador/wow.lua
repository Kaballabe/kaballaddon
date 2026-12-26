-- Simulador mínimo de la API de WoW para cargar Kaballaddon y probar lógica (no dibuja nada).
local unpack = table.unpack or unpack
local W = { events = {}, frames = {}, timers = {}, now = 1000, errors = {} }
_G.W = W

-- objeto "comodín": se puede indexar y llamar, devuelve nil
local function magic()
    local m = {}
    return setmetatable(m, { __index = function() return nil end })
end

local Frame = {}
Frame.__index = function(self, k)
    local v = rawget(Frame, k)
    if v ~= nil then return v end
    -- métodos desconocidos (SetX, GetX, IsX...): no hacen nada; campos desconocidos: nil
    if type(k) == "string" and k:match("^(%u%l+)") and ({ Set = 1, Get = 1, Is = 1, Enable = 1, Disable = 1, Register = 1,
        Unregister = 1, Clear = 1, Highlight = 1, Lock = 1, Unlock = 1, Add = 1, Raise = 1, Lower = 1, Start = 1, Stop = 1,
        Click = 1, Has = 1, Insert = 1, Scroll = 1, Update = 1, Play = 1, Toggle = 1, Reset = 1, Cancel = 1, Apply = 1,
        Remove = 1, Release = 1, Adjust = 1, Can = 1, Enable = 1 })[k:match("^(%u%l+)")] then
        return function() return nil end
    end
    return nil
end
local function newFrame(kind, name, parent, template)
    local f = setmetatable({ _kind = kind or "Frame", _name = name, _parent = parent, _shown = true, _scripts = {},
        _events = {}, _points = {}, _w = 0, _h = 0, _text = "", _level = 1, _regions = {}, _children = {}, _template = template }, Frame)
    if name then _G[name] = f end
    if parent and type(parent) == "table" and parent._children then table.insert(parent._children, f) end
    W.frames[#W.frames + 1] = f
    if template and tostring(template):find("BasicFrameTemplate") then
        f.Bg = f:CreateTexture(nil, "BACKGROUND")
        f.TitleBg = f:CreateTexture(nil, "BACKGROUND")
        f.TitleText = f:CreateFontString(nil, "OVERLAY")
        f.CloseButton = newFrame("Button", nil, f)
        f.Inset = newFrame("Frame", nil, f)
    end
    if template and tostring(template):find("CheckButton") then f.Text = f:CreateFontString() end
    return f
end
_G.CreateFrame = function(kind, name, parent, template) return newFrame(kind, name, parent, template) end

function Frame:CreateTexture(name, layer, tmpl, sub)
    local t = setmetatable({ _kind = "Texture", _parent = self, _layer = layer or "ARTWORK", _shown = true, _points = {}, _scripts = {}, _events = {} }, Frame)
    table.insert(self._regions, t)
    return t
end
function Frame:CreateLine(name, layer)
    local t = setmetatable({ _kind = "Line", _layer = layer or "ARTWORK", _shown = true, _points = {}, _scripts = {}, _events = {} }, Frame)
    table.insert(self._regions, t)
    return t
end
function Frame:CreateFontString(name, layer)
    local t = setmetatable({ _kind = "FontString", _layer = layer or "OVERLAY", _shown = true, _text = "", _points = {}, _scripts = {}, _events = {} }, Frame)
    if self._regions then table.insert(self._regions, t) end
    return t
end
function Frame:GetObjectType() return self._kind end
function Frame:GetDrawLayer() return self._layer end
function Frame:GetRegions() return unpack(self._regions or {}) end
function Frame:GetChildren() return unpack(self._children or {}) end
function Frame:SetScript(k, fn) self._scripts[k] = fn end
function Frame:GetScript(k) return self._scripts[k] end
function Frame:HookScript(k, fn)
    local old = self._scripts[k]
    self._scripts[k] = function(...) if old then old(...) end fn(...) end
end
function Frame:RegisterEvent(e) self._events[e] = true end
function Frame:UnregisterEvent(e) self._events[e] = nil end
function Frame:Show() local was = self._shown; self._shown = true; if not was and self._scripts.OnShow then self._scripts.OnShow(self) end end
function Frame:Hide() local was = self._shown; self._shown = false; if was and self._scripts.OnHide then self._scripts.OnHide(self) end end
function Frame:SetShown(v) if v then self:Show() else self:Hide() end end
function Frame:IsShown() return self._shown end
function Frame:IsVisible() return self._shown end
function Frame:SetText(t) self._text = t end
function Frame:GetText() return self._text end
function Frame:SetFormattedText(f, ...) self._text = f:format(...) end
function Frame:SetSize(w, h) self._w, self._h = w, h end
function Frame:SetWidth(w) self._w = w end
function Frame:SetHeight(h) self._h = h end
function Frame:GetWidth() return self._w or 0 end
function Frame:GetHeight() return self._h or 0 end
function Frame:GetStringHeight() return 12 end
function Frame:GetStringWidth() return #(self._text or "") * 6 end
function Frame:GetFrameLevel() return self._level end
function Frame:SetFrameLevel(l) self._level = l end
function Frame:GetEffectiveScale() return 1 end
function Frame:GetScale() return 1 end
function Frame:GetCenter() return 100, 100 end
function Frame:GetPoint() return "CENTER", nil, "CENTER", 0, 0 end
function Frame:GetNumPoints() return 1 end
function Frame:GetChecked() return self._checked end
function Frame:SetChecked(v) self._checked = v end
function Frame:GetValue() return self._value or 0 end
function Frame:SetValue(v) self._value = v; if self._scripts.OnValueChanged then self._scripts.OnValueChanged(self, v) end end
function Frame:GetFont() return "Fonts\\FRIZQT__.TTF", 12, "" end
function Frame:GetFontString() return self._fs or (function() self._fs = self:CreateFontString(); return self._fs end)() end
function Frame:GetName() return self._name end
function Frame:GetParent() return self._parent end
function Frame:GetAlpha() return 1 end
function Frame:IsMouseOver() return false end
function Frame:GetVerticalScroll() return 0 end
function Frame:GetCursorPosition() return 0 end
function Frame:NumLines() return 0 end
function Frame:GetTexture() return self._tex end
function Frame:SetTexture(t) self._tex = t; return true end
function Frame:GetAtlas() return nil end
function Frame:IsEnabled() return true end
_G.UIParent = newFrame("Frame", "UIParent")
_G.WorldFrame = newFrame("Frame", "WorldFrame")
_G.Minimap = newFrame("Frame", "Minimap"); Minimap._w = 140
_G.GameTooltip = newFrame("GameTooltip", "GameTooltip")
_G.DEFAULT_CHAT_FRAME = { AddMessage = function(_, m) W.chat = W.chat or {}; table.insert(W.chat, m) end }
_G.UISpecialFrames = {}
_G.tinsert = table.insert
_G.tremove = table.remove
_G.wipe = function(t) for k in pairs(t) do t[k] = nil end return t end
_G.strsplit = function(sep, s, n)
    local out = {}
    for part in (s .. sep):gmatch("(.-)" .. sep:gsub("%p", "%%%0")) do out[#out + 1] = part end
    return unpack(out)
end
_G.strtrim = function(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
_G.strlower, _G.strupper, _G.strlen, _G.strsub, _G.format = string.lower, string.upper, string.len, string.sub, string.format
_G.floor, _G.ceil, _G.abs, _G.min, _G.max = math.floor, math.ceil, math.abs, math.min, math.max
_G.unpack = unpack
_G.getn = function(t) return #t end
_G.debugprofilestop = function() return os.clock() * 1000 end
_G.GetTime = function() return W.now end
_G.time = function() return math.floor(W.now) + 1700000000 end
_G.date = os.date
_G.geterrorhandler = function() return function(e) table.insert(W.errors, e); print("ERROR: " .. tostring(e)) end end
_G.hooksecurefunc = function(t, name, fn)
    if type(t) == "string" then t, name, fn = _G, t, name end
    local old = t[name]
    t[name] = function(...) local r = { old(...) }; fn(...); return unpack(r) end
end
_G.GetLocale = function() return W.locale or "esES" end
_G.UnitName = function(u) if u == "player" then return "Seladrin" end return nil end
_G.UnitClass = function(u) return W.className or "Sacerdote", W.class or "PRIEST", 5 end
_G.UnitRace = function() return W.raceName or "Humano", W.race or "Human", 1 end
_G.UnitLevel = function() return W.level or 30 end
_G.UnitFactionGroup = function() return W.faction or "Alliance", W.faction or "Alliance" end
_G.UnitExists = function(u) return u == "player" end
_G.UnitGUID = function() return "Player-1-0001" end
_G.UnitIsDeadOrGhost = function() return false end
_G.UnitPosition = function()
    local m = W.map or 1429
    return (m % 100) * 1000 - 500, (m % 37) * 1000 - 500, 0, 0
end
_G.InCombatLockdown = function() return W.combat or false end
_G.IsInGuild = function() return true end
_G.IsInGroup = function() return false end
_G.IsInRaid = function() return false end
_G.GetNumGroupMembers = function() return 0 end
_G.GetNumSubgroupMembers = function() return 0 end
_G.GetRealmName = function() return "Forever" end
_G.GetNormalizedRealmName = function() return "Forever" end
_G.GetMoney = function() return 123456 end
_G.GetCursorPosition = function() return 0, 0 end
_G.IsShiftKeyDown = function() return false end
_G.IsControlKeyDown = function() return false end
_G.MouseIsOver = function() return false end
_G.GetScreenWidth = function() return 1920 end
_G.GetScreenHeight = function() return 1080 end
_G.GetCVar = function() return "0" end
_G.ReloadUI = function() W.reloaded = true end
_G.PlaySound = function() end
_G.GetTalentTabInfo = function(i) return "Rama" .. i, "icon", (W.talents or {})[i] or 0, "bg" end
_G.GetNumSkillLines = function() return #(W.skills or {}) end
_G.GetSkillLineInfo = function(i)
    local s = W.skills[i]
    return s.name, false, false, s.rank, 0, 0, s.max
end
_G.GetProfessions = nil
_G.GetItemInfo = function(id)
    local it = W.items and W.items[tonumber(id) or 0]
    if it then return it.name, "|Hitem:" .. id .. "|h", it.q or 2, it.ilvl or 20, it.req or 1, "Armor", "Cloth", 1, it.loc or "INVTYPE_CHEST", "icon" end
    return nil
end
_G.GetItemStats = function(link)
    local id = tonumber(tostring(link):match("item:(%d+)"))
    local it = W.items and W.items[id or 0]
    return it and it.stats or nil
end
_G.GetSpellInfo = function(id) return "Hechizo" .. tostring(id) end
_G.GetInventoryItemLink = function(u, slot) return W.equipped and W.equipped[slot] or nil end
_G.C_Timer = {
    After = function(d, fn) table.insert(W.timers, { t = W.now + (d or 0), fn = fn }) end,
    NewTimer = function(d, fn) local t = { t = W.now + (d or 0), fn = fn }; table.insert(W.timers, t); return { Cancel = function() t.fn = nil end } end,
    NewTicker = function(d, fn) local t = { t = W.now + d, fn = fn, every = d }; table.insert(W.timers, t); return { Cancel = function() t.fn = nil end } end,
}
_G.C_ChatInfo = { RegisterAddonMessagePrefix = function() return true end, SendAddonMessage = function(...) W.sent = W.sent or {}; table.insert(W.sent, { ... }); return true end }
_G.C_AddOns = {
    IsAddOnLoaded = function(n) return W.loaded and W.loaded[n] or false, true end,
    GetAddOnEnableState = function() return 2 end,
    GetAddOnMetadata = function() return nil end,
    GetAddOnInfo = function(n) return n, n, "", true, "INSECURE" end,
    EnableAddOn = function() end, DisableAddOn = function() end,
}
_G.IsAddOnLoaded = C_AddOns.IsAddOnLoaded
_G.C_Map = {
    GetBestMapForUnit = function() return W.map or 1429 end,
    GetMapInfo = function(m) return { name = "Mapa" .. tostring(m), mapType = 3, parentMapID = 1415 } end,
    GetPlayerMapPosition = function() return { GetXY = function() return 0.5, 0.5 end } end,
    GetAreaInfo = function(a) return "Area" .. tostring(a) end,
    GetWorldPosFromMapPos = function(map, v)
        -- cada mapa, un cuadrado de 1000 yardas; Kalimdor = continente 1
        local kal = (map >= 1438 and map <= 1452) or map == 1411 or map == 1412 or map == 1413 or map == 1456 or map == 1457
        local cont = kal and 1 or 0
        local top, left = (map % 100) * 1000, (map % 37) * 1000
        local vec = { x = top - v.x * 1000, y = left - v.y * 1000 }
        vec.GetXY = function(s) return s.x, s.y end
        return cont, vec
    end,
}
_G.CreateVector2D = function(x, y) return { x = x, y = y, GetXY = function(s) return s.x, s.y end } end
_G.C_Container = {
    GetContainerNumSlots = function() return 0 end, GetContainerItemID = function() return nil end,
    GetContainerItemInfo = function() return nil end,
}
_G.GetItemInfoInstant = function(id) local it = W.items and W.items[id]; return id, nil, nil, it and it.loc or "", 134400, it and it.class, it and it.subClass end
_G.C_Item = { GetItemNameByID = function(id) local it = W.items and W.items[id]; return it and it.name end, RequestLoadItemDataByID = function() end }
_G.C_Calendar = magic()
_G.C_Club = magic()
_G.C_QuestLog = { IsQuestFlaggedCompleted = function() return false end }
-- Registro de misiones: W.questLog = { { header = true, title, collapsed }, { title, level, group, complete, qid, money }, ... }
local function VisibleLog()
    local out, hide = {}, false
    for _, e in ipairs(W.questLog or {}) do
        if e.header then out[#out + 1] = e; hide = e.collapsed
        elseif not hide then out[#out + 1] = e end
    end
    return out
end
W.logSelected = 0
_G.GetNumQuestLogEntries = function() local n = 0; for _, e in ipairs(VisibleLog()) do if not e.header then n = n + 1 end end; return #VisibleLog(), n end
_G.GetQuestLogTitle = function(i)
    local e = VisibleLog()[i]
    if not e then return nil end
    if e.header then return e.title, 0, 0, true, e.collapsed and true or false, nil, 0, 0 end
    return e.title, e.level, e.group or 0, false, false, e.complete, 0, e.qid
end
_G.GetQuestLogSelection = function() return W.logSelected end
_G.SelectQuestLogEntry = function(i) W.logSelected = i end
_G.GetQuestLogRewardMoney = function() local e = VisibleLog()[W.logSelected]; return e and e.money or 0 end
_G.ExpandQuestHeader = function(i)
    W.logExpands = (W.logExpands or 0) + 1
    if i == 0 then for _, e in ipairs(W.questLog or {}) do if e.header then e.collapsed = false end end
    else local e = VisibleLog()[i]; if e and e.header then e.collapsed = false end end
end
_G.CollapseQuestHeader = function(i) local e = VisibleLog()[i]; if e and e.header then e.collapsed = true end end
_G.SetAbandonQuest = function() W.abandonPending = VisibleLog()[W.logSelected] end
_G.AbandonQuest = function()
    local e = W.abandonPending
    if not e then return end
    for k, x in ipairs(W.questLog) do if x == e then table.remove(W.questLog, k) break end end
    W.abandoned = e.title
    W.abandonPending = nil
end
_G.StaticPopup_Show = function(which, text, _, data) W.popup = { which = which, text = text, data = data } end
_G.GetQuestDifficultyColor = function() return { r = 1, g = 1, b = 0 } end
_G.RAID_CLASS_COLORS = setmetatable({}, { __index = function() return { r = 1, g = 1, b = 1 } end })
_G.ITEM_QUALITY_COLORS = setmetatable({}, { __index = function() return { r = 1, g = 1, b = 1 } end })
_G.GameTooltip_Hide = function() end
_G.SlashCmdList = {}
_G.StaticPopupDialogs = {}
_G.BackdropTemplateMixin = {}
_G.MenuUtil = { CreateContextMenu = function(owner, fn)
    local root = {}
    W.menu = {}
    function root:CreateRadio(text, isSel, onPick) table.insert(W.menu, { text = text, pick = onPick }) end
    function root:CreateButton(text, fn2) table.insert(W.menu, { text = text, pick = fn2 }) end
    function root:CreateTitle(text) table.insert(W.menu, { title = text }) end
    function root:CreateDivider() end
    function root:CreateCheckbox(text, a, b) table.insert(W.menu, { text = text, pick = b }) end
    fn(owner, root)
end }
_G.Enum = { CalendarStatus = {} }
_G.GetClassInfo = function(id)
    local f = ({ "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", nil, "SHAMAN", "MAGE", "WARLOCK", nil, "DRUID" })[id]
    return f and f:lower(), f, id
end
_G.RESISTANCE0_NAME = "Armadura"
for _, k in ipairs({ "HEADSLOT", "NECKSLOT", "SHOULDERSLOT", "BACKSLOT", "CHESTSLOT", "WRISTSLOT", "HANDSSLOT", "WAISTSLOT",
    "LEGSSLOT", "FEETSLOT", "FINGER0SLOT", "FINGER1SLOT", "TRINKET0SLOT", "TRINKET1SLOT", "MAINHANDSLOT", "SECONDARYHANDSLOT", "RANGEDSLOT" }) do
    _G[k] = k:lower()
end

-- Eventos: los marcos con OnEvent
function W.Fire(event, ...)
    for _, f in ipairs(W.frames) do
        if f._events[event] and f._scripts.OnEvent then
            local ok, err = pcall(f._scripts.OnEvent, f, event, ...)
            if not ok then table.insert(W.errors, event .. ": " .. tostring(err)); print("ERROR " .. event .. ": " .. tostring(err)) end
        end
    end
end
-- Avanzar el tiempo y lanzar temporizadores
function W.Advance(sec)
    local target = W.now + sec
    for _ = 1, 400000 do
        table.sort(W.timers, function(a, b) return a.t < b.t end)
        local t = W.timers[1]
        if not t or t.t > target then break end
        W.now = t.t
        if t.every then t.t = t.t + t.every else table.remove(W.timers, 1) end
        if t.fn then
            local ok, err = pcall(t.fn)
            if not ok then table.insert(W.errors, "timer: " .. tostring(err)); print("ERROR timer: " .. tostring(err)) end
        end
    end
    W.now = target
end

-- Cargar un addon según su .toc
function W.Load(root, folder)
    local toc = io.open(root .. "/" .. folder .. "/" .. folder .. ".toc"):read("*a")
    local ns = {}
    W.ns = W.ns or {}
    W.ns[folder] = ns
    W.loaded = W.loaded or {}
    for line in toc:gmatch("[^\r\n]+") do
        if not line:match("^%s*#") and line:match("%.lua%s*$") then
            local path = root .. "/" .. folder .. "/" .. line:gsub("\\", "/"):gsub("%s+$", "")
            local chunk, err = loadfile(path)
            if not chunk then error(err) end
            local ok, e = pcall(chunk, folder, ns)
            if not ok then error(folder .. "/" .. line .. ": " .. tostring(e)) end
        end
    end
    W.loaded[folder] = true
    W.Fire("ADDON_LOADED", folder)
    return ns
end

return W
