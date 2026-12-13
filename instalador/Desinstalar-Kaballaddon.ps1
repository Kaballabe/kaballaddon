# Kaballaddon uninstaller for WoW Forever / Desinstalador de Kaballaddon para WoW Forever
# - Deletes Kaballaddon and its modules from Interface\AddOns (and QuestRadar, the old Plan de Misiones).
# - Optionally deletes their saved data (WTF\...\SavedVariables): nodes, prices, requests, settings. Default: keep.
# - Questie: if this package installed it, offers to delete it (default yes); otherwise default no.
# - If Questie is kept, offers to reset its settings (fixes quests "stuck" hidden by quiet mode).
# - -ResetQuestieOnly: keep everything, only reset Questie's settings (Reiniciar-Questie.bat).
# Tip: in game, Plan de Misiones' "Uninstall" button (or /pdm uninstall) restores Questie's icons first.
# Based on the Plan de Misiones uninstaller.
param(
    [string]$WowPath,      # _forever_ folder (or the World of Warcraft folder)
    [switch]$Yes           # answer yes to every question (Questie is still kept unless -RemoveQuestie)
    ,[switch]$RemoveQuestie,   # delete Questie without asking
    [switch]$KeepQuestie,      # never delete Questie
    [switch]$ResetQuestie,     # reset Questie's settings without asking
    [switch]$ResetQuestieOnly  # do nothing else
)

$ErrorActionPreference = 'Stop'
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
$es = (Get-Culture).TwoLetterISOLanguageName -eq 'es'

function Say($esText, $enText, $color = 'Gray') {
    if ($es) { Write-Host $esText -ForegroundColor $color } else { Write-Host $enText -ForegroundColor $color }
}

function Ask($esText, $enText, [bool]$default = $true) {
    if ($Yes) { return $true }
    $hint = if ($default) { '[S/n]' } else { '[s/N]' }
    if (-not $es) { $hint = if ($default) { '[Y/n]' } else { '[y/N]' } }
    $q = if ($es) { $esText } else { $enText }
    $a = Read-Host "$q $hint"
    if ([string]::IsNullOrWhiteSpace($a)) { return $default }
    return $a.Trim().ToLower() -in @('s', 'si', 'sí', 'y', 'yes')
}

