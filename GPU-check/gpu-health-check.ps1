<#
.SYNOPSIS
    GPU Health Check Pro entrypoint.
.DESCRIPTION
    Loads configuration and modules, runs GPU health collection, prints dashboard,
    and optionally exports JSON/HTML reports.
#>
[CmdletBinding()]
param(
    [string]$ConfigPath = '.\config\gpu-health.config.psd1',
    [string[]]$PingTarget,
    [int]$SampleSeconds,
    [string]$ExportJson,
    [string]$ExportHtml,
    [switch]$UseDefaultExport,
    [switch]$NoColor,
    [switch]$Quiet
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$scriptRoot = Split-Path -Parent $MyInvocation.MyCommand.Path

. (Join-Path $scriptRoot 'src\GpuHealth.Common.ps1')
. (Join-Path $scriptRoot 'src\GpuHealth.Assessment.ps1')
. (Join-Path $scriptRoot 'src\GpuHealth.Collector.ps1')
. (Join-Path $scriptRoot 'src\GpuHealth.Render.ps1')

$configFullPath = if ([System.IO.Path]::IsPathRooted($ConfigPath)) { $ConfigPath } else { Join-Path $scriptRoot $ConfigPath }
$config = Import-PowerShellDataFile -Path $configFullPath
if ($PSBoundParameters.ContainsKey('PingTarget')) { $config.PingTargets = $PingTarget }
if ($PSBoundParameters.ContainsKey('SampleSeconds')) { $config.SampleSeconds = $SampleSeconds }

Set-GpuHealthRenderOption -UseColor (-not $NoColor)
$report = New-GpuHealthReport -Config $config
Write-GpuDashboard -Report $report -Thresholds $config.Thresholds -Quiet:$Quiet

if ($UseDefaultExport) {
    $ExportJson = $config.Report.DefaultJsonPath
    $ExportHtml = $config.Report.DefaultHtmlPath
}
if ($ExportJson) {
    $jsonPath = Export-GpuHealthJson -Report $report -Path $ExportJson -BasePath $scriptRoot
    if (-not $Quiet) { Write-Kv 'JSON Report' $jsonPath 'Cyan' }
}
if ($ExportHtml) {
    $htmlPath = Export-GpuHealthHtml -Report $report -Path $ExportHtml -BasePath $scriptRoot
    if (-not $Quiet) { Write-Kv 'HTML Report' $htmlPath 'Cyan' }
}

if ($report.Assessment.Risk -eq 'HIGH') { exit 2 }
if ($report.Assessment.Risk -eq 'MEDIUM') { exit 1 }
exit 0
