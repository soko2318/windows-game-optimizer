<# Aplica cambios reversibles para el usuario actual. Guarda antes el valor original. No necesita administrador. #>
[CmdletBinding(SupportsShouldProcess)]
param(
    [string[]]$DesactivarInicio = @(),
    [string[]]$GpuIntegrada = @(),
    [string[]]$GpuDedicada = @(),
    [string]$Copia = (Join-Path $env:USERPROFILE '.windows-game-optimizer\estado-original.json'),
    [string]$Raiz = 'HKCU:\Software'
)
. (Join-Path $PSScriptRoot 'comun.ps1')
$protegidos = 'SecurityHealth|Defender|SecHealthUI|Vanguard|EasyAntiCheat|BattlEye|FACEIT'
$rutas = Get-Rutas $Raiz
$plan = @()

$inicio = @(Get-Inicio $Raiz)
foreach ($n in $DesactivarInicio) {
    if ($n -match $protegidos) { throw "'$n' es un componente de seguridad o antitrampas: no se toca." }
    $e = @($inicio | Where-Object { $_.Nombre -eq $n })
    if (-not $e.Count) { throw "No encuentro '$n' en el inicio de este usuario. Ejecuta diagnostico.ps1 para ver los nombres." }
    foreach ($x in $e) {
        if (-not $x.Activo) { "YA DESACTIVADO  $n"; continue }
        if ($x.Tipo -eq 'Run') { $plan += @{ Clave = $x.Clave; Nombre = $x.Valor; Tipo = 'Binary'; Nuevo = [byte[]](3, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0) } }
        else { $plan += @{ Clave = $x.Clave; Nombre = 'State'; Tipo = 'DWord'; Nuevo = 1 } }
    }
}
foreach ($g in @(@{ L = $GpuIntegrada; P = 1 }, @{ L = $GpuDedicada; P = 2 })) {
    foreach ($exe in $g.L) {
        if (-not (Test-Path -LiteralPath $exe -PathType Leaf)) { throw "No existe el programa: $exe" }
        $plan += @{ Clave = $rutas.Gpu; Nombre = (Resolve-Path -LiteralPath $exe).ProviderPath; Tipo = 'String'; Nuevo = "GpuPreference=$($g.P);" }
    }
}
if (-not $plan.Count) { 'Nada que cambiar.'; return }

# La copia conserva el primer valor visto: repetir el script no pisa el original.
$guardado = @()
if (Test-Path -LiteralPath $Copia) { $guardado = @(Get-Content -LiteralPath $Copia -Raw -Encoding UTF8 | ConvertFrom-Json | ForEach-Object { $_ }) }
foreach ($c in $plan) {
    if (-not ($guardado | Where-Object { $_.Clave -eq $c.Clave -and $_.Nombre -eq $c.Nombre })) {
        $v = Get-Valor $c.Clave $c.Nombre
        $guardado += [pscustomobject]@{ Clave = $c.Clave; Nombre = $c.Nombre; Tipo = $c.Tipo; Existia = ($null -ne $v); Original = $v }
    }
}
if ($PSCmdlet.ShouldProcess($Copia, 'Guardar valores originales')) {
    New-Item -ItemType Directory -Force -Path (Split-Path -Parent $Copia) | Out-Null
    ConvertTo-Json -InputObject @($guardado) -Depth 4 | Out-File -LiteralPath $Copia -Encoding utf8
}
$fallos = 0
foreach ($c in $plan) {
    $antes = ConvertTo-Texto (Get-Valor $c.Clave $c.Nombre)
    $nuevo = ConvertTo-Texto $c.Nuevo
    if ($PSCmdlet.ShouldProcess("$($c.Clave) :: $($c.Nombre)", "$antes -> $nuevo")) {
        if (-not (Test-Path -LiteralPath $c.Clave)) { New-Item -Path $c.Clave -Force | Out-Null }
        New-ItemProperty -LiteralPath $c.Clave -Name $c.Nombre -Value $c.Nuevo -PropertyType $c.Tipo -Force | Out-Null
        if ((ConvertTo-Texto (Get-Valor $c.Clave $c.Nombre)) -eq $nuevo) { "OK     $($c.Nombre): $antes -> $nuevo" }
        else { $fallos++; "FALLO  $($c.Nombre)" }
    }
}
if ($fallos) { throw "$fallos cambios no se verificaron. Usa revertir.ps1." }
