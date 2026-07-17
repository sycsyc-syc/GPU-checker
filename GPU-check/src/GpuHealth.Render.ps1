Set-StrictMode -Version Latest
$script:UseColor = $true

function Set-GpuHealthRenderOption {
    param([bool]$UseColor)
    $script:UseColor = $UseColor
}

function Get-StatusColor {
    param([string]$Status)
    switch ($Status) {
        'PASS' { return 'Green' }
        'WARN' { return 'Yellow' }
        'FAIL' { return 'Red' }
        default { return 'Gray' }
    }
}

function Write-Section {
    param([string]$Title, [switch]$Quiet)
    if ($Quiet) { return }
    Write-Host "`n╔══ $Title $('═' * [Math]::Max(8, 66 - $Title.Length))" -ForegroundColor Cyan
}

function Write-Kv {
    param([string]$Key, [object]$Value, [ConsoleColor]$Color = 'Gray', [switch]$Quiet)
    if ($Quiet) { return }
    $label = ($Key + ':').PadRight(24)
    if ($script:UseColor) {
        Write-Host "  $label" -NoNewline -ForegroundColor DarkGray
        Write-Host "$Value" -ForegroundColor $Color
    } else {
        Write-Host "  $label$Value"
    }
}

function Write-GpuDashboard {
    param([object]$Report, [hashtable]$Thresholds, [switch]$Quiet)
    if ($Quiet) { return }
    Write-Host ''
    Write-Host '   ______ ____  __  __   __  __           ____  __  __       ________              __  ' -ForegroundColor Cyan
    Write-Host '  / ____// __ \/ / / /  / / / /___  ____ / / /_/ / / /      / ____/ /_  ___  _____/ /__' -ForegroundColor Cyan
    Write-Host ' / / __ / /_/ / / / /  / /_/ / __ \/ __ `/ / __/ /_/ /_____/ /   / __ \/ _ \/ ___/ //_/' -ForegroundColor Cyan
    Write-Host '/ /_/ // ____/ /_/ /  / __  / /_/ / /_/ / / /_/ __  /_____/ /___/ / / /  __/ /__/ ,<   ' -ForegroundColor Cyan
    Write-Host '\____//_/    \____/  /_/ /_/\____/\__,_/_/\__/_/ /_/      \____/_/ /_/\___/\___/_/|_|  ' -ForegroundColor Cyan

    $scoreColor = if ($Report.Assessment.Score -ge 90) { 'Green' } elseif ($Report.Assessment.Score -ge 75) { 'Yellow' } else { 'Red' }
    $riskColor = if ($Report.Assessment.Risk -eq 'LOW') { 'Green' } elseif ($Report.Assessment.Risk -eq 'MEDIUM') { 'Yellow' } else { 'Red' }
    Write-Section 'Executive Summary'
    Write-Kv 'Health Score' "$($Report.Assessment.Score)/100  [$($Report.Assessment.Level)]" $scoreColor
    Write-Kv 'Risk Level' $Report.Assessment.Risk $riskColor
    Write-Kv 'Computer' "$($Report.Host.ComputerName) / $($Report.Host.UserName)" 'Gray'
    Write-Kv 'Timestamp' $Report.Host.Timestamp 'Gray'
    Write-Kv 'OS / Uptime' "$($Report.Host.OS) / $($Report.Host.UptimeHours)h" 'Gray'

    Write-Section 'GPU Telemetry'
    if (@($Report.GpuTelemetry).Count -eq 0) {
        Write-Kv 'nvidia-smi' 'Not available; showing WMI inventory only' 'Yellow'
    } else {
        foreach ($gpu in @($Report.GpuTelemetry)) {
            Write-Host "`n  [$($gpu.Index)] $($gpu.Name)  Driver $($gpu.DriverVersion)  P-State $($gpu.PerformanceState)" -ForegroundColor White
            $tempColor = if ($gpu.TemperatureC -ge $Thresholds.GpuTempCritical) { 'Red' } elseif ($gpu.TemperatureC -ge $Thresholds.GpuTempWarn) { 'Yellow' } else { 'Green' }
            Write-Kv 'Temperature' "$($gpu.TemperatureC)°C" $tempColor
            Write-Kv 'GPU Utilization' (Format-HealthBar $gpu.UtilizationPct) ($(if ($gpu.UtilizationPct -ge $Thresholds.GpuUtilWarn) { 'Yellow' } else { 'Green' }))
            Write-Kv 'VRAM Usage' ("{0} / {1} MiB  {2}" -f $gpu.MemoryUsedMiB, $gpu.MemoryTotalMiB, (Format-HealthBar $gpu.MemoryPct)) ($(if ($gpu.MemoryPct -ge $Thresholds.MemoryWarn) { 'Yellow' } else { 'Green' }))
            Write-Kv 'Power' ("{0} / {1} W  {2}" -f $gpu.PowerDrawW, $gpu.PowerLimitW, (Format-HealthBar $gpu.PowerPct)) 'Gray'
            Write-Kv 'Clocks' ("Graphics $($gpu.GraphicsClockMHz) MHz / Memory $($gpu.MemoryClockMHz) MHz") 'Gray'
        }
    }

    Write-Section 'Display Inventory'
    foreach ($gpu in @($Report.GpuInventory)) {
        Write-Host "  • $($gpu.Name)" -ForegroundColor White
        Write-Kv 'Driver' $gpu.DriverVersion 'Gray'
        Write-Kv 'Adapter RAM' "$($gpu.AdapterRamGb) GB" 'Gray'
        Write-Kv 'Current Mode' $gpu.CurrentMode 'Gray'
        Write-Kv 'Status' $gpu.Status ($(if ($gpu.Status -eq 'OK') { 'Green' } else { 'Yellow' }))
    }

    Write-Section 'Host & Network'
    Write-Kv 'CPU' $Report.Host.CPU 'Gray'
    Write-Kv 'CPU Load' (Format-HealthBar $Report.Host.CpuLoadPct) ($(if ($Report.Host.CpuLoadPct -ge 85) { 'Yellow' } else { 'Green' }))
    Write-Kv 'Memory' ("$($Report.Host.MemoryTotalGb) GB total / $(Format-HealthBar $Report.Host.MemoryUsedPct)") ($(if ($Report.Host.MemoryUsedPct -ge $Thresholds.MemoryWarn) { 'Yellow' } else { 'Green' }))
    foreach ($disk in @($Report.Host.Disks)) { Write-Kv "Disk $($disk.Drive)" ("$($disk.FreeGb) GB free / $(Format-HealthBar $disk.UsedPct)") ($(if ($disk.UsedPct -ge $Thresholds.DiskWarn) { 'Yellow' } else { 'Green' })) }
    foreach ($net in @($Report.Network)) { Write-Kv "Ping $($net.Target)" ($(if ($net.Reachable) { "OK / $($net.AvgLatencyMs) ms" } else { 'FAILED' })) ($(if ($net.Reachable) { 'Green' } else { 'Red' })) }

    Write-Section 'Top GPU Processes'
    if (@($Report.GpuProcesses).Count -eq 0) { Write-Kv 'Processes' 'No active NVIDIA compute process detected' 'Gray' }
    else { $Report.GpuProcesses | Select-Object -First 8 | ForEach-Object { Write-Kv "PID $($_.Pid)" ("$($_.Name) / $($_.UsedMemoryMiB) MiB VRAM / CPU $($_.CpuSeconds)s") 'Gray' } }

    Write-Section 'Findings & Recommendations'
    foreach ($finding in @($Report.Assessment.Findings)) {
        Write-Host "  [$($finding.Status)] $($finding.Category) - $($finding.Message)" -ForegroundColor (Get-StatusColor $finding.Status)
        if ($finding.Recommendation) { Write-Host "         ↳ $($finding.Recommendation)" -ForegroundColor DarkGray }
    }
}

