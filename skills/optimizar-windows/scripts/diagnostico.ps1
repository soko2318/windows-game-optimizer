<# Diagnostico de solo lectura para Windows 10 y 11. No envia nada fuera del equipo. #>
[CmdletBinding()]
param([ValidateRange(2, 30)][int]$Segundos = 5, [string]$Raiz = 'HKCU:\Software')
. (Join-Path $PSScriptRoot 'comun.ps1')
$ErrorActionPreference = 'SilentlyContinue'
function Titulo($t) { "`n== $t" }

Titulo 'Sistema'
$os = Get-CimInstance Win32_OperatingSystem
$cpu = Get-CimInstance Win32_Processor | Select-Object -First 1
$bios = Get-CimInstance Win32_BIOS
"$($os.Caption) compilacion $($os.BuildNumber)"
"CPU: $($cpu.Name) ($($cpu.NumberOfCores) nucleos / $($cpu.NumberOfLogicalProcessors) hilos)"
"BIOS: $($bios.SMBIOSBIOSVersion) ($($bios.ReleaseDate.ToString('yyyy-MM-dd')))"
Get-CimInstance Win32_VideoController | ForEach-Object { "GPU: $($_.Name) | driver $($_.DriverVersion) ($($_.DriverDate.ToString('yyyy-MM-dd'))) | $($_.CurrentRefreshRate) Hz" }

Titulo 'Memoria'
"Total $([math]::Round($os.TotalVisibleMemorySize/1MB,1)) GB, libre $([math]::Round($os.FreePhysicalMemory/1MB,1)) GB"
Get-CimInstance Win32_PhysicalMemory | ForEach-Object { "Modulo $($_.DeviceLocator): $($_.Capacity/1GB) GB a $($_.ConfiguredClockSpeed) MT/s" }
Get-CimInstance Win32_PageFileUsage | ForEach-Object { "Paginacion $($_.Name): $($_.AllocatedBaseSize) MB, pico $($_.PeakUsage) MB" }

Titulo 'Discos'
Get-PhysicalDisk | ForEach-Object { "$($_.FriendlyName): $($_.MediaType), $($_.HealthStatus)" }
Get-CimInstance Win32_LogicalDisk -Filter 'DriveType=3' | ForEach-Object { "$($_.DeviceID) $([math]::Round($_.FreeSpace/1GB)) GB libres de $([math]::Round($_.Size/1GB))" }

Titulo 'Energia y seguridad'
powercfg /getactivescheme
Get-CimInstance Win32_Battery | ForEach-Object { "Bateria: $($_.EstimatedChargeRemaining) %, estado $($_.BatteryStatus) (2 = enchufado)" }
$dg = Get-CimInstance -Namespace root\Microsoft\Windows\DeviceGuard -ClassName Win32_DeviceGuard
if ($dg) { "VBS en marcha: $($dg.VirtualizationBasedSecurityStatus -eq 2) | integridad de memoria: $($dg.SecurityServicesRunning -contains 2)" }

Titulo "CPU durante $Segundos s (100 % = un hilo completo)"
$a = @{}
Get-Process | Where-Object Id -ne 0 | ForEach-Object { $a[$_.Id] = $_.TotalProcessorTime.TotalSeconds }
$r = [Diagnostics.Stopwatch]::StartNew(); Start-Sleep $Segundos; $t = $r.Elapsed.TotalSeconds
Get-Process | Where-Object { $a.ContainsKey($_.Id) } | ForEach-Object {
    [pscustomobject]@{ N = $_.ProcessName; P = [math]::Round(($_.TotalProcessorTime.TotalSeconds - $a[$_.Id]) / $t * 100) }
} | Sort-Object P -Descending | Select-Object -First 8 | ForEach-Object { "$($_.P) %  $($_.N)" }
$k = (Get-CimInstance Win32_Process -Filter 'ProcessId=4').KernelModeTime / 1e7
"System desde el arranque: $([math]::Round($k/((Get-Date)-$os.LastBootUpTime).TotalSeconds*100)) % de un hilo (sostenido >20 % = revisar drivers)"

$smi = Get-Command nvidia-smi | Select-Object -First 1
if ($smi) {
    Titulo 'GPU NVIDIA ahora'
    & $smi.Source --query-gpu=name,pstate,utilization.gpu,power.draw,temperature.gpu --format=csv,noheader
    'P0 de forma sostenida con 0 % de uso y sin juegos = la GPU no descansa: revisar modo de energia y driver.'
}

Titulo 'RAM por programa (memoria privada)'
Get-Process | Group-Object ProcessName | ForEach-Object { [pscustomobject]@{ N = $_.Name; C = $_.Count; M = [int](($_.Group | Measure-Object PrivateMemorySize64 -Sum).Sum / 1MB) } } |
    Sort-Object M -Descending | Select-Object -First 12 | ForEach-Object { "$($_.M) MB  $($_.N) (x$($_.C))" }

Titulo 'Inicio de este usuario'
Get-Inicio $Raiz | Sort-Object Activo -Descending | ForEach-Object { "$(if($_.Activo){'ACTIVO     '}else{'desactivado'})  $($_.Nombre)  [$($_.Tipo)]" }

Titulo 'Estabilidad (14 dias)'
$ev = @(Get-WinEvent -FilterHashtable @{ LogName = 'System'; Level = 1, 2, 3; StartTime = (Get-Date).AddDays(-14) } |
    Where-Object { $_.ProviderName -match 'nvlddmkm|amdkmdag|amdwddmg|igfx|WHEA|^disk$|Kernel-Power|^Display$' } | Group-Object { "$($_.ProviderName) $($_.Id)" })
if ($ev.Count) { $ev | ForEach-Object { "$($_.Count) x $($_.Name)" } } else { 'Sin errores de GPU, disco, hardware o apagado.' }
Get-ChildItem "$env:SystemRoot\LiveKernelReports\WATCHDOG" -Filter *.dmp | Select-Object -Last 5 | ForEach-Object { "Cuelgue de GPU: $($_.LastWriteTime.ToString('yyyy-MM-dd HH:mm'))" }
