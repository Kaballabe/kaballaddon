-- Plan de Vuelo: botón del minimapa (el hipogrifo). Clic: su página en Kaballaddon; clic derecho: puntos
-- que faltan en el mapa sí/no; arrastrar: lo mueve. Hasta que lo muevas tú, busca un hueco libre en el
-- borde del minimapa para no tapar a otros botones (como el catalejo de Plan de Misiones).
local ADDON, ns = ...
local K = Kaballaddon
local L = function(s) return ns.L(s) end

local button

local function Place()
    local angle = math.rad(ns.db.minimap.angle or 250)
    local radius = (Minimap:GetWidth() / 2) + 10
    button:ClearAllPoints()
    button:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * radius, math.sin(angle) * radius)
end

-- ¿Hay otro botón en ese ángulo del borde del minimapa?
local function Occupied(angleDeg)
    local r = (Minimap:GetWidth() / 2) + 10
    local x, y = math.cos(math.rad(angleDeg)) * r, math.sin(math.rad(angleDeg)) * r
    local mx, my = Minimap:GetCenter()
    local ms = Minimap:GetEffectiveScale()
    if not (mx and my and ms) then return false end
    local parents = { Minimap }
    if MinimapCluster then parents[#parents + 1] = MinimapCluster end
    for _, parent in ipairs(parents) do
        for _, child in ipairs({ parent:GetChildren() }) do
            if child ~= button and child ~= Minimap and child.IsShown and child:IsShown() then
                local w, h = child:GetWidth(), child:GetHeight()
                if w and h and w >= 14 and w <= 48 and h >= 14 and h <= 48 then
                    local cx, cy = child:GetCenter()
                    local cs = child:GetEffectiveScale()
                    if cx and cy and cs then
                        cx, cy = cx * cs / ms - mx, cy * cs / ms - my
                        if (cx - x) ^ 2 + (cy - y) ^ 2 < 28 ^ 2 then return true end
                    end
                end
            end
        end
    end
    return false
end

local function AvoidOverlap()
    local o = ns.db.minimap
    if o.moved or not (button and button:IsShown()) then return end
    local start = o.angle or 250
    local ok, busy = pcall(Occupied, start)
    if not ok or not busy then return end
    for k = 1, 14 do
        local a2 = (start + math.ceil(k / 2) * 24 * ((k % 2 == 1) and 1 or -1)) % 360
        local ok2, busy2 = pcall(Occupied, a2)
        if ok2 and not busy2 then
            o.angle = a2
            Place()
            return
        end
    end
end

function ns.InitMinimap()
    if button or not Minimap then return end
    local b = CreateFrame("Button", "KbVueloMinimapButton", Minimap)
    button = b
    b:SetSize(31, 31)
    b:SetFrameStrata("MEDIUM")
    b:SetFrameLevel(8)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b:RegisterForDrag("LeftButton")
    b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
    local icon = b:CreateTexture(nil, "BACKGROUND")
    icon:SetSize(20, 20)
    icon:SetPoint("TOPLEFT", 7, -5)
    icon:SetTexture(ns.ICON)
    local border = b:CreateTexture(nil, "OVERLAY")
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    border:SetSize(53, 53)
    border:SetPoint("TOPLEFT")
    Place()
    b:SetScript("OnDragStart", function(self)
        self:SetScript("OnUpdate", function()
            local mx, my = Minimap:GetCenter()
            local scale = Minimap:GetEffectiveScale()
            local cx, cy = GetCursorPosition()
            cx, cy = cx / scale, cy / scale
            local atan2 = math.atan2 or math.atan
            ns.db.minimap.angle = math.deg(atan2(cy - my, cx - mx))
            Place()
        end)
    end)
    b:SetScript("OnDragStop", function(self)
        self:SetScript("OnUpdate", nil)
        ns.db.minimap.moved = true
    end)
    b:SetScript("OnClick", function(_, which)
        if which == "RightButton" then
            ns.ToggleOpt("unknown")
            ns.Print(ns.db.opts.unknown and L("Puntos en el mapa: sí") or L("Puntos en el mapa: no"))
        else
            K.ShowMain("mod:vuelo")
        end
    end)
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        -- igual que los botones de los demás planes: el nombre en su color y Clic / Clic derecho en dorado
        GameTooltip:AddLine("|cff" .. ns.COLOR .. K.TitleOf("vuelo") .. "|r")
        GameTooltip:AddLine(L("|cffffd100Clic|r: su página en Kaballaddon.\n|cffffd100Clic derecho|r: puntos de vuelo en el mapa sí/no."), 1, 1, 1)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    b:SetShown(ns.db.opts.minimap)
    K.After(5, AvoidOverlap)      -- los otros addons ponen sus botones al entrar: mirar un poco después
    K.After(16, AvoidOverlap)
end

function ns.ShowMinimapButton(show)
    if button then button:SetShown(show) end
    if show then K.After(0.5, AvoidOverlap) end
end
