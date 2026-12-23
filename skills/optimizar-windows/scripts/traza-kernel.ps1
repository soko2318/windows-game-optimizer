<# Graba unos segundos de actividad del kernel y dice que drivers gastan CPU dentro de System.
   Requiere administrador. No cambia ajustes y borra la grabacion al terminar. #>
[CmdletBinding()]
param([ValidateRange(2, 30)][int]$Segundos = 8)
$ErrorActionPreference = 'Stop'
$yo = [Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()
# Por identificador, no por nombre: el grupo se llama distinto en cada idioma.
if (-not $yo.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) { throw 'Abre PowerShell como administrador.' }
$tmp = Join-Path ([IO.Path]::GetTempPath()) "wgo-traza-$PID"
New-Item -ItemType Directory -Force $tmp | Out-Null
$sesion = 'NT Kernel Logger'
$mia = $false
try {
    # Si un uso anterior se corto a la fuerza, cierra su grabacion (solo si es de este script).
    if ((& logman query $sesion -ets | Out-String) -replace '\s' -match 'wgo-traza-\d+') { & logman stop $sesion -ets | Out-Null }
    $sal = & logman start $sesion -p 'Windows Kernel Trace' '(process,thread,img,profile)' -bs 256 -nb 64 256 -o "$tmp\k.etl" -ets
    if ($LASTEXITCODE -ne 0) { throw "No se pudo grabar (otra herramienta puede estar usando la traza): $sal" }
    $mia = $true
    Start-Sleep $Segundos
    & logman stop $sesion -ets | Out-Null; $mia = $false
    & tracerpt "$tmp\k.etl" -o "$tmp\k.csv" -of CSV -summary "$tmp\s.txt" -y | Out-Null
    if (-not (Test-Path "$tmp\k.csv")) { throw 'No se pudo leer la grabacion.' }

    $img = @{}; $hilos = New-Object 'Collections.Generic.HashSet[uint32]'; $m = New-Object Collections.ArrayList
    function Hex($x) { [Convert]::ToUInt64($x.Trim().Substring(2), 16) }
    foreach ($l in [IO.File]::ReadLines("$tmp\k.csv")) {
        $c = $l.Split(','); if ($c.Count -lt 21) { continue }
        $n = $c[0].Trim(); $k = $c[1].Trim()
        if ($n -eq 'PerfInfo' -and $k -eq 'SampleProf') { [void]$m.Add(@((Hex $c[19]), [uint32]$c[20].Trim())) }
        elseif ($n -eq 'Image' -and $k -in 'DCStart', 'DCEnd', 'Load') {
            $b = Hex $c[19]
            if ($b -gt [uint64][long]::MaxValue) { $img[$b] = @((Hex $c[20]), $c[-1].Trim().Trim('"').Split('\')[-1]) }
        }
        elseif ($n -eq 'Thread' -and $k -in 'DCStart', 'Start' -and (Hex $c[19]) -eq 4) { [void]$hilos.Add([uint32](Hex $c[20])) }
    }
    if (-not $m.Count) { 'SIN MUESTRAS: este equipo no permite medir asi (habitual en maquinas virtuales). No significa que System este libre.'; return }
    $bases = [uint64[]]@($img.Keys); [Array]::Sort($bases)
    $cuenta = @{}; $total = 0
    foreach ($x in $m) {
        if ($x[1] -eq 0 -or -not $hilos.Contains($x[1])) { continue }
        $total++
        $i = [Array]::BinarySearch($bases, $x[0]); if ($i -lt 0) { $i = -bnot $i; $i-- }
        $mod = 'desconocido'
        if ($i -ge 0 -and $x[0] - $bases[$i] -lt $img[$bases[$i]][0]) { $mod = $img[$bases[$i]][1] }
        $cuenta[$mod]++
    }
    "Muestras de CPU en System: $total en $Segundos s (grabadas: $($m.Count), modulos: $($img.Count), hilos de System: $($hilos.Count))"
    if ($total) { $cuenta.GetEnumerator() | Sort-Object Value -Descending | Select-Object -First 10 | ForEach-Object { "$([math]::Round($_.Value/$total*100)) %  $($_.Key)" } }
    'ntoskrnl.exe es el propio Windows y suele trabajar por encargo de otro driver de la lista.'
}
finally {
    if ($mia) { & logman stop $sesion -ets | Out-Null }
    Remove-Item $tmp -Recurse -Force -ErrorAction SilentlyContinue
}
