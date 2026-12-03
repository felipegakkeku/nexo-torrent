param(
  [switch]$CreateShortcuts
)

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$srcCs = Join-Path $PSScriptRoot 'launcher.cs'
$outExe = Join-Path $root 'NexoTorrent.exe'
$iconIco = Join-Path $root 'desktop\assets\icon.ico'

if (-not (Test-Path $srcCs)) {
  throw "Codigo-fonte do launcher nao encontrado em $srcCs"
}
if (-not (Test-Path $iconIco)) {
  throw "Icone nao encontrado em $iconIco"
}

$cscCandidates = @(
  (Join-Path $env:WINDIR 'Microsoft.NET\Framework64\v4.0.30319\csc.exe'),
  (Join-Path $env:WINDIR 'Microsoft.NET\Framework\v4.0.30319\csc.exe')
)
$csc = $cscCandidates | Where-Object { Test-Path $_ } | Select-Object -First 1
if (-not $csc) {
  throw "Compilador csc.exe (.NET Framework 4.x) nao encontrado."
}

& $csc /nologo /target:winexe /optimize+ /platform:x64 "/win32icon:$iconIco" /r:System.Windows.Forms.dll "/out:$outExe" $srcCs
if ($LASTEXITCODE -ne 0 -or -not (Test-Path $outExe)) {
  throw "Falha ao compilar $outExe"
}

Write-Output "Launcher compilado em $outExe"

if ($CreateShortcuts) {
  $shell = New-Object -ComObject WScript.Shell
  $shortcutPaths = @(
    (Join-Path ([Environment]::GetFolderPath('Desktop')) 'Nexo Torrent.lnk'),
    (Join-Path $env:APPDATA 'Microsoft\Windows\Start Menu\Programs\Nexo Torrent.lnk')
  )
  foreach ($lnkPath in $shortcutPaths) {
    $parent = Split-Path -Parent $lnkPath
    if (-not (Test-Path $parent)) {
      New-Item -ItemType Directory -Path $parent -Force | Out-Null
    }
    $sc = $shell.CreateShortcut($lnkPath)
    $sc.TargetPath = $outExe
    $sc.WorkingDirectory = $root
    $sc.IconLocation = "$iconIco,0"
    $sc.Description = 'Nexo Torrent - Cliente BitTorrent de alta velocidade'
    $sc.Save()
    Write-Output "Atalho criado/atualizado: $lnkPath"
  }
}
