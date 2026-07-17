Set-StrictMode -Version Latest

function Invoke-Safe {
    param([scriptblock]$ScriptBlock, [object]$Fallback = $null)
    try { & $ScriptBlock } catch { $Fallback }
}

function ConvertTo-Number {
    param([object]$Value)
    if ($null -eq $Value) { return $null }
    $number = 0.0
    if ([double]::TryParse(($Value -as [string]), [ref]$number)) { return $number }
    return $null
}

function ConvertTo-Gb {
    param([object]$Bytes)
    $number = ConvertTo-Number $Bytes
    if ($null -eq $number) { return $null }
    return [Math]::Round($number / 1GB, 2)
}

function Resolve-ReportPath {
    param([string]$Path, [string]$BasePath)
    if ([System.IO.Path]::IsPathRooted($Path)) { $fullPath = $Path }
    else { $fullPath = Join-Path $BasePath $Path }
    $directory = Split-Path -Parent $fullPath
    if ($directory -and -not (Test-Path $directory)) { New-Item -ItemType Directory -Force -Path $directory | Out-Null }
    return $fullPath
}

function Format-HealthBar {
    param([double]$Value, [double]$Max = 100, [int]$Width = 24)
    $safeValue = [Math]::Max(0, [Math]::Min($Value, $Max))
    $filled = [int][Math]::Round(($safeValue / $Max) * $Width)
    return ('█' * $filled) + ('░' * ($Width - $filled)) + (' {0,5:N1}%' -f $safeValue)
}