function Resolve-Forever([string]$p) {
    if (-not $p) { return $null }
    $p = $p.TrimEnd('\', '/')
    if (Test-Path (Join-Path $p 'Interface\AddOns') -PathType Container) {
        if ((Split-Path $p -Leaf) -eq '_forever_') { return $p }
    }
    if (Test-Path (Join-Path $p '_forever_') -PathType Container) { return (Join-Path $p '_forever_') }
    if ((Split-Path $p -Leaf) -eq '_forever_' -and (Test-Path $p)) { return $p }
    return $null
}

function Find-Forever {
    $roots = New-Object System.Collections.Generic.List[string]
    foreach ($key in 'HKLM:\SOFTWARE\WOW6432Node\Blizzard Entertainment\World of Warcraft',
                     'HKLM:\SOFTWARE\Blizzard Entertainment\World of Warcraft') {
        try {
            $ip = (Get-ItemProperty $key -ErrorAction Stop).InstallPath
            if ($ip) { $roots.Add($ip); $roots.Add((Split-Path $ip.TrimEnd('\') -Parent)) }
        } catch { }
    }
    foreach ($d in (Get-PSDrive -PSProvider FileSystem -ErrorAction SilentlyContinue)) {
        foreach ($sub in 'Program Files (x86)\World of Warcraft', 'Program Files\World of Warcraft',
                         'World of Warcraft', 'Games\World of Warcraft', 'Juegos\World of Warcraft', 'Battle.net\World of Warcraft') {
            $roots.Add((Join-Path $d.Root $sub))
        }
    }
    foreach ($r in $roots) {
        $f = Resolve-Forever $r
        if ($f) { return $f }
    }
    return $null
}

function Pick-Folder {
    try {
        Add-Type -AssemblyName System.Windows.Forms
        $dlg = New-Object System.Windows.Forms.FolderBrowserDialog
        $dlg.Description = if ($es) { 'Elige la carpeta "_forever_" de World of Warcraft (o la carpeta World of Warcraft)' } else { 'Pick the World of Warcraft "_forever_" folder (or the World of Warcraft folder)' }
        if ($dlg.ShowDialog() -eq 'OK') { return $dlg.SelectedPath }
    } catch { }
    return Read-Host $(if ($es) { 'Escribe la ruta de la carpeta _forever_' } else { 'Type the path of the _forever_ folder' })
}

# Saved settings of a given addon, in every account and character folder
function Get-Saved([string[]]$names) {
    $wtf = Join-Path $forever 'WTF'
    if (-not (Test-Path $wtf)) { return @() }
    $wanted = @()
    foreach ($n in $names) { $wanted += "$n.lua"; $wanted += "$n.lua.bak" }
    return @(Get-ChildItem $wtf -Recurse -File -ErrorAction SilentlyContinue | Where-Object { $wanted -contains $_.Name })
}

function Remove-QuestieSettings {
    $files = Get-Saved @('Questie', 'QuestieTrace')
    if ($files.Count -eq 0) { Say 'Questie no tenía configuración guardada.' 'Questie had no saved settings.' 'Gray'; return }
    $files | Remove-Item -Force
    Say "Configuración de Questie borrada ($($files.Count) archivos). Al entrar, Questie empieza de cero con iconos y rastreador." "Questie settings deleted ($($files.Count) files). On login Questie starts fresh with icons and tracker." 'Green'
}

# Questie can turn off the game's own quest markers (CVar questPOI = 0) and that setting outlives Questie.
function Restore-QuestMarkers {
    $wtf = Join-Path $forever 'WTF'
    if (-not (Test-Path $wtf)) { return }
    $n = 0
    Get-ChildItem $wtf -Recurse -File -ErrorAction SilentlyContinue | Where-Object { $_.Name -in @('Config.wtf', 'config-cache.wtf') } | ForEach-Object {
        $text = [IO.File]::ReadAllText($_.FullName)
        if ($text -match 'SET questPOI "0"') {
            [IO.File]::WriteAllText($_.FullName, ($text -replace 'SET questPOI "0"', 'SET questPOI "1"'))
            $n++
        }
    }
    if ($n -gt 0) {
        Say "Marcadores de misión del juego reactivados ($n archivos de configuración)." "Game quest markers turned back on ($n config files)." 'Green'
        Say 'Si al entrar siguen sin verse, escribe en el chat: /console questPOI 1' 'If they are still missing in game, type in chat: /console questPOI 1' 'Gray'
    }
}

Write-Host ''
if ($ResetQuestieOnly) { Say '=== Reiniciar Questie ===' '=== Reset Questie ===' 'Cyan' }
else { Say '=== Desinstalador de Kaballaddon ===' '=== Kaballaddon uninstaller ===' 'Cyan' }
Write-Host ''

$forever = if ($WowPath) { Resolve-Forever $WowPath } else { Find-Forever }
if (-not $forever) {
    Say 'No encuentro World of Warcraft Forever automáticamente.' 'Could not find World of Warcraft Forever automatically.' 'Yellow'
    $forever = Resolve-Forever (Pick-Folder)
}
if (-not $forever) {
    Say 'Carpeta no válida: debe ser "_forever_".' 'Invalid folder: it must be "_forever_".' 'Red'
    exit 1
}
Say "Juego encontrado: $forever" "Game found: $forever" 'Green'

# The game rewrites saved settings when it closes: it must not be running.
while (Get-Process -Name 'Wow' -ErrorAction SilentlyContinue) {
    Say 'El juego está abierto. Ciérralo y pulsa Enter (o escribe "q" para salir).' 'The game is running. Close it and press Enter (or type "q" to quit).' 'Yellow'
    if ($Yes) { exit 1 }
    if ((Read-Host) -eq 'q') { exit 1 }
}

$addons = Join-Path $forever 'Interface\AddOns'
$questieDirs = @('Questie', 'QuestieDB', 'QuestieTrace') | ForEach-Object { Join-Path $addons $_ } | Where-Object { Test-Path $_ }

if ($ResetQuestieOnly) {
    Remove-QuestieSettings
    Restore-QuestMarkers
    Write-Host ''
    Say 'Listo.' 'Done.' 'Cyan'
    exit 0
}

# What the addon knows, read before its files are deleted
$folders = @('Kaballaddon', 'Kaballaddon_Oficios', 'Kaballaddon_Encargos', 'Kaballaddon_Vuelo', 'PlanDeOficios', 'PlanDeMisiones', 'PlanDeMazmorra', 'PlanDeEquipo', 'QuestRadar')
$dirs = $folders | ForEach-Object { Join-Path $addons $_ } | Where-Object { Test-Path $_ }
$ours = $false
foreach ($m in 'Kaballaddon-installed.txt', 'PlanDeMisiones-installed.txt', 'QuestRadar-installed.txt') { if (Test-Path (Join-Path $addons "Questie\$m")) { $ours = $true } }
foreach ($d in $dirs) {
    $inst = Join-Path $d 'Installed.lua'
    if ((Test-Path $inst) -and ((Get-Content $inst -Raw) -match 'questie(Ours)?\s*=\s*true')) { $ours = $true }
}
$saved = Get-Saved @('Kaballaddon', 'Kaballaddon_Oficios', 'Kaballaddon_Encargos', 'Kaballaddon_Vuelo', 'PlanDeOficios', 'PlanDeMisiones', 'QuestRadar')
$leftQuiet = $false
foreach ($f in $saved) {
    if ($f.Name -in @('PlanDeMisiones.lua', 'QuestRadar.lua') -and ((Get-Content $f.FullName -Raw) -match '\["quietQuestie"\]\s*=\s*true')) { $leftQuiet = $true }
}

if ($dirs) {
    $dirs | ForEach-Object { Remove-Item -Recurse -Force $_ }
    Say ("Borrado: " + (($dirs | ForEach-Object { Split-Path $_ -Leaf }) -join ', ')) ("Deleted: " + (($dirs | ForEach-Object { Split-Path $_ -Leaf }) -join ', ')) 'Green'
} else {
    Say 'Kaballaddon no estaba instalado.' 'Kaballaddon was not installed.' 'Gray'
}

if ($saved.Count -gt 0) {
    Say 'Los datos guardados incluyen nodos y precios de Plan de Oficios, encargos y ajustes: si vuelves a instalar Kaballaddon, se recuperan.' 'Saved data includes Plan de Oficios nodes and prices, requests and settings: if you reinstall Kaballaddon, they come back.' 'Gray'
    if (Ask "¿Borrar también los datos guardados de Kaballaddon ($($saved.Count) archivos)?" "Also delete Kaballaddon's saved data ($($saved.Count) files)?" $false) {
        $saved | Remove-Item -Force
        Say 'Ajustes borrados.' 'Settings deleted.' 'Green'
    }
}

if ($questieDirs) {
    if ($ours) {
        Say 'Questie lo instaló Kaballaddon (o Plan de Misiones).' 'Questie was installed by Kaballaddon (or Plan de Misiones).' 'Yellow'
        $rm = if ($KeepQuestie) { $false } elseif ($RemoveQuestie) { $true } else { Ask '¿Borrar Questie y su configuración?' 'Delete Questie and its settings?' $true }
    } else {
        Say 'Questie ya lo tenías antes de Kaballaddon (otros addons pueden usarlo).' 'You had Questie before Kaballaddon (other addons may use it).' 'Gray'
        $rm = if ($KeepQuestie) { $false } elseif ($RemoveQuestie) { $true } elseif ($Yes) { $false } else { Ask '¿Borrar también Questie?' 'Delete Questie too?' $false }
    }
    if ($rm) {
        $questieDirs | ForEach-Object { Remove-Item -Recurse -Force $_ }
        Say 'Questie borrado.' 'Questie deleted.' 'Green'
        Remove-QuestieSettings
        Restore-QuestMarkers
    } else {
        if ($leftQuiet) {
            Say 'Plan de Misiones dejó Questie en modo discreto (sin iconos ni rastreador de misiones).' 'Plan de Misiones left Questie in quiet mode (no quest icons or tracker).' 'Yellow'
        }
        Say 'Si las misiones de Questie se han quedado atascadas, reiniciar su configuración lo arregla (pierdes sus opciones, no tu progreso).' 'If Questie''s quests got stuck, resetting its settings fixes it (you lose its options, not your progress).' 'Gray'
        $reset = if ($ResetQuestie) { $true } elseif ($Yes) { $leftQuiet } else { Ask '¿Reiniciar la configuración de Questie?' 'Reset Questie''s settings?' ($leftQuiet -or $ours) }
        if ($reset) { Remove-QuestieSettings; Restore-QuestMarkers }
    }
} else {
    # Questie already gone (deleted by hand): its leftover settings only hide the game's markers.
    Restore-QuestMarkers
}

Write-Host ''
Say 'Listo.' 'Done.' 'Cyan'
