$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$venvPy = Join-Path $root 'engine\.venv\Scripts\python.exe'
$uiDist = Join-Path $root 'ui\dist\index.html'
$electronDist = Join-Path $root 'desktop\node_modules\electron\dist'

if (-not (Test-Path $venvPy)) {
  throw "Ambiente Python nao encontrado em $venvPy. Execute scripts\setup.ps1 primeiro."
}
if (-not (Test-Path $electronDist)) {
  throw "Runtime Electron nao encontrado em $electronDist. Execute scripts\setup.ps1 primeiro."
}

if (-not (Test-Path $uiDist)) {
  Write-Host "Build da UI nao encontrado. Executando npm run build..."
  Push-Location (Join-Path $root 'ui')
  npm run build
  Pop-Location
}

Write-Host "1. Compilando launcher nativo NexoTorrent.exe..."
& powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot 'build-launcher.ps1')
if ($LASTEXITCODE -ne 0) { throw "Falha ao compilar NexoTorrent.exe" }

Write-Host "2. Verificando PyInstaller..."
$pyiExe = Join-Path $root 'engine\.venv\Scripts\pyinstaller.exe'
if (-not (Test-Path $pyiExe)) {
  Write-Host "Instalando pyinstaller no venv..."
  & $venvPy -m pip install pyinstaller
  if ($LASTEXITCODE -ne 0) { throw "Falha ao instalar pyinstaller" }
}

$buildDir = Join-Path $root 'build'
$pyiSrc = Join-Path $buildDir 'engine-src'
$pyiDist = Join-Path $buildDir 'pyinstaller-dist'
$pyiWork = Join-Path $buildDir 'pyinstaller-work'
$pyiSpec = Join-Path $buildDir 'pyinstaller-spec'
$distDir = Join-Path $root 'dist'
$stageRoot = Join-Path $distDir 'NexoTorrent'
$zipPath = Join-Path $distDir 'NexoTorrent-v1.1.2-win64-portable.zip'

if (Test-Path $buildDir) { Remove-Item -Recurse -Force $buildDir }
if (Test-Path $stageRoot) { Remove-Item -Recurse -Force $stageRoot }
if (Test-Path $zipPath) { Remove-Item -Force $zipPath }
New-Item -ItemType Directory -Path $pyiSrc, $pyiDist, $pyiWork, $pyiSpec, $stageRoot -Force | Out-Null

Get-ChildItem (Join-Path $root 'engine') -Filter '*.py' | Where-Object { $_.Name -ne '__init__.py' } | ForEach-Object {
  Copy-Item $_.FullName $pyiSrc
}

Write-Host "3. Empacotando motor Python (nexo-engine)..."
$pyiArgs = @(
  '-m', 'PyInstaller',
  '--noconfirm',
  '--clean',
  '--onedir',
  '--console',
  '--name', 'nexo-engine',
  '--distpath', $pyiDist,
  '--workpath', $pyiWork,
  '--specpath', $pyiSpec,
  '--paths', $pyiSrc,
  '--collect-all', 'libtorrent',
  '--collect-data', 'certifi',
  '--hidden-import', 'uvicorn.logging',
  '--hidden-import', 'uvicorn.loops',
  '--hidden-import', 'uvicorn.loops.auto',
  '--hidden-import', 'uvicorn.loops.asyncio',
  '--hidden-import', 'uvicorn.protocols',
  '--hidden-import', 'uvicorn.protocols.http',
  '--hidden-import', 'uvicorn.protocols.http.auto',
  '--hidden-import', 'uvicorn.protocols.http.h11_impl',
  '--hidden-import', 'uvicorn.protocols.http.httptools_impl',
  '--hidden-import', 'uvicorn.protocols.websockets',
  '--hidden-import', 'uvicorn.protocols.websockets.auto',
  '--hidden-import', 'uvicorn.protocols.websockets.websockets_impl',
  '--hidden-import', 'uvicorn.lifespan',
  '--hidden-import', 'uvicorn.lifespan.on',
  '--hidden-import', 'uvicorn.lifespan.off',
  '--hidden-import', 'multipart',
  '--hidden-import', 'python_multipart',
  (Join-Path $pyiSrc 'main.py')
)
& $venvPy @pyiArgs
if ($LASTEXITCODE -ne 0) { throw "PyInstaller falhou." }

$frozenEngineDir = Join-Path $pyiDist 'nexo-engine'
if (-not (Test-Path (Join-Path $frozenEngineDir 'nexo-engine.exe'))) {
  throw "nexo-engine.exe nao foi gerado em $frozenEngineDir"
}

Write-Host "4. Montando pacote portatil em $stageRoot..."
Copy-Item (Join-Path $root 'NexoTorrent.exe') $stageRoot
if (Test-Path (Join-Path $root 'README.md')) { Copy-Item (Join-Path $root 'README.md') $stageRoot }
if (Test-Path (Join-Path $root 'LICENSE')) { Copy-Item (Join-Path $root 'LICENSE') $stageRoot }

# desktop/
$stageDesktop = Join-Path $stageRoot 'desktop'
$stageElectronDist = Join-Path $stageDesktop 'node_modules\electron\dist'
New-Item -ItemType Directory -Path $stageDesktop, $stageElectronDist -Force | Out-Null
Copy-Item (Join-Path $root 'desktop\main.js') $stageDesktop
Copy-Item (Join-Path $root 'desktop\preload.js') $stageDesktop
Copy-Item (Join-Path $root 'desktop\package.json') $stageDesktop
Copy-Item (Join-Path $root 'desktop\assets') (Join-Path $stageDesktop 'assets') -Recurse

Get-ChildItem $electronDist | ForEach-Object {
  if ($_.Name -eq 'locales') {
    $locDst = Join-Path $stageElectronDist 'locales'
    New-Item -ItemType Directory -Path $locDst -Force | Out-Null
    foreach ($pak in @('pt-BR.pak', 'en-US.pak')) {
      $pakSrc = Join-Path $_.FullName $pak
      if (Test-Path $pakSrc) { Copy-Item $pakSrc $locDst }
    }
  } else {
    Copy-Item $_.FullName $stageElectronDist -Recurse
  }
}

# ui/dist/
$stageUi = Join-Path $stageRoot 'ui'
New-Item -ItemType Directory -Path $stageUi -Force | Out-Null
Copy-Item (Join-Path $root 'ui\dist') (Join-Path $stageUi 'dist') -Recurse

# engine/nexo-engine/
$stageEngine = Join-Path $stageRoot 'engine'
New-Item -ItemType Directory -Path $stageEngine -Force | Out-Null
Copy-Item $frozenEngineDir (Join-Path $stageEngine 'nexo-engine') -Recurse

# scripts/
$stageScripts = Join-Path $stageRoot 'scripts'
New-Item -ItemType Directory -Path $stageScripts -Force | Out-Null
Copy-Item (Join-Path $root 'scripts\register-handlers.ps1') $stageScripts
Copy-Item (Join-Path $root 'scripts\unregister-handlers.ps1') $stageScripts

Write-Host "5. Compactando ZIP portatil em $zipPath..."
Add-Type -AssemblyName System.IO.Compression.FileSystem
[System.IO.Compression.ZipFile]::CreateFromDirectory(
  $stageRoot,
  $zipPath,
  [System.IO.Compression.CompressionLevel]::Optimal,
  $true
)

if (Test-Path $buildDir) { Remove-Item -Recurse -Force $buildDir }

$zipInfo = Get-Item $zipPath
Write-Host ("ZIP gerado com sucesso: {0} ({1:N1} MB)" -f $zipInfo.FullName, ($zipInfo.Length / 1MB))