function Export-GpuHealthJson {
    param([object]$Report, [string]$Path, [string]$BasePath)
    $target = Resolve-ReportPath -Path $Path -BasePath $BasePath
    $Report | ConvertTo-Json -Depth 8 | Set-Content -Path $target -Encoding UTF8
    return $target
}

function Export-GpuHealthHtml {
    param([object]$Report, [string]$Path, [string]$BasePath)
    Add-Type -AssemblyName System.Web
    $findingsHtml = ($Report.Assessment.Findings | ForEach-Object {
        $class = $_.Status.ToLowerInvariant()
        "<tr><td class='$class'>$($_.Status)</td><td>$($_.Category)</td><td>$([System.Web.HttpUtility]::HtmlEncode($_.Message))</td><td>$([System.Web.HttpUtility]::HtmlEncode($_.Recommendation))</td></tr>"
    }) -join "`n"
    $gpuHtml = ($Report.GpuTelemetry | ForEach-Object {
        "<tr><td>$($_.Index)</td><td>$([System.Web.HttpUtility]::HtmlEncode($_.Name))</td><td>$($_.TemperatureC)°C</td><td>$($_.UtilizationPct)%</td><td>$($_.MemoryUsedMiB)/$($_.MemoryTotalMiB) MiB</td><td>$($_.PowerDrawW)/$($_.PowerLimitW) W</td></tr>"
    }) -join "`n"
    if (-not $gpuHtml) { $gpuHtml = '<tr><td colspan="6">No NVIDIA telemetry available.</td></tr>' }
    $html = @"
<!doctype html><html lang="zh-CN"><head><meta charset="utf-8"><title>GPU Health Report</title>
<style>body{font-family:Segoe UI,Arial,sans-serif;background:#0b1020;color:#e5e7eb;margin:0;padding:32px}.card{background:#111827;border:1px solid #334155;border-radius:18px;padding:22px;margin:16px 0;box-shadow:0 18px 45px #0005}.score{font-size:58px;font-weight:800;color:#67e8f9}.pill{display:inline-block;padding:6px 12px;border-radius:999px;background:#1f2937;color:#fde68a}table{width:100%;border-collapse:collapse}td,th{padding:10px;border-bottom:1px solid #334155;text-align:left}.pass{color:#86efac}.warn{color:#fde047}.fail{color:#fca5a5}h1,h2{margin:0 0 12px}.muted{color:#94a3b8}</style></head>
<body><h1>GPU Health Check Pro</h1><div class="muted">$($Report.Host.ComputerName) · $($Report.Host.Timestamp)</div>
<div class="card"><div class="score">$($Report.Assessment.Score)/100</div><span class="pill">$($Report.Assessment.Level)</span> <span class="pill">Risk: $($Report.Assessment.Risk)</span></div>
<div class="card"><h2>GPU Telemetry</h2><table><tr><th>#</th><th>Name</th><th>Temp</th><th>Util</th><th>VRAM</th><th>Power</th></tr>$gpuHtml</table></div>
<div class="card"><h2>Findings</h2><table><tr><th>Status</th><th>Category</th><th>Message</th><th>Recommendation</th></tr>$findingsHtml</table></div>
<div class="card"><h2>Host</h2><p>$($Report.Host.OS) · Uptime $($Report.Host.UptimeHours)h · CPU Load $($Report.Host.CpuLoadPct)% · Memory $($Report.Host.MemoryUsedPct)%</p></div>
</body></html>
"@
    $target = Resolve-ReportPath -Path $Path -BasePath $BasePath
    [System.IO.File]::WriteAllText($target, $html, [System.Text.UTF8Encoding]::new($false))
    return $target
}
