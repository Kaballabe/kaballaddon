# Instrucciones para Claude: Kaballaddon

Este repositorio es **Kaballaddon**, el addon de la hermandad **Kaballabe** en **WoW Forever** (cliente clásico, `## Interface: 16001`, juego 1.60.x). Lo mejoran varios compañeros de la hermandad, cada uno con su propio Claude. Casi nadie es programador: explica en español sencillo lo que haces y por qué, sin jerga de Git si no hace falta.

## Antes de tocar nada

1. `git pull` en `main` y crea una rama nueva: `nombre/lo-que-haces` (ej. `tinkie/encargos-filtro-profesion`). **Nunca trabajes ni empujes directamente a `main`**: está protegida y todo entra por *pull request* que tiene que pasar la comprobación automática `comprobar`. No hace falta que nadie la apruebe: quien la hace la junta cuando está en verde.
2. Mira las incidencias abiertas (`gh api repos/Kaballabe/kaballaddon/issues --jq '.[] | {number,title}'`) y las propuestas abiertas (`gh api repos/Kaballabe/kaballaddon/pulls --jq '.[] | {number,title}'`) por si alguien ya está con lo mismo o toca los mismos archivos. Si lo que vas a hacer tiene incidencia, asígnatela a quien te lo pide.
3. Lee `docs/arquitectura.md` (cómo se conectan el núcleo y los módulos) y el código del módulo que vas a cambiar.

## Cómo está organizado

```
AddOns/                     lo que se copia a Interface\AddOns (una carpeta = un addon del juego)
  Kaballaddon/              núcleo: ventana /kb, módulos, red, versiones, novedades, tutorial
  Kaballaddon_Oficios/      Plan de Oficios
  Kaballaddon_Encargos/     Plan de Encargos (tablón guardado en el calendario de hermandad)
  PlanDeMisiones/           Plan de Misiones (necesita Questie)
  PlanDeMazmorra/           Plan de Mazmorra (necesita PlanDeMisiones)
  PlanDeEquipo/             Plan de Equipo (necesita PlanDeMisiones)
  PlanDeOficios/            solo migra datos de Plan de Oficios 3.x (no tocar)
instalador/                 Instalar.bat, Desinstalar.bat, Reiniciar-Questie.bat, sus .ps1 y LEEME.txt
tools/comprobar.py          comprobaciones (ejecútalo siempre antes de proponer cambios)
tools/empaquetar.py         hace Kaballaddon-X.Y.Z.zip con el instalador
docs/                       arquitectura y cómo publicar una versión
```

## Reglas del código

- **Lua 5.1** (la del juego): nada de `goto`, `//`, operadores de bits `& | ~`, `<const>`, `utf8.*`. Comprueba la sintaxis con `python3 tools/comprobar.py`.
- **API de WoW Forever** (clásico): no supongas que existe una función de retail. Si dudas, protégela (`if C_X and C_X.Func then`) y usa `K.Safe(...)` para que un error no pare el resto.
- **Funciones protegidas**: crear o apuntarse a eventos del calendario, `SendMail`, `SetTradeMoney`, etc., solo desde un clic del jugador (botón u orden de chat), nunca solas por un temporizador o evento.
- **Textos en dos idiomas** (español e inglés): usa el sistema de idioma que ya tiene el módulo (`Locale.lua` / `Locales.lua`, con `L(...)`); en el núcleo y en Oficios/Encargos el texto español es la clave y la traducción va en la tabla `EN`. El idioma sigue a `/kb idioma`. Las novedades llevan los dos idiomas.
- **Ventanas**: toda ventana nueva se registra con `K.RegisterWindow(frame)` o `K.RegisterWindowName("NombreGlobal")` para que no se pisen (al abrir una se cierran las demás). Todas con el mismo aspecto: `K.Panel` (o, si usas una plantilla del juego, `K.SkinFrame(frame)` justo al crearla). Las ventanas de bienvenida van por `K.Intro(prioridad, fn)`, nunca se abren solas al entrar.
- **Botones del minimapa**: si añades uno, que busque hueco y no tape a los demás (mira `MinimapButton` en PlanDeMisiones).
- **Datos guardados**: cada módulo tiene sus `SavedVariables` en el .toc. Nunca cambies el nombre de una tabla guardada ni borres campos sin migrar los datos viejos: los compañeros perderían sus nodos, precios o encargos.
- **Red**: los mensajes entre jugadores van por `Kaballaddon.Comm` (prefijo `Kaballaddon`). No crees prefijos nuevos. Piensa en compañeros con versiones antiguas: un mensaje nuevo no debe romper a quien no lo entiende.
- Si añades un archivo `.lua`, añádelo al `.toc` de su carpeta. Si añades una carpeta (módulo nuevo), añádela también a `MODULES` en `tools/comprobar.py`, a `$folders` del desinstalador y al LEEME, y regístrala en el núcleo (`K.RegisterModule`, `K.TITLES`).
- No metas zips, capturas ni datos de la carpeta `WTF` en el repositorio.
- No cambies los scripts del instalador sin probarlos en Windows. Deben seguir con CRLF y los `.ps1` en UTF-8 con BOM.

## Versiones y novedades (obligatorio en cada cambio)

Cada módulo lleva su versión `X.Y.Z` en **tres sitios que deben coincidir** (el comprobador falla si no):

