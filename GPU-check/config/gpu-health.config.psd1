@{
    ProjectName = 'GPU Health Check Pro'
    Version = '2.0.0'
    PingTargets = @('8.8.8.8', '1.1.1.1')
    SampleSeconds = 2
    Thresholds = @{
        GpuTempWarn = 80
        GpuTempCritical = 90
        GpuUtilWarn = 90
        MemoryWarn = 90
        DiskWarn = 85
    }
    Report = @{
        DefaultJsonPath = '.\reports\gpu-health-latest.json'
        DefaultHtmlPath = '.\reports\gpu-health-latest.html'
    }
}
