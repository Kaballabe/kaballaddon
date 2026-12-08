# Publicar una versión de Kaballaddon

La versión que reparte la hermandad es la del **núcleo** (`K.VERSION`): `Kaballaddon-X.Y.Z.zip`. Cada módulo tiene además la suya, que sube quien lo cambia en su PR. Al publicar solo se sube la del núcleo y se resume lo que trae.

## Pasos

1. Actualiza `main` y crea la rama `publicar/X.Y.Z`.
   - X.Y.Z: sube Z si solo hay arreglos, Y si hay algo nuevo.
2. Mira qué ha cambiado desde la última versión:
   ```
   git log --oneline $(git describe --tags --abbrev=0)..HEAD
   python3 tools/comprobar.py      # tabla de versiones de cada módulo
   ```
3. Sube la versión del núcleo en sus tres sitios:
   - `AddOns/Kaballaddon/Kaballaddon.toc` → `## Version: X.Y.Z`
   - `AddOns/Kaballaddon/Core.lua` → `K.VERSION = "X.Y.Z"`
   - `AddOns/Kaballaddon/Changelog.lua` → entrada nueva **arriba del todo**, con la fecha de hoy, una línea por módulo que cambia: `"Viene con Plan de Oficios 4.4.1: …"` / `"Comes with Profession Plan 4.4.1: …"` (más lo que cambie del propio núcleo).
4. Actualiza `instalador/LEEME.txt` (español e inglés): la versión del título y la de cada módulo en la lista, y lo que haga falta explicar.
5. `python3 tools/comprobar.py` → **Todo bien** y sin AVISOS del LEEME.
6. Commit `Publicar Kaballaddon X.Y.Z`, push y PR. Espera la aprobación y haz *Squash and merge*.
7. Crea la **Release** sobre `main` (esto crea también la etiqueta `vX.Y.Z`; no hace falta subir etiquetas con `git push`, que en algunas sesiones de Claude no está permitido):
   ```
   gh release create vX.Y.Z --target main --title "Kaballaddon X.Y.Z" --notes "Preparando el zip…"
   ```
   O en la web: *Releases* → *Draft a new release* → *Choose a tag* → escribe `vX.Y.Z` → *Create new tag on publish* (rama `main`) → *Publish release*.
8. GitHub (*Actions* → *Publicar versión*) comprueba que la etiqueta coincide con `K.VERSION`, hace `Kaballaddon-X.Y.Z.zip`, lo adjunta a la Release y le pone las novedades del núcleo en español e inglés. Tarda un par de minutos.

Si la versión estaba mal: borra la Release y su etiqueta (`gh release delete vX.Y.Z --cleanup-tag --yes`), arréglalo y vuelve al paso 7.

## Hacer el zip a mano

`python3 tools/empaquetar.py` deja `dist/Kaballaddon-X.Y.Z.zip` (instalador en la raíz + carpeta `AddOns`). `python3 tools/empaquetar.py --notas` imprime el texto de la Release.
