# Exporta DSJRetro para Windows y Web y deja los .zip listos para subir a itch.io.
# Uso (desde la raíz del proyecto):  powershell -ExecutionPolicy Bypass -File tools\build_release.ps1
# Requiere Godot 4.7.2 con sus export templates instaladas. Busca Godot en GODOT_EXE,
# en el PATH o en .godot\runtime\Godot.exe.

$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
Set-Location $root

$godot = $env:GODOT_EXE
if (-not $godot) {
    $command = Get-Command godot, godot4 -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($command) { $godot = $command.Source }
}
if (-not $godot -and (Test-Path ".godot\runtime\Godot.exe")) { $godot = ".godot\runtime\Godot.exe" }
if (-not $godot) { throw "No se encontró Godot 4.7.2. Define GODOT_EXE o agrega Godot al PATH." }

New-Item -ItemType Directory -Force "builds\windows", "builds\web", "builds\itch" | Out-Null

Write-Host "Exportando Windows..."
& $godot --headless --path . --export-release "Windows Desktop" "builds/windows/DSJRetro.exe"
if (-not (Test-Path "builds\windows\DSJRetro.exe")) { throw "Falló la exportación de Windows." }

Write-Host "Exportando Web..."
& $godot --headless --path . --export-release "Web" "builds/web/index.html"
if (-not (Test-Path "builds\web\index.html")) { throw "Falló la exportación Web." }

# itch.io necesita index.html en la raíz del .zip web.
Compress-Archive -Path "builds\web\*" -DestinationPath "builds\itch\DSJRetro-web.zip" -Force
Compress-Archive -Path "builds\windows\DSJRetro.exe" -DestinationPath "builds\itch\DSJRetro-windows.zip" -Force

Get-ChildItem "builds\itch" | Format-Table Name, @{Name = "MB"; Expression = { [math]::Round($_.Length / 1MB, 1) } }
Write-Host "Listo. Sube los archivos de builds\itch siguiendo docs\DEPLOY_ITCH.md"
