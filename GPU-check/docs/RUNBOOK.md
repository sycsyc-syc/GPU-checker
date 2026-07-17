# 运行与排障手册

## 常用运行命令

基础运行：

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\gpu-health-check.ps1
```

安静模式，只生成报告：

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\gpu-health-check.ps1 -Quiet -UseDefaultExport
```

自定义采样和 Ping 目标：

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\gpu-health-check.ps1 `
  -SampleSeconds 5 `
  -PingTarget 8.8.8.8,1.1.1.1,114.114.114.114
```

## 配置阈值

编辑：

```text
config/gpu-health.config.psd1
```

可调整：

- `GpuTempWarn`：GPU 温度告警阈值。
- `GpuTempCritical`：GPU 温度危险阈值。
- `GpuUtilWarn`：GPU 利用率高负载阈值。
- `MemoryWarn`：显存和系统内存告警阈值。
- `DiskWarn`：磁盘占用告警阈值。

## 常见问题

### 1. 无法运行脚本

现象：

```text
cannot be loaded because running scripts is disabled
```

处理：

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\gpu-health-check.ps1
```

### 2. 没有 GPU 温度和显存信息

原因通常是：

- 不是 NVIDIA GPU。
- NVIDIA 驱动未安装完整。
- `nvidia-smi.exe` 不在 PATH 或默认安装目录。

脚本仍会使用 WMI 输出基础显卡清单。

### 3. 返回码不是 0

这是设计行为：

- `0`：低风险。
- `1`：中风险，有告警。
- `2`：高风险，有失败项。

如果只是人工演示，可以重点看终端 Dashboard 和 HTML 报告。
