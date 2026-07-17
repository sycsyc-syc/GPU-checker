Set-StrictMode -Version Latest

function New-Finding {
    param(
        [ValidateSet('PASS', 'WARN', 'FAIL')] [string]$Status,
        [string]$Category,
        [string]$Message,
        [int]$Penalty = 0,
        [string]$Recommendation = ''
    )
    [pscustomobject]@{
        Status = $Status
        Category = $Category
        Message = $Message
        Penalty = $Penalty
        Recommendation = $Recommendation
    }
}

function Add-Finding {
    param(
        [System.Collections.Generic.List[object]]$Findings,
        [string]$Status,
        [string]$Category,
        [string]$Message,
        [int]$Penalty,
        [string]$Recommendation = ''
    )
    $Findings.Add((New-Finding -Status $Status -Category $Category -Message $Message -Penalty $Penalty -Recommendation $Recommendation)) | Out-Null
}

function Get-HealthAssessment {
    param(
        [object[]]$NvidiaGpu,
        [object[]]$WmiGpu,
        [object]$HostSnapshot,
        [object[]]$Network,
        [object[]]$Events,
        [hashtable]$Thresholds
    )
    $findings = [System.Collections.Generic.List[object]]::new()
    if (@($WmiGpu).Count -eq 0) {
        Add-Finding $findings 'FAIL' 'Inventory' '未检测到显卡控制器。' 25 '检查设备管理器、驱动安装和 BIOS/虚拟化透传配置。'
    } else {
        Add-Finding $findings 'PASS' 'Inventory' "检测到 $(@($WmiGpu).Count) 个显示控制器。" 0
    }
    if (@($NvidiaGpu).Count -eq 0) {
        Add-Finding $findings 'WARN' 'Telemetry' '未获得 nvidia-smi 遥测，无法展示温度/功耗/显存细节。' 8 '如使用 NVIDIA GPU，请确认驱动和 nvidia-smi 可用；非 NVIDIA 可忽略。'
    }
    foreach ($gpu in @($NvidiaGpu)) {
        if ($gpu.TemperatureC -ge $Thresholds.GpuTempCritical) {
            Add-Finding $findings 'FAIL' 'Thermal' "$($gpu.Name) 温度 $($gpu.TemperatureC)°C，达到危险阈值。" 25 '立即降低负载，检查风扇、风道、灰尘和机房温度。'
        } elseif ($gpu.TemperatureC -ge $Thresholds.GpuTempWarn) {
            Add-Finding $findings 'WARN' 'Thermal' "$($gpu.Name) 温度 $($gpu.TemperatureC)°C，接近高温区。" 12 '建议检查散热和持续负载曲线。'
        } else {
            Add-Finding $findings 'PASS' 'Thermal' "$($gpu.Name) 温度 $($gpu.TemperatureC)°C 正常。" 0
        }
        if ($gpu.MemoryPct -ge $Thresholds.MemoryWarn) { Add-Finding $findings 'WARN' 'VRAM' "$($gpu.Name) 显存占用 $($gpu.MemoryPct)%。" 10 '检查长驻 GPU 进程，必要时释放显存或降低 batch size。' }
        if ($gpu.UtilizationPct -ge $Thresholds.GpuUtilWarn) { Add-Finding $findings 'WARN' 'Utilization' "$($gpu.Name) 利用率 $($gpu.UtilizationPct)%，处于高负载。" 5 '如果非预期高负载，请检查进程列表。' }
    }
    if ($HostSnapshot.MemoryUsedPct -ge $Thresholds.MemoryWarn) { Add-Finding $findings 'WARN' 'Memory' "系统内存占用 $($HostSnapshot.MemoryUsedPct)%。" 8 '关闭非必要任务，避免数据加载阶段拖慢 GPU。' }
    foreach ($disk in @($HostSnapshot.Disks)) {
        if ($disk.UsedPct -ge $Thresholds.DiskWarn) { Add-Finding $findings 'WARN' 'Disk' "$($disk.Drive) 磁盘占用 $($disk.UsedPct)%。" 6 '清理临时文件、模型缓存或日志，避免训练/推理落盘失败。' }
    }
    $unreachable = @($Network | Where-Object { -not $_.Reachable })
    if (@($unreachable).Count -gt 0) {
        Add-Finding $findings 'WARN' 'Network' "网络探测失败：$(@($unreachable).Target -join ', ')。" 6 '检查 DNS、代理、防火墙或外网访问策略。'
    } elseif (@($Network).Count -gt 0) {
        Add-Finding $findings 'PASS' 'Network' '网络连通性正常。' 0
    }
    $badEvents = @($Events | Where-Object { $_.Level -match 'Error|Critical|错误|严重' })
    if (@($badEvents).Count -gt 0) { Add-Finding $findings 'WARN' 'DriverEvents' "过去 24 小时发现 $(@($badEvents).Count) 条显示/GPU 相关错误事件。" 12 '建议查看事件日志详情，重点关注驱动重置、TDR、硬件错误。' }
    $penalty = (@($findings) | Measure-Object -Property Penalty -Sum).Sum
    if ($null -eq $penalty) { $penalty = 0 }
    $score = [Math]::Max(0, 100 - [int]$penalty)
    $level = if ($score -ge 90) { 'A / Excellent' } elseif ($score -ge 75) { 'B / Good' } elseif ($score -ge 60) { 'C / Attention' } else { 'D / Risk' }
    $risk = if (@($findings | Where-Object Status -eq 'FAIL').Count -gt 0) { 'HIGH' } elseif (@($findings | Where-Object Status -eq 'WARN').Count -gt 0) { 'MEDIUM' } else { 'LOW' }
    [pscustomobject]@{ Score = $score; Level = $level; Risk = $risk; Findings = @($findings) }
}
