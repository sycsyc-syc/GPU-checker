Set-StrictMode -Version Latest

function Get-NvidiaSmiPath {
    $command = Get-Command nvidia-smi.exe -ErrorAction SilentlyContinue
    if ($command) { return $command.Source }
    $candidates = @(
        "$env:ProgramFiles\NVIDIA Corporation\NVSMI\nvidia-smi.exe",
        "${env:ProgramFiles(x86)}\NVIDIA Corporation\NVSMI\nvidia-smi.exe"
    ) | Where-Object { $_ -and (Test-Path $_) }
    if (@($candidates).Count -gt 0) { return @($candidates)[0] }
    return $null
}

function Get-NvidiaGpuTelemetry {
    param([string]$NvidiaSmi, [int]$Samples = 1)
    if (-not $NvidiaSmi) { return @() }

    $query = 'index,name,driver_version,pstate,temperature.gpu,utilization.gpu,memory.total,memory.used,power.draw,power.limit,clocks.gr,clocks.mem'
    $latestByIndex = @{}
    for ($sample = 1; $sample -le [Math]::Max(1, $Samples); $sample++) {
        $rows = Invoke-Safe { & $NvidiaSmi --query-gpu=$query --format=csv,noheader,nounits 2>$null } @()
        foreach ($line in @($rows)) {
            if ([string]::IsNullOrWhiteSpace($line)) { continue }
            $parts = $line -split '\s*,\s*'
            if (@($parts).Count -lt 12) { continue }
            $totalMem = ConvertTo-Number $parts[6]
            $usedMem = ConvertTo-Number $parts[7]
            $powerDraw = ConvertTo-Number $parts[8]
            $powerLimit = ConvertTo-Number $parts[9]
            $latestByIndex[$parts[0]] = [pscustomobject]@{
                Index = ConvertTo-Number $parts[0]
                Name = $parts[1]
                DriverVersion = $parts[2]
                PerformanceState = $parts[3]
                TemperatureC = ConvertTo-Number $parts[4]
                UtilizationPct = ConvertTo-Number $parts[5]
                MemoryTotalMiB = $totalMem
                MemoryUsedMiB = $usedMem
                MemoryPct = if ($totalMem -and $totalMem -gt 0) { [Math]::Round(($usedMem / $totalMem) * 100, 1) } else { $null }
                PowerDrawW = $powerDraw
                PowerLimitW = $powerLimit
                PowerPct = if ($powerDraw -and $powerLimit -and $powerLimit -gt 0) { [Math]::Round(($powerDraw / $powerLimit) * 100, 1) } else { $null }
                GraphicsClockMHz = ConvertTo-Number $parts[10]
                MemoryClockMHz = ConvertTo-Number $parts[11]
                Source = 'nvidia-smi'
            }
        }
        if ($sample -lt $Samples) { Start-Sleep -Milliseconds 500 }
    }
    return @($latestByIndex.GetEnumerator() | Sort-Object Name | ForEach-Object { $_.Value })
}

function Get-WmiGpuInventory {
    $controllers = Invoke-Safe { Get-CimInstance Win32_VideoController } @()
    foreach ($gpu in @($controllers)) {
        $mode = 'N/A'
        if ($gpu.CurrentHorizontalResolution -and $gpu.CurrentVerticalResolution) {
            $mode = "$($gpu.CurrentHorizontalResolution)x$($gpu.CurrentVerticalResolution)@$($gpu.CurrentRefreshRate)Hz"
        }
        [pscustomobject]@{
            Name = $gpu.Name
            DriverVersion = $gpu.DriverVersion
            AdapterRamGb = ConvertTo-Gb $gpu.AdapterRAM
            VideoProcessor = $gpu.VideoProcessor
            CurrentMode = $mode
            Status = $gpu.Status
            Source = 'WMI'
        }
    }
}

function Get-NvidiaProcesses {
    param([string]$NvidiaSmi)
    if (-not $NvidiaSmi) { return @() }
    $rows = Invoke-Safe { & $NvidiaSmi --query-compute-apps=pid,process_name,used_memory --format=csv,noheader,nounits 2>$null } @()
    $items = foreach ($line in @($rows)) {
        if ([string]::IsNullOrWhiteSpace($line)) { continue }
        $parts = $line -split '\s*,\s*'
        if (@($parts).Count -lt 3) { continue }
        $pidNumber = [int](ConvertTo-Number $parts[0])
        $process = Invoke-Safe { Get-Process -Id $pidNumber -ErrorAction Stop } $null
        [pscustomobject]@{
            Pid = $pidNumber
            Name = Split-Path $parts[1] -Leaf
            UsedMemoryMiB = ConvertTo-Number $parts[2]
            CpuSeconds = if ($process) { [Math]::Round($process.CPU, 1) } else { $null }
            StartTime = if ($process) { $process.StartTime } else { $null }
        }
    }
    return @($items | Sort-Object UsedMemoryMiB -Descending)
}

