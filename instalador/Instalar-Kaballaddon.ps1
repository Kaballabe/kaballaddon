# Kaballaddon installer for WoW Forever / Instalador de Kaballaddon para WoW Forever
# - Copies every folder in .\AddOns into Interface\AddOns (Kaballaddon and its modules), replacing old copies.
#   Your data (nodes, prices, requests, settings) lives in the WTF folder and is never touched.
# - Removes QuestRadar (the old name of Plan de Misiones).
# - Questie: needed only by Plan de Misiones and Plan de Mazmorra. Installed from its official GitHub release
#   ONLY if missing; an existing Questie is never touched. When this installer adds it, Plan de Misiones puts it
#   in "quiet" mode (no icons/tracker) on first login.
# - TomTom: optional (arrow for Plan de Misiones, Plan de Mazmorra and Plan de Oficios). Offers its page.
# Based on the Plan de Misiones installer.
param(
    [string]$WowPath,      # _forever_ folder (or the World of Warcraft folder)
    [switch]$Yes,          # answer yes to every question
    [switch]$NoDownload,   # never download Questie (testing / offline)
    [switch]$NoBrowser     # never open web pages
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

Write-Host ''
Say '=== Instalador de Kaballaddon ===' '=== Kaballaddon installer ===' 'Cyan'
Write-Host ''

# 1. Locate the game
$forever = if ($WowPath) { Resolve-Forever $WowPath } else { Find-Forever }
if (-not $forever) {
    Say 'No encuentro World of Warcraft Forever automáticamente.' 'Could not find World of Warcraft Forever automatically.' 'Yellow'
    $forever = Resolve-Forever (Pick-Folder)
}
if (-not $forever) {
    Say 'Carpeta no válida: debe ser "_forever_" (la que contiene Wow.exe e Interface).' 'Invalid folder: it must be "_forever_" (the one with Wow.exe and Interface).' 'Red'
    exit 1
}
$addons = Join-Path $forever 'Interface\AddOns'
New-Item -ItemType Directory -Force -Path $addons | Out-Null
Say "Juego encontrado: $forever" "Game found: $forever" 'Green'

# 2. Kaballaddon and its modules
$src = Join-Path $here 'AddOns'
if (-not (Test-Path (Join-Path $src 'Kaballaddon\Kaballaddon.toc'))) {
    Say 'Falta la carpeta AddOns junto al instalador. Descomprime el zip completo.' 'The AddOns folder is missing next to the installer. Extract the whole zip.' 'Red'
    exit 1
}
$names = @()
foreach ($dir in (Get-ChildItem -Path $src -Directory)) {
    $dst = Join-Path $addons $dir.Name
    if (Test-Path $dst) { Remove-Item -Recurse -Force $dst }
    Copy-Item -Recurse $dir.FullName $dst
    $names += $dir.Name
}
Say ("Instalado: " + ($names -join ', ')) ("Installed: " + ($names -join ', ')) 'Green'
$old = Join-Path $addons 'QuestRadar'
$fromQuestRadar = Test-Path $old
if ($fromQuestRadar) {
    Remove-Item -Recurse -Force $old
    Say 'Borrada la versión antigua de Plan de Misiones (QuestRadar).' 'Removed the old version of Plan de Misiones (QuestRadar).' 'Green'
}

# 3. Questie (needed by Plan de Misiones and Plan de Mazmorra): only if missing
$installedQuestie = $false
# Any Questie .toc counts (CurseForge / WowUp packages may name it differently): an existing Questie is never replaced.
$hasQuestie = [bool](Get-ChildItem -Path (Join-Path $addons 'Questie') -Filter 'Questie*.toc' -ErrorAction SilentlyContinue)
$hasQuestieDB = Test-Path (Join-Path $addons 'QuestieDB')
if ($hasQuestie -and $hasQuestieDB) {
    Say 'Questie ya está instalado: no lo toco.' 'Questie is already installed: leaving it as is.' 'Green'
} else {
    Say 'Plan de Misiones y Plan de Mazmorra necesitan Questie (sacan de él los datos de misiones) y no lo tienes. El resto de Kaballaddon funciona sin él.' 'Plan de Misiones and Plan de Mazmorra need Questie (their quest data source) and it is not installed. The rest of Kaballaddon works without it.' 'Yellow'
    Say 'Lo instalaré en modo discreto: sin iconos en el mapa ni rastreador. Se puede activar luego con /pdm questie.' 'It will be installed in quiet mode: no map icons or tracker. You can turn it on later with /pdm questie.'
    if ($NoDownload) {
        Say 'Descarga desactivada (-NoDownload).' 'Download disabled (-NoDownload).' 'Yellow'
    } elseif (Ask '¿Descargar Questie de su GitHub oficial (unos 90 MB)?' 'Download Questie from its official GitHub (about 90 MB)?') {
        $tmp = Join-Path $env:TEMP ('KaballaddonSetup_' + [guid]::NewGuid().ToString('N'))
        try {
            [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
            $rel = Invoke-RestMethod -UseBasicParsing -Headers @{ 'User-Agent' = 'Kaballaddon-Installer' } 'https://api.github.com/repos/Questie/Questie/releases/latest'
            $asset = $rel.assets | Where-Object { $_.name -like 'Questie-*.zip' } | Select-Object -First 1
            if (-not $asset) { throw 'No Questie zip in the latest release' }
            New-Item -ItemType Directory -Force -Path $tmp | Out-Null
            $zip = Join-Path $tmp 'questie.zip'
            Say "Descargando $($asset.name)..." "Downloading $($asset.name)..."
            $ProgressPreference = 'SilentlyContinue'
            Invoke-WebRequest -UseBasicParsing -Headers @{ 'User-Agent' = 'Kaballaddon-Installer' } $asset.browser_download_url -OutFile $zip
            Expand-Archive -Path $zip -DestinationPath (Join-Path $tmp 'x') -Force
            foreach ($name in 'Questie', 'QuestieDB', 'QuestieTrace') {
                $from = Join-Path $tmp "x\$name"
                if (Test-Path $from) {
                    $to = Join-Path $addons $name
                    if (Test-Path $to) { Remove-Item -Recurse -Force $to }
                    Copy-Item -Recurse $from $to
                }
            }
            if (-not (Get-ChildItem -Path (Join-Path $addons 'Questie') -Filter 'Questie*.toc' -ErrorAction SilentlyContinue)) { throw 'Questie .toc not found after extracting' }
            $installedQuestie = $true
            # Mark it so Desinstalar.bat knows this Questie came from here (a Questie update replaces the folder and drops the mark).
            [IO.File]::WriteAllText((Join-Path $addons 'Questie\Kaballaddon-installed.txt'), "Installed by the Kaballaddon installer on $(Get-Date -Format 'yyyy-MM-dd').", (New-Object Text.UTF8Encoding $false))
            Say "Questie $($rel.tag_name) instalado." "Questie $($rel.tag_name) installed." 'Green'
        } catch {
            Say "No se pudo descargar Questie: $($_.Exception.Message)" "Could not download Questie: $($_.Exception.Message)" 'Red'
            Say 'Instálalo a mano desde https://github.com/Questie/Questie/releases (o CurseForge / WowUp).' 'Install it manually from https://github.com/Questie/Questie/releases (or CurseForge / WowUp).' 'Yellow'
            if (-not $NoBrowser) { Start-Process 'https://github.com/Questie/Questie/releases' }
        } finally {
            if (Test-Path $tmp) { Remove-Item -Recurse -Force $tmp -ErrorAction SilentlyContinue }
        }
    } else {
        Say 'Sin Questie, Plan de Misiones y Plan de Mazmorra no se cargarán (el resto sí). Puedes volver a ejecutar este instalador cuando quieras.' 'Without Questie, Plan de Misiones and Plan de Mazmorra will not load (the rest will). You can run this installer again any time.' 'Yellow'
    }
}

# Tell Plan de Misiones what this installer added (it makes Questie quiet on first login only in that case).
$stamp = Get-Date -Format 'yyyy-MM-dd'
$flag = if ($installedQuestie) { 'true' } else { 'false' }
$marks = 'Kaballaddon-installed.txt', 'PlanDeMisiones-installed.txt', 'QuestRadar-installed.txt'
$ours = $installedQuestie
foreach ($m in $marks) { if (Test-Path (Join-Path $addons "Questie\$m")) { $ours = $true } }
$oursFlag = if ($ours) { 'true' } else { 'false' }
$fromFlag = if ($fromQuestRadar) { 'true' } else { 'false' }
$installed = @"
-- Written by the Kaballaddon installer on $stamp.
PlanDeMisiones_Install = { questie = $flag, questieOurs = $oursFlag, fromQuestRadar = $fromFlag }
"@
if (Test-Path (Join-Path $addons 'PlanDeMisiones')) {
    [IO.File]::WriteAllText((Join-Path $addons 'PlanDeMisiones\Installed.lua'), $installed, (New-Object Text.UTF8Encoding $false))
}

# 4. TomTom (optional)
if (Test-Path (Join-Path $addons 'TomTom\TomTom.toc')) {
    Say 'TomTom ya está instalado.' 'TomTom is already installed.' 'Green'
} else {
    Say 'TomTom (opcional) no está instalado. Sin él se usa la chincheta del mapa del juego.' 'TomTom (optional) is not installed. Without it the game''s map pin is used.'
    Say 'Con TomTom tendrás una flecha en pantalla (misiones, mazmorras, instructores). Se instala desde CurseForge o su app.' 'TomTom gives you an on-screen arrow (quests, dungeons, trainers). Install it from CurseForge or its app.'
    if (-not $NoBrowser -and (Ask '¿Abrir la página de TomTom?' 'Open the TomTom page?' $false)) {
        Start-Process 'https://www.curseforge.com/wow/addons/tomtom'
    }
}

Write-Host ''
if (Get-Process -Name 'Wow' -ErrorAction SilentlyContinue) {
    Say 'El juego está abierto: ciérralo del todo y vuelve a abrirlo (/reload no detecta addons nuevos).' 'The game is running: close it completely and start it again (/reload does not detect new addons).' 'Yellow'
}
Say 'Listo. En el juego: la caballa del minimapa o /kb. Si la lista de AddOns dice "desactualizado", marca "Cargar addons desactualizados".' 'Done. In game: the minimap mackerel or /kb. If the AddOns list says "out of date", tick "Load out of date AddOns".' 'Cyan'