| Carpeta | `.toc` `## Version` | Constante en el código | Novedades (`changelog`) |
|---|---|---|---|
| Kaballaddon | Kaballaddon.toc | `K.VERSION` en Core.lua | Changelog.lua |
| Kaballaddon_Oficios | Kaballaddon_Oficios.toc | `ns.VERSION` en Core.lua | Module.lua |
| Kaballaddon_Encargos | Kaballaddon_Encargos.toc | `ns.VERSION` en Core.lua | Module.lua |
| PlanDeMisiones | PlanDeMisiones.toc | `ns.VERSION` en Core.lua | Kaballaddon.lua |
| PlanDeMazmorra | PlanDeMazmorra.toc | `ns.DUNGEON_VERSION` en Mazmorra.lua | Kaballaddon.lua |
| PlanDeEquipo | PlanDeEquipo.toc | `ns.EQUIPO_VERSION` en Equipo.lua | Kaballaddon.lua |

- Z (arreglo) para errores, Y (mejora) para cosas nuevas, X solo para cambios enormes.
- La entrada nueva va **arriba del todo** del `changelog`: `{ v = "X.Y.Z", d = "AAAA-MM-DD", items = { { "N"|"M"|"A", "texto en español", "text in English" }, ... } }`. N = nuevo, M = mejora, A = arreglo. Escrito para jugadores, no para programadores: salen en el juego en la ventana de Novedades.
- En tu propuesta sube **solo la versión del módulo que cambias**. La versión del **núcleo** (`K.VERSION`, su "Viene con…" y el LEEME) se sube al **publicar** (ver `docs/publicar-version.md`), para que dos propuestas a la vez no choquen.
- Si cambias el propio núcleo (`AddOns/Kaballaddon`), sí subes su versión en tu propuesta.

## Antes de proponer el cambio

1. `python3 tools/comprobar.py` → tiene que decir **Todo bien** (los AVISOS no bloquean, pero léelos).
2. Si puedes, prueba en el juego. Para instalar lo de tu rama: `python3 tools/empaquetar.py` y copia las carpetas de `dist/Kaballaddon-X.Y.Z.zip` → `AddOns\` a `World of Warcraft\_forever_\Interface\AddOns` (cerrando el juego antes; `/reload` no ve archivos nuevos). Nunca toques la carpeta `WTF`.
3. `git commit` con un mensaje claro en español, `git push -u origin tu-rama` y abre la PR (comando abajo) rellenando la plantilla de `.github/pull_request_template.md` (qué cambia para el jugador, módulos y versiones, cómo probarlo).
4. GitHub comprueba solo la propuesta y deja un **zip de prueba** (pestaña *Checks* → *Comprobar* → *Artifacts*) para probarla en el juego.
5. **No hace falta aprobación de nadie.** Cuando `comprobar` esté en verde, júntala tú mismo (ver abajo) si quien te lo pide está de acuerdo. Si el cambio es grande o arriesgado (datos guardados, red, instalador), propón antes que otro compañero lo pruebe con el zip de prueba.

**En las sesiones de Claude en la nube, `gh pr create`, `gh pr merge`, `gh pr view` y `gh release` no funcionan** (usan GraphQL, que está bloqueado). Usa la API REST:

```
gh api repos/Kaballabe/kaballaddon/pulls -f title='…' -f head='tu-rama' -f base=main -f body='…'   # abrir PR
gh api repos/Kaballabe/kaballaddon/pulls/N                                                         # ver PR
gh api repos/Kaballabe/kaballaddon/pulls/N/files --jq '.[].filename'                               # archivos
gh api repos/Kaballabe/kaballaddon/commits/RAMA/check-runs --jq '.check_runs[] | {name,status,conclusion}'
gh api -X PUT repos/Kaballabe/kaballaddon/pulls/N/merge -f merge_method=squash                     # juntar
```

Borrar ramas o subir etiquetas tampoco se puede desde Claude: deja la rama tal cual después de juntarla (GitHub la borra sola si está activado *Settings → Automatically delete head branches*; si no, se borra con el botón *Delete branch* de la PR).

## Revisar la propuesta de otro

Si te piden revisar una PR (`gh api repos/Kaballabe/kaballaddon/pulls/N` y `git fetch origin pull/N/head:pr-N && git diff main...pr-N`): comprueba que hace lo que dice, que no rompe datos guardados ni a compañeros con versiones viejas, que respeta las reglas de arriba y que el comprobador pasa. Explica al jugador lo que has visto y si recomiendas juntarla. Si quiere dejar su visto bueno o pedir cambios: `gh api repos/Kaballabe/kaballaddon/pulls/N/reviews -f event=APPROVE` (o `REQUEST_CHANGES` con `-f body='…'`), solo si te lo pide.

## Publicar una versión

Solo cuando lo pida alguien con permiso de mantenimiento. Pasos en `docs/publicar-version.md`. Resumen: rama `publicar/X.Y.Z` → subir `K.VERSION` + novedad "Viene con…" + LEEME → PR juntada → una persona crea la Release `vX.Y.Z` sobre `main` en la web (*Releases* → *Draft a new release*; desde las sesiones de Claude en la nube no se pueden crear Releases ni subir etiquetas) → GitHub adjunta el zip y las novedades a la *Release* solo.