function Get-HostSnapshot {
    $os = Invoke-Safe { Get-CimInstance Win32_OperatingSystem } $null
    $cpu = Invoke-Safe { Get-CimInstance Win32_Processor | Select-Object -First 1 } $null
    $cpuLoad = Invoke-Safe { (Get-CimInstance Win32_Processor | Measure-Object -Property LoadPercentage -Average).Average } $null
    $logicalDisks = Invoke-Safe { Get-CimInstance Win32_LogicalDisk -Filter "DriveType=3" } @()
    $memoryTotalGb = if ($os) { [Math]::Round($os.TotalVisibleMemorySize / 1MB, 2) } else { $null }
    $memoryFreeGb = if ($os) { [Math]::Round($os.FreePhysicalMemory / 1MB, 2) } else { $null }
    $diskItems = foreach ($disk in @($logicalDisks)) {
        $sizeGb = ConvertTo-Gb $disk.Size
        $freeGb = ConvertTo-Gb $disk.FreeSpace
        [pscustomobject]@{
            Drive = $disk.DeviceID
            SizeGb = $sizeGb
            FreeGb = $freeGb
            UsedPct = if ($sizeGb -and $sizeGb -gt 0) { [Math]::Round((($sizeGb - $freeGb) / $sizeGb) * 100, 1) } else { $null }
        }
    }
    [pscustomobject]@{
        ComputerName = $env:COMPUTERNAME
        UserName = $env:USERNAME
        Timestamp = (Get-Date).ToString('yyyy-MM-dd HH:mm:ss zzz')
        OS = if ($os) { $os.Caption } else { 'Unknown' }
        UptimeHours = if ($os) { [Math]::Round(((Get-Date) - $os.LastBootUpTime).TotalHours, 1) } else { $null }
        CPU = if ($cpu) { $cpu.Name } else { 'Unknown' }
        CpuLoadPct = [Math]::Round((ConvertTo-Number $cpuLoad), 1)
        MemoryTotalGb = $memoryTotalGb
        MemoryUsedPct = if ($memoryTotalGb -and $memoryTotalGb -gt 0) { [Math]::Round((($memoryTotalGb - $memoryFreeGb) / $memoryTotalGb) * 100, 1) } else { $null }
        Disks = @($diskItems)
    }
}

function Test-NetworkLatency {
    param([string[]]$Targets)
    foreach ($target in @($Targets)) {
        $probe = Invoke-Safe { Test-Connection -ComputerName $target -Count 2 -ErrorAction Stop } @()
        [pscustomobject]@{
            Target = $target
            Reachable = @($probe).Count -gt 0
            AvgLatencyMs = if (@($probe).Count -gt 0) { [Math]::Round((@($probe) | Measure-Object -Property ResponseTime -Average).Average, 1) } else { $null }
        }
    }
}

function Get-EventHighlights {
    $since = (Get-Date).AddHours(-24)
    $providers = @('Display', 'nvlddmkm', 'NVIDIA OpenGL Driver')
    $events = Invoke-Safe {
        Get-WinEvent -FilterHashtable @{ LogName = 'System'; StartTime = $since } -ErrorAction Stop |
            Where-Object { $providers -contains $_.ProviderName -or $_.Message -match 'display|nvidia|gpu|driver' } |
            Select-Object -First 8 TimeCreated, ProviderName, Id, LevelDisplayName, Message
    } @()
    foreach ($event in @($events)) {
        [pscustomobject]@{
            Time = $event.TimeCreated
            Provider = $event.ProviderName
            Id = $event.Id
            Level = $event.LevelDisplayName
            Message = (($event.Message -replace '\s+', ' ').Trim())
        }
    }
}

function New-GpuHealthReport {
    param([hashtable]$Config)
    $nvidiaSmi = Get-NvidiaSmiPath
    $hostSnapshot = Get-HostSnapshot
    $gpuInventory = @(Get-WmiGpuInventory)
    $gpuTelemetry = @(Get-NvidiaGpuTelemetry -NvidiaSmi $nvidiaSmi -Samples $Config.SampleSeconds)
    $gpuProcesses = @(Get-NvidiaProcesses -NvidiaSmi $nvidiaSmi)
    $network = @(Test-NetworkLatency -Targets $Config.PingTargets)
    $events = @(Get-EventHighlights)
    $assessment = Get-HealthAssessment -NvidiaGpu $gpuTelemetry -WmiGpu $gpuInventory -HostSnapshot $hostSnapshot -Network $network -Events $events -Thresholds $Config.Thresholds
    [pscustomobject]@{
        SchemaVersion = '2.0'
        Tool = $Config.ProjectName
        Version = $Config.Version
        NvidiaSmiPath = $nvidiaSmi
        Host = $hostSnapshot
        GpuInventory = $gpuInventory
        GpuTelemetry = $gpuTelemetry
        GpuProcesses = $gpuProcesses
        Network = $network
        Events = $events
        Assessment = $assessment
    }
}
