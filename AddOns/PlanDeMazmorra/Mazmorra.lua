local ADDON = ...
local ns = PlanDeMisiones
local L = ns.L

-- Plan de Mazmorra as its own addon (since 1.7.0): its minimap button (the skull) and its slash command.
ns.DUNGEON_VERSION = "1.10.1"

function ns.CreateDungeonMinimapButton()
    if ns.dungeonMinimapButton or not Minimap or not ns.MakeMinimapButton then return end
    PlanDeMisionesDB.minimapDungeon = PlanDeMisionesDB.minimapDungeon or { angle = 225, hide = false }
    ns.dungeonMinimapButton = ns.MakeMinimapButton("PlanDeMisionesDungeonMinimapButton", ns.SetDungeonTexture,
        function() return PlanDeMisionesDB.minimapDungeon end,
        function() return "|cffffd100" .. L.DUNGEON_PLAN .. "|r" end,
        function() return L.MINIMAP_DUNGEON_TT end,
        function() ns.ToggleDungeonPlan() end,
        function()
            if ns.OpenKbPage then ns.OpenKbPage("mazmorra", ns.ToggleDungeonPlan) else ns.ToggleDungeonPlan() end
        end)
end

function ns.SetDungeonMinimapShown(show)
    PlanDeMisionesDB.minimapDungeon = PlanDeMisionesDB.minimapDungeon or { angle = 225, hide = false }
    PlanDeMisionesDB.minimapDungeon.hide = not show
    if ns.dungeonMinimapButton then ns.dungeonMinimapButton:SetShown(show) end
    ns.Print(show and L.MINIMAP_ON or L.MINIMAP_OFF)
end

SLASH_PLANDEMAZMORRA1 = "/mazmorra"
SLASH_PLANDEMAZMORRA2 = "/dungeonplan"
SlashCmdList.PLANDEMAZMORRA = function(msg)
    SlashCmdList.PLANDEMISIONES("mazmorra " .. (msg or ""))
end
