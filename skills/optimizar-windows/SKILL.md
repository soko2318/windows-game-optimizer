---
name: optimizar-windows
description: Diagnostica y optimiza Windows 10 u 11 para juegos de forma segura y reversible. Usar cuando el usuario pida más FPS, quitar tirones, acelerar el PC, reducir programas de inicio, liberar RAM o VRAM, u optimizar Windows. Optimize Windows for gaming, more FPS, startup apps, slow PC.
---

# Optimizar Windows para juegos

Mide primero, cambia poco, verifica todo. Responde en el idioma del usuario.
Los scripts están en `${CLAUDE_SKILL_DIR}/scripts`.

## 1. Diagnóstico (solo lectura)

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File "${CLAUDE_SKILL_DIR}/scripts/diagnostico.ps1"
```

Busca la limitación real antes de proponer nada:

- **CPU del kernel**: si `System` supera ~20 % de un hilo de forma sostenida, suele haber un driver con problemas. Investígalo antes que cualquier ajuste: `traza-kernel.ps1` (administrador, solo lectura) dice qué driver lo gasta.
- **Cuelgues de GPU**: volcados WATCHDOG o errores `nvlddmkm`/`amdkmdag` apuntan al driver o al hardware.
- **GPU que no descansa**: P0 sostenido con 0 % de uso y sin juegos suma calor. Revisa el modo de energía global y el driver.
- **RAM**: poca memoria libre con el juego abierto, o un solo módulo (un solo canal).
- **Portátiles**: cargador, modo de rendimiento del fabricante y temperaturas bajo carga.

Medir en reposo no demuestra nada sobre el juego: dilo así.

## 2. Plan

Presenta una tabla corta con impacto, riesgo y si necesita administrador. No prometas FPS que no hayas medido.

No apliques mitos: quitar el archivo de paginación, desactivar SysMain por sistema, "limpiadores" de RAM, forzar la CPU al 100 % mínimo, ni ajustes de red o `bcdedit`.

## 3. Aplicar

Enseña al usuario los elementos exactos y prueba antes con `-WhatIf`:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -Command "& '${CLAUDE_SKILL_DIR}/scripts/aplicar.ps1' -DesactivarInicio 'Spotify','Steam' -GpuIntegrada 'C:\ruta\navegador.exe' -WhatIf"
```

- `-DesactivarInicio`: nombres tal como los muestra el diagnóstico. No desinstala nada.
- `-GpuIntegrada`: apps secundarias que no deben gastar VRAM. Solo en equipos con dos GPU.
- `-GpuDedicada`: juegos que deben usar la GPU potente.

El valor original se guarda en `%USERPROFILE%\.windows-game-optimizer\estado-original.json` antes de cambiar nada.

**Si Claude corre en la app de escritorio de Windows**, sus escrituras en HKCU pueden quedar en una copia privada de la app. Ejecuta `aplicar.ps1` y `revertir.ps1` en el terminal del usuario.

## 4. Verificar y revertir

`aplicar.ps1` relee cada valor y falla si no coincide. Para deshacer todo:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File "${CLAUDE_SKILL_DIR}/scripts/revertir.ps1"
```

Termina con lo cambiado, lo pendiente y cómo revertir.

## Límites

- Nunca desactives Defender, el firewall, Windows Update, Secure Boot, TPM ni los antitrampas.
- La integridad de memoria (HVCI) puede costar rendimiento, pero es una protección y algunos antitrampas la exigen. Explica el coste y deja la decisión al usuario.
- Pide aprobación explícita antes de desinstalar, borrar, descargar, instalar drivers o BIOS, o cerrar programas abiertos.
- No ejecutes scripts de "debloat" de internet ni recomiendes ISO modificadas.
- Si hace falta administrador, entrega el comando al usuario.
