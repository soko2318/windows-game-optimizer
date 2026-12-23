# Prueba el ciclo completo en una clave de registro propia y temporal.
$ErrorActionPreference = 'Stop'
$s = Join-Path $PSScriptRoot '..\skills\optimizar-windows\scripts'
$raiz = "HKCU:\Software\WGO-Test-$PID"
$tmp = Join-Path ([IO.Path]::GetTempPath()) "wgo-$PID"
$copia = Join-Path $tmp 'estado-original.json'
$p = @{ Raiz = $raiz; Copia = $copia }
$script:n = 0
function Comprobar($ok, $que) { if (-not $ok) { throw "FALLO: $que" }; $script:n++; "ok - $que" }
function Falla($b) { try { & $b | Out-Null; $false } catch { $true } }
try {
    foreach ($f in Get-ChildItem $s -Filter *.ps1) { $e = $null; [void][Management.Automation.Language.Parser]::ParseFile($f.FullName, [ref]$null, [ref]$e); Comprobar (-not $e) "sintaxis de $($f.Name)" }
    . (Join-Path $s 'comun.ps1')
    $r = Get-Rutas $raiz; $store = "$($r.Store)\Acme.Musica_abc\Tarea"; $exe = "$env:SystemRoot\System32\notepad.exe"
    foreach ($k in $r.Run, $r.Aprobado, $store) { New-Item $k -Force | Out-Null }
    foreach ($x in 'Uno', 'Dos', 'Riot Vanguard') { New-ItemProperty $r.Run -Name $x -Value 'x.exe' | Out-Null }
    $orig = [byte[]](2, 0, 0, 0, 9, 8, 7, 0, 0, 0, 0, 0)
    New-ItemProperty $r.Aprobado -Name 'Dos' -Value $orig -PropertyType Binary | Out-Null
    New-ItemProperty $store -Name State -Value 2 -PropertyType DWord | Out-Null

    & "$s\aplicar.ps1" @p -DesactivarInicio Uno, Dos, Musica -GpuIntegrada $exe -WhatIf | Out-Null
    Comprobar (-not (Test-Path $copia) -and (Get-Valor $store State) -eq 2) '-WhatIf no cambia nada'
    Comprobar (Falla { & "$s\aplicar.ps1" @p -DesactivarInicio 'Riot Vanguard' }) 'rechaza antitrampas'
    Comprobar (Falla { & "$s\aplicar.ps1" @p -DesactivarInicio 'NoExiste' }) 'rechaza nombres desconocidos'

    & "$s\aplicar.ps1" @p -DesactivarInicio Uno, Dos, Musica -GpuIntegrada $exe | Out-Null
    Comprobar (-not (Get-Inicio $raiz | Where-Object { $_.Activo -and $_.Nombre -ne 'Riot Vanguard' })) 'desactiva inicio clasico y de la Store'
    Comprobar ((Get-Valor $r.Gpu $exe) -eq 'GpuPreference=1;') 'asigna GPU integrada'
    & "$s\aplicar.ps1" @p -GpuDedicada $exe | Out-Null
    Comprobar ((Get-Valor $r.Gpu $exe) -eq 'GpuPreference=2;') 'segunda ejecucion cambia el valor'

    & "$s\revertir.ps1" @p | Out-Null
    Comprobar ($null -eq (Get-Valor $r.Gpu $exe) -and $null -eq (Get-Valor $r.Aprobado 'Uno')) 'revertir elimina lo que no existia'
    Comprobar (((Get-Valor $r.Aprobado 'Dos') -join ',') -eq ($orig -join ',') -and (Get-Valor $store State) -eq 2) 'revertir restaura los originales'

    '[{"Clave":"HKCU:\\Software\\Otra","Nombre":"x","Tipo":"String","Existia":true,"Original":"y"}]' | Out-File $copia -Encoding utf8
    Comprobar ((Falla { & "$s\revertir.ps1" @p }) -and -not (Test-Path 'HKCU:\Software\Otra')) 'rechaza copias con claves ajenas'
    $d = & "$s\diagnostico.ps1" -Segundos 2 -Raiz $raiz | Out-String
    Comprobar ($d -match '== Sistema' -and $d -match 'Musica' -and $d -match '== Estabilidad') 'el diagnostico termina'
    if (([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
        $k = & "$s\traza-kernel.ps1" -Segundos 3 | Out-String
        $k
        if ($k -match 'SIN MUESTRAS') { 'omitida - este equipo no ofrece muestras de CPU' }
        else { Comprobar ($k -match '%  ntoskrnl') 'la traza identifica modulos del kernel' }
    } else { 'omitida - la traza necesita administrador' }
    "$script:n comprobaciones correctas"
}
finally {
    Remove-Item $raiz -Recurse -Force -ErrorAction SilentlyContinue
    Remove-Item $tmp -Recurse -Force -ErrorAction SilentlyContinue
}
