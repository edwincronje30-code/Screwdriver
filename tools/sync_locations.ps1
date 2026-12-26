# Canonical dataset lives in shared/assets/. Apps declare their own
# copies as assets (simple `assets/...` paths, no package prefix).
# Run this after editing shared/assets/south_africa_locations.json:
#   powershell -ExecutionPolicy Bypass -File tools\sync_locations.ps1
$root = Split-Path $PSScriptRoot -Parent
$src = Join-Path $root "shared\assets\south_africa_locations.json"
Copy-Item $src (Join-Path $root "main_app\assets\south_africa_locations.json") -Force
Copy-Item $src (Join-Path $root "admin_app\assets\south_africa_locations.json") -Force
Write-Host "Synced south_africa_locations.json -> main_app/assets, admin_app/assets"
