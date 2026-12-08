local ADDON = ...
local ns = PlanDeMisiones
local L = ns.L

-- Plan de Mazmorra tutorial: 3 pages (Media\tut_pdz_<page>_<es|en>.tga), built with Plan de Misiones' ns.MakeTutorial.
local function Es() return ns.GetLang() == "esES" end

local PAGES = {
    { key = "chart",
      title = { "Plan de Mazmorra", "Dungeon Plan" },
      text = {
        "Todas las mazmorras por nivel en un gráfico. Arrastra la barra de nivel y se resaltan las que tocan. «Ocultar gráfica» deja solo la ficha de una mazmorra, que eliges en un desplegable.\n\n«Comprobar mi grupo» marca si alguien tiene nivel bajo (!) o si los bichos le salen grises y no le dan experiencia (x / ~). Ábrelo con la calavera del minimapa, |cffffd100/mazmorra|r o el botón de Plan de Misiones.",
        "Every dungeon by level on a chart. Drag the level slider and the ones that fit light up. «Hide chart» leaves only one dungeon's sheet, picked from a menu.\n\n«Check my party» flags anyone too low (!) or for whom mobs are gray and give no XP (x / ~). Open it with the minimap skull, |cffffd100/mazmorra|r or the Quest Plan button.",
      } },
    { key = "detail",
      title = { "Misiones y botín de cada mazmorra", "Each dungeon's quests and loot" },
      text = {
        "Al elegir una: sus misiones con el nivel y dónde se cogen (clic = flecha; en una cadena, pasa el ratón y verás todos los pasos y cuántos faltan), la entrada y el botín que te sirve.\n\nDe cada objeto dice de dónde sale: |cffff8000jefe|r, bicho o recompensa de |cffffd100misión|r, con su % cuando se conoce. El botín usa la clase, armadura y stats que eliges en Plan de Misiones.",
        "Pick one to see its quests with level and where to get them (click = arrow; on a chain, hover it to see every step and how many are left), the entrance and the loot that suits you.\n\nEach item says where it comes from: |cffff8000boss|r, mob or |cffffd100quest|r reward, with its % when known. Loot uses the class, armor and stats you pick in Quest Plan.",
      } },
    { key = "helper",
      title = { "Consejero de botín (Interesting Drop Helper)", "Interesting Drop Helper" },
      text = {
        "Cuando sale una tirada de botín en grupo, pone encima |cff40ff40NECESIDAD|r, |cffffd100CODICIA|r o |cffff6060PASAR|r con el motivo y resalta ese botón. Solo aconseja: pulsas tú siempre.\n\nEn «Configurar» (encima del botín de la ficha) eliges: Necesidad solo si mejora lo que llevas al menos un X %, y respetar al grupo (si a otro le va mejor, Codicia; si tú no puedes usarlo y otro sí, Pasar).",
        "On a group loot roll it labels the roll window |cff40ff40NEED|r, |cffffd100GREED|r or |cffff6060PASS|r with the reason and highlights that button. Advice only: you always click.\n\nIn «Settings» (above the sheet's loot) you choose: Need only if it beats what you wear by at least X %, and respect the group (better for someone else = Greed; you can't use it but they can = Pass).",
      } },
}

local function OpenDungeons()
    if not (ns.DungeonUI and ns.DungeonUI:IsShown()) then ns.ToggleDungeonPlan() end
end

ns.ShowDungeonTutorial = ns.MakeTutorial({
    name = "PlanDeMazmorraTutorial", seenKey = "tutorialDungeonSeen", priority = 45, delay = 12,
    media = "Interface\\AddOns\\PlanDeMazmorra\\Media\\tut_pdz_",
    pages = PAGES,
    head = function() return L.DUNGEON_PLAN end,
    finish = { { "Abrir Plan de Mazmorra", "Open Dungeon Plan" }, OpenDungeons },
    note1 = function(withKb)
        if not withKb then return nil end
        return Es() and "Como módulo de Kaballaddon también se abre con |cffffd100/kb mazmorra|r y con el clic derecho de la caballa."
            or "As a Kaballaddon module it also opens with |cffffd100/kb mazmorra|r and the mackerel's right-click menu."
    end,
})
