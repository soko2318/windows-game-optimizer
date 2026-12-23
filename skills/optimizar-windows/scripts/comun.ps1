# Funciones compartidas. Solo se toca HKCU (el usuario actual).
$ErrorActionPreference = 'Stop'
function Get-Rutas([string]$Raiz) {
    @{
        Run      = "$Raiz\Microsoft\Windows\CurrentVersion\Run"
        Aprobado = "$Raiz\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run"
        Store    = "$Raiz\Classes\Local Settings\Software\Microsoft\Windows\CurrentVersion\AppModel\SystemAppData"
        Gpu      = "$Raiz\Microsoft\DirectX\UserGpuPreferences"
    }
}
function Get-Valor([string]$Clave, [string]$Nombre) {
    if (Test-Path -LiteralPath $Clave) {
        $v = (Get-Item -LiteralPath $Clave).GetValue($Nombre, $null)
        if ($v -is [byte[]]) { return , $v }
        return $v
    }
}
function ConvertTo-Texto($v) { if ($null -eq $v) { '<no existe>' } else { @($v) -join ',' } }
# Programas de inicio del usuario: clave Run clasica y apps de la Store.
function Get-Inicio([string]$Raiz) {
    $r = Get-Rutas $Raiz
    if (Test-Path -LiteralPath $r.Run) {
        foreach ($n in (Get-Item -LiteralPath $r.Run).Property) {
            $b = Get-Valor $r.Aprobado $n
            # Primer byte impar = desactivado (igual que el Administrador de tareas).
            $activo = ($null -eq $b) -or (($b[0] -band 1) -eq 0)
            [pscustomobject]@{ Nombre = $n; Activo = $activo; Tipo = 'Run'; Clave = $r.Aprobado; Valor = $n }
        }
    }
    if (Test-Path -LiteralPath $r.Store) {
        foreach ($p in Get-ChildItem -LiteralPath $r.Store) {
            foreach ($t in Get-ChildItem -LiteralPath $p.PSPath -ErrorAction SilentlyContinue) {
                $e = $t.GetValue('State', $null)
                if ($null -ne $e -and $t.GetValueKind('State') -eq 'DWord') {
                    $familia = ($p.PSChildName -split '_')[0]
                    [pscustomobject]@{ Nombre = ($familia -split '\.')[-1]; Activo = ($e -in 2, 4); Tipo = 'Store'
                        Clave = "$($r.Store)\$($p.PSChildName)\$($t.PSChildName)"; Valor = 'State' }
                }
            }
        }
    }
}
