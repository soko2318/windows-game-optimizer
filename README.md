# windows-game-optimizer

Plugin de Claude Code que diagnostica Windows 10 y 11 y lo optimiza para juegos con cambios **seguros, verificados y reversibles**.

*Claude Code plugin that diagnoses Windows 10/11 and tunes it for gaming with safe, verified, reversible changes.*

## Instalar

En Claude Code:

```text
/plugin marketplace add soko2318/windows-game-optimizer
/plugin install windows-game-optimizer@windows-game-optimizer
```

## Usar

Pide «optimiza mi Windows para juegos» o escribe `/windows-game-optimizer:optimizar-windows`.

1. **Diagnostica** sin cambiar nada: CPU, RAM, GPU, discos, inicio, energía y cuelgues.
2. **Propone** un plan según impacto y riesgo.
3. **Aplica** lo que apruebes y guarda antes los valores originales.
4. **Verifica** cada cambio y permite revertirlo.

## Qué cambia

| Acción | Dónde | ¿Administrador? |
|---|---|---|
| Quitar programas del inicio (no los desinstala) | HKCU | No |
| Elegir GPU integrada o dedicada por programa | HKCU | No |

No desactiva Defender, el firewall, Windows Update, Secure Boot, TPM ni antitrampas. No promete una cantidad de FPS: depende de tu equipo y del juego.

## Si «System» gasta CPU

`traza-kernel.ps1` graba unos segundos y muestra qué drivers consumen CPU. Necesita administrador, no cambia ajustes y borra la grabación al terminar.

## Revertir

Los originales se guardan en `%USERPROFILE%\.windows-game-optimizer`. Pide «revierte la optimización» o ejecuta `skills/optimizar-windows/scripts/revertir.ps1`.

## Desarrollo

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File tests\probar.ps1
```

Las pruebas usan una clave de registro temporal, no tu configuración.

## Licencia

[MIT](LICENSE)
