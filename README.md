# Kaballaddon

El addon de la hermandad **Kaballabe** para **WoW Forever**: un solo addon con un módulo por apartado, novedades de cada versión y aviso cuando alguien de la hermandad tiene una versión más nueva.

| Módulo | Para qué sirve |
|---|---|
| **Kaballaddon** (núcleo) | Ventana `/kb` con una página por módulo, novedades, versiones de la hermandad, opciones y tutorial. Botón de la caballa en el minimapa. |
| **Plan de Oficios** | Subir cualquier profesión o ganar oro: nodos en el mapa, precios compartidos con la hermandad, qué fabricar, qué vender y qué desencantar. `/oficios` |
| **Plan de Encargos** | Tablón de la hermandad (fabricar, conseguir, ayuda, mazmorras) guardado en el calendario de hermandad; uno coge cada encargo. `/encargos` |
| **Plan de Misiones** | Las misiones cuyas recompensas te convienen, cadenas y puntos en las bolsas. Necesita Questie. `/pdm` |
| **Plan de Mazmorra** | Mazmorras por nivel, botín y consejo en las tiradas. `/mazmorra` |
| **Plan de Equipo** | Qué pieza mejorar y dónde conseguir la mejora (misiones, mazmorras, recetas o la hermandad). `/equipo` |

## Instalar (para jugar)

1. Ve a **[Releases](../../releases/latest)** y descarga `Kaballaddon-X.Y.Z.zip` (en *Assets*).
2. Descomprímelo entero y haz doble clic en **`Instalar.bat`**. Busca el juego, copia los addons y, si no tienes Questie, te lo ofrece.
3. Cierra el juego del todo y vuelve a abrirlo.

Más detalles (instalar a mano, desinstalar, órdenes del chat) en [`instalador/LEEME.txt`](instalador/LEEME.txt).

## Colaborar (para mejorar el addon)

Lo mejoramos entre varios de la hermandad, cada uno con su Claude. Empieza por **[COLABORAR.md](COLABORAR.md)**.

- ¿Algo falla o tienes una idea? Abre una **[incidencia](../../issues/new/choose)**.
- Cada cambio va en su rama y entra con una **pull request** que GitHub comprueba antes de juntarla.
- GitHub comprueba cada propuesta y deja un zip de prueba; al publicar una versión hace el zip y la Release solo.

## Estructura

```
AddOns/        las carpetas que van a Interface\AddOns (núcleo + módulos)
instalador/    Instalar.bat, Desinstalar.bat, Reiniciar-Questie.bat y LEEME.txt
tools/         comprobar.py (comprobaciones) y empaquetar.py (hace el zip)
docs/          arquitectura y cómo publicar una versión
CLAUDE.md      instrucciones para el Claude de cada colaborador
```

Plan de Misiones, Plan de Mazmorra y Plan de Equipo los empezó un compañero de la hermandad. Questie y TomTom no van en este repositorio: el instalador descarga Questie de su GitHub oficial.
