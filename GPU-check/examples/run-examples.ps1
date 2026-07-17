# 示例命令集合

$root = Split-Path -Parent $PSScriptRoot
Set-Location $root

Write-Host "Example 1: dashboard only" -ForegroundColor Cyan
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\gpu-health-check.ps1

Write-Host "Example 2: export default reports" -ForegroundColor Cyan
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\gpu-health-check.ps1 -UseDefaultExport

Write-Host "Example 3: quiet mode for automation" -ForegroundColor Cyan
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\gpu-health-check.ps1 -Quiet -UseDefaultExport
