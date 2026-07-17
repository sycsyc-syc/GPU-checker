# GPU Health Check Pro

一个面向演示和交付的 Windows GPU 健康检查小项目。它不是单个脚本，而是按“配置 + 模块 + 文档 + 输出报告”的方式组织，方便你向老板展示工程化程度。

## 项目结构

```text
GPU-check/
├─ gpu-health-check.ps1              # 入口脚本
├─ config/
│  └─ gpu-health.config.psd1         # 阈值、采样、报告路径配置
├─ src/
│  ├─ GpuHealth.Common.ps1           # 通用工具函数
│  ├─ GpuHealth.Collector.ps1        # GPU/系统/网络/事件采集
│  ├─ GpuHealth.Assessment.ps1       # 健康评分和风险判断
│  └─ GpuHealth.Render.ps1           # 终端 Dashboard 与报告导出
├─ docs/
│  ├─ DESIGN.md                      # 设计说明
│  └─ RUNBOOK.md                     # 运行与排障手册
├─ examples/
│  └─ run-examples.ps1               # 示例运行命令
└─ reports/
   └─ .gitkeep                       # 默认报告输出目录
```

## 快速开始

```powershell
cd D:\gpu-inspector-main\gpu-inspector-main\GPU-check
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\gpu-health-check.ps1
```

生成 JSON 和 HTML 报告：

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\gpu-health-check.ps1 -UseDefaultExport
```

自定义报告路径：

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\gpu-health-check.ps1 `
  -ExportJson .\reports\gpu-health-demo.json `
  -ExportHtml .\reports\gpu-health-demo.html
```

## 亮点

- 彩色终端 Dashboard：健康分、风险等级、GPU 遥测、系统资源、网络探测。
- GPU 专项采集：`nvidia-smi` 温度、利用率、显存、功耗、频率、P-State。
- 工程化拆分：采集、评估、渲染、公共函数独立模块，便于维护。
- 可配置阈值：温度、显存、GPU 利用率、系统内存、磁盘占用都在配置文件里。
- 可交付报告：支持 JSON 原始数据和 HTML 高层汇报页面。
- 可用于自动化：退出码 `0/1/2` 分别代表低风险、中风险、高风险。

## 退出码

| 退出码 | 含义 |
| --- | --- |
| 0 | LOW，健康状态良好 |
| 1 | MEDIUM，存在告警项 |
| 2 | HIGH，存在失败项或高风险项 |

## 注意

- NVIDIA 详细遥测依赖 `nvidia-smi`。没有 NVIDIA GPU 时仍会通过 WMI 展示基础显卡信息。
- 如果 PowerShell 执行策略阻止脚本，使用 `-ExecutionPolicy Bypass` 只对当前进程生效，不修改系统策略。
