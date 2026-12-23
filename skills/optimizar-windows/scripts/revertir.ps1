<# Devuelve cada valor a lo guardado por aplicar.ps1. #>
[CmdletBinding(SupportsShouldProcess)]
param(
    [string]$Copia = (Join-Path $env:USERPROFILE '.windows-game-optimizer\estado-original.json'),
    [string]$Raiz = 'HKCU:\Software'
)
. (Join-Path $PSScriptRoot 'comun.ps1')
if (-not (Test-Path -LiteralPath $Copia)) { 'No hay copia: nada que revertir.'; return }
$rutas = Get-Rutas $Raiz
$datos = @(Get-Content -LiteralPath $Copia -Raw -Encoding UTF8 | ConvertFrom-Json | ForEach-Object { $_ })
# Una copia alterada no debe poder escribir en otras claves.
foreach ($d in $datos) {
    $valida = $d.Clave -notmatch '\.\.' -and ($d.Clave -eq $rutas.Aprobado -or $d.Clave -eq $rutas.Gpu -or
        $d.Clave.StartsWith($rutas.Store + '\', [StringComparison]::OrdinalIgnoreCase))
    if (-not $valida) { throw "Clave no permitida en la copia: $($d.Clave)" }
}
$fallos = 0
foreach ($d in $datos) {
    if (-not $PSCmdlet.ShouldProcess("$($d.Clave) :: $($d.Nombre)", 'Restaurar')) { continue }
    if (-not $d.Existia) {
        if ($null -ne (Get-Valor $d.Clave $d.Nombre)) { Remove-ItemProperty -LiteralPath $d.Clave -Name $d.Nombre }
        $esperado = '<no existe>'
    }
    else {
        $v = switch ($d.Tipo) { 'Binary' { , [byte[]]$d.Original } 'DWord' { [int]$d.Original } default { [string]$d.Original } }
        if (-not (Test-Path -LiteralPath $d.Clave)) { New-Item -Path $d.Clave -Force | Out-Null }
        New-ItemProperty -LiteralPath $d.Clave -Name $d.Nombre -Value $v -PropertyType $d.Tipo -Force | Out-Null
        $esperado = ConvertTo-Texto $v
    }
    if ((ConvertTo-Texto (Get-Valor $d.Clave $d.Nombre)) -eq $esperado) { "OK     $($d.Nombre) = $esperado" }
    else { $fallos++; "FALLO  $($d.Nombre)" }
}
if ($fallos) { throw "$fallos valores no se restauraron. La copia se conserva." }
if ($PSCmdlet.ShouldProcess($Copia, 'Archivar copia')) {
    Move-Item -LiteralPath $Copia -Destination ($Copia -replace '\.json$', "-revertido-$(Get-Date -Format yyyyMMdd-HHmmssfff).json")
    'Revertido. Reinicia para que tenga efecto.'
}
