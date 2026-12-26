# Arquitectura de Kaballaddon

Resumen para orientarse antes de cambiar código. Lo que diga el código manda: si algo de aquí ha quedado viejo, arréglalo en la misma PR.

## Carpetas (addons del juego)

| Carpeta | Depende de | Guarda | Qué es |
|---|---|---|---|
| `Kaballaddon` | — | `KaballaddonDB` | Núcleo. Siempre cargado. |
| `Kaballaddon_Oficios` | Kaballaddon (opc.: PlanDeOficios, Auctionator, TomTom, LayerSwap) | `KbOficiosDB`, `KbOficiosChar` | Plan de Oficios. |
| `Kaballaddon_Encargos` | Kaballaddon (opc.: Kaballaddon_Oficios) | `KbEncargosDB` | Plan de Encargos. |
| `PlanDeMisiones` | Questie (opc.: QuestieDB, TomTom, Kaballaddon) | `PlanDeMisionesDB`, `PlanDeMisionesCharDB` | Plan de Misiones. Exporta `_G.PlanDeMisiones = ns`. |
| `PlanDeMazmorra` | PlanDeMisiones | (usa las tablas de PlanDeMisiones) | Plan de Mazmorra. Sus archivos usan `local ns = PlanDeMisiones`. |
| `PlanDeEquipo` | PlanDeMisiones (opc.: PlanDeMazmorra) | (las de PlanDeMisiones) | Plan de Equipo. |
| `PlanDeOficios` | — | `PlanDeOficiosDB`, `PlanDeOficiosChar` | Solo `Migracion.lua`: pasa los datos de Plan de Oficios 3.x a `KbOficios*`. No tocar. |

Plan de Misiones, Mazmorra y Equipo funcionan también sin Kaballaddon (con sus propios botones del minimapa y tutoriales); con él, se registran como módulos.

## Núcleo (`AddOns/Kaballaddon`)

Orden de carga: Locale, Core, Comm, Versions, History, UI, Tutorial, Changelog. Tabla global `Kaballaddon` (`K` dentro del núcleo).

- **Módulos**: `K.RegisterModule{ key, title, folder, version, icon, changelog, desc, status(), actions(), open(), slash(msg), report(), menu(), peers(), tutorial() }`. `K.TITLES[key] = {es, en}` da el nombre en el idioma actual. `actions()` devuelve los botones de la página del módulo: `{ text, func, tip, disabled, keepOpen }`. `status()` (líneas de resumen) solo se pinta en las páginas de módulos no cargados o por venir, para explicar por qué; en los cargados no, porque ese resumen ya está dentro de cada plan. Módulos opcionales no cargados (falta Questie, desactivado, desactualizado): `Optional(...)` en Core.lua les pone una página que explica por qué.
- **Utilidades**: `K.Print(msg, quien)`, `K.Safe(donde, fn, ...)` (un error se apunta en `KaballaddonDB.errors` y sale en `/kb informe` sin parar el resto), `K.After`, `K.On(evento, fn)`, `K.Notice`, `K.AskReload`, `K.CompareVersions`, `K.Panel/Text/Button/PanelBackground`, `K.SkinFrame`, `K.AddOnLoaded`, `K.AddOnState`.
- **Aspecto de las ventanas**: todas iguales (piedra oscura de `K.PanelBackground` y borde dorado). Las nuevas, con `K.Panel`. Las que usan una plantilla del juego (`BasicFrameTemplateWithInset` en Misiones, Mazmorra y Equipo) se pasan por `K.SkinFrame(f)` justo después de crearlas (en Plan de Misiones, `ns.Skin(f)`, que no hace nada sin Kaballaddon): quita el fondo y el marco grises y deja el título y la X.
- **Piezas visuales comunes (`K.Kit`, en `Kit.lua`)**: el aspecto de Plan de Oficios para todos los planes, solo lo visual. `Kit.Header(f, texto, {icon|atlas|setIcon, size, rule})` (icono y título dorado a la izquierda, línea dorada; quita el título centrado de la plantilla), `Kit.Tabs(f, specs, onClick)` y `Kit.TabButton` (pestañas doradas arriba a la derecha), `Kit.IconSeg` (botones de icono para elegir una opción), `Kit.Inset` / `Kit.InsetOn(frame)` (recuadro con borde dorado), `Kit.HelpButton` («(?)» con ficha) y `Kit.Font`. Los planes lo usan si está (`Kaballaddon.Kit`) y sin Kaballaddon se quedan con el aspecto del juego. Una ventana nueva de un plan debe usar estas piezas.
- **Idioma** (`Locale.lua`): `K.lang` = `es`/`en` según el cliente o `/kb idioma es|en|auto`; `K.L(texto_es)` traduce con la tabla `EN`. **Es el mismo para todos los módulos**: Misiones, Mazmorra, Equipo y Encargos leen `K.lang`, y Plan de Oficios copia `K.lang` en su `ns.lang` (gancho a `K.SetLanguage`; `/oficios idioma` llama a `K.SetLanguage`). Lo que da el juego (nombres de zonas, mazmorras, ranuras) solo se usa si su idioma es el elegido; si no, el nombre propio es/en del módulo.
- **Red** (`Comm.lua`): prefijo de addon `Kaballaddon`; mensajes `módulo<TAB>tipo<TAB>campos`. `K.Comm.Register(módulo, tipo, fn)` y `K.Comm.Send(módulo, tipo, {campos}, canal, destino)`. Cola que espera ante límites del servidor y bloqueos del chat; trocea mensajes largos. `K.nonce` identifica la sesión; `K.IsMe(remitente)`, `K.Short(nombre)` para nombres con apellido (Forever).
- **Versiones** (`Versions.lua`): saludo por la hermandad a los 10 s y cada 30 min con la versión de cada módulo. Avisa una vez por sesión si alguien tiene algo más nuevo (y la «!» del botón del minimapa). Pestaña Versiones: gente vista en 14 días y, abajo, si estás al día y el enlace de descarga `K.DOWNLOAD_URL` (la última Release de GitHub) en una caja de texto con «Copiar enlace» (el juego no abre páginas web: se copia con Ctrl+C).
- **Novedades** (`UI.lua` + el `changelog` de cada módulo): al entrar con una versión nueva salen solas las entradas no vistas (`KaballaddonDB.seen`).
- **Ventana** `/kb` (640×470): barra lateral con una página por módulo y las pestañas Novedades, Versiones y Opciones (idioma, botón del minimapa, activar/desactivar y **quitar** módulos).
- **Ventanas que no se pisan**: `K.RegisterWindow(frame)` / `K.RegisterWindowName("Global")`; al abrirse una se cierran las demás. `K.AnyWindowShown()`, `K.CloseWindows()`.
- **Bienvenidas en fila** (`Tutorial.lua`): `K.Intro(prioridad, fn)`; a los 3 s de entrar se enseñan de una en una cuando no hay otra ventana abierta. Prioridades en uso: 10 tutorial del núcleo, 20 novedades, 30 Plan de Oficios (personaje nuevo), 40 Plan de Misiones, 45 Plan de Mazmorra.
- **Botón del minimapa**: la caballa (`Media\logo.tga`). Clic abre, clic derecho menú de módulos, arrastrar mueve. Si cae encima de otro botón y no lo has movido, busca hueco.
- **Calendario de hermandad** (`History.lua`, `K.Calendar` / `K.Cal`): utilidades y pruebas `/kb calendario …` que usa Plan de Encargos.

## Rol de la build y Lore Accurate (Plan de Misiones, compartido)

- **Rol** (por personaje, en `PlanDeMisionesCharDB.roleByClass`): `AUTO`, `TANK`, `HEAL`, `MELEE`, `RANGED`, `CASTER` (los tres últimos son DPS). En `AUTO` sale de los talentos (rama con más puntos, `D.TALENT_ROLES`); sin talentos, los pesos genéricos de subir de nivel (`D.WEIGHTS`). Pesos por clase y rol en `D.ROLE_WEIGHTS` (`Data.lua`). `ns.RoleFor(clase)`, `ns.RoleWeights(clase, rol)`, `ns.Score(stats, clase, marcados, rol)` (rol `nil` = el de ahora, `false` = genérico), `ns.SetRole`. Las estadísticas marcadas se rehacen al cambiar de rol. Lo usan la búsqueda de Misiones, el botín de Mazmorra, el consejero de tiradas y Plan de Equipo.
- Para otros módulos: el módulo `misiones` de Kaballaddon da `role()` → letra de grupo (`t`/`s`/`d`) y rol. Plan de Encargos lo usa para la ventana emergente de los grupos (solo si queda plaza para tu rol) y para marcar tu rol al coger.
- **Lore Accurate** (`ns.char.lore`, `ns.SetLore`): `ns.LoreTier(misión)` → 3 tu historia (misión de clase, zonas y capital de tu raza, lugares y reputaciones de tu clase), 2 tu facción, 1 neutral, 0 fuera de lugar (zona de inicio de otra raza: se oculta). `ns.DungeonLore(mazmorra)` → 0 de la otra facción (se oculta), 2 ligada a tu raza o clase (estrella). Datos en `D.LORE_*` y `D.DUNGEON_LORE`.
- Cambios de rol o de Lore: `ns.Listen("role"|"lore", fn)`; Misiones, Mazmorra y Equipo se repintan.

## Lo que sabemos de WoW Forever (probado en el juego)

- **Historial del chat de hermandad: no sirve para guardar datos.** El addon lee autores y horas, pero el texto de cada mensaje llega protegido (`|K…|k`).
- No se puede escribir en la información de hermandad ni en notas de oficial desde un addon; `C_Club.SendMessage` está protegida.
- **Calendario de hermandad: sí sirve** (base de Plan de Encargos). Crear un evento de hermandad con inscripción funciona aunque `CanEditGuildEvent` diga que no (pide un clic: `AddEvent`). Título, descripción, creador y apuntados (con estado y hora de respuesta de los demás) se leen bien. **Editar** título y descripción (`EventSetTitle/EventSetDescription` + `UpdateEvent`) funciona. **Borrar** desde el addon no funciona: hay que hacerlo a mano.
- Si alguien se apunta, se pone «Provisional» y se quita, el juego ya no le deja volver a apuntarse a ese evento (ni reinvitándolo). Por eso el addon apunta siempre como inscrito, nunca quita a nadie y guarda «soltado» en la descripción.
- Clientes en español de México llaman a Sastrería «Costura»: las profesiones se reconocen también por el hechizo de aprendiz (`ns.PROF_SPELLS` en Oficios), sin tildes ni mayúsculas.
- `/run` en el juego pide permitir scripts personalizados.

## Plan de Encargos (resumen)

Cada encargo es un evento de hermandad con inscripción: el primero que se apunta lo coge. Línea de datos en la descripción `KB1;código;tipo;objeto;cantidad;profesión;plazas;materiales;para;estado;extra` (título ≤ 31 bytes, descripción ≤ 250). El estado se marca editando la descripción y el título («(hecho)», «(cancelado)»); caduca por fecha (7 días). Además, avisos instantáneos por el canal del addon (`e`: N nuevo, T cogido, S soltado, H hecho, R recibido, C cancelado, P propina, Q pregunta al entrar). Si el rango no puede crear eventos, el encargo va solo por el canal.

## Pruebas

No hay pruebas automáticas dentro del juego. `tools/simulador/` tiene un simulador muy simple de la API del juego (`wow.lua`) y una prueba (`prueba.lua`) que carga todos los módulos y comprueba roles, Lore Accurate, ventanas, idioma, pesca y Encargos: `texlua tools/simulador/prueba.lua` (o `lua5.1`). No dibuja nada ni sustituye a probar en el juego. `tools/comprobar.py` comprueba sintaxis (Lua 5.1), archivos de los .toc, versiones y novedades, el LEEME y el formato del instalador. Lo demás se prueba en el juego con el zip de prueba de cada PR; `/kb informe` y `/oficios informe` dan el estado y los errores apuntados.

## Rutas dibujadas y de la hermandad (Plan de Oficios, `Rutas.lua`)

- Botón en la columna de iconos de la izquierda del mapa grande (debajo del último que haya): lista de la zona que miras (automática, tuyas, de la hermandad). Al dibujar, la lista se cierra y sale una barra por debajo del mapa, para no taparlo. Dos herramientas: «Unir nodos» (los clics solo se recogen encima de un nodo o un punto, así el mapa se arrastra) y «Trazo libre» (se recogen todos). Es parte del mapa, como el buscador, y no se registra como ventana: así no se cierra a medio dibujar.
- Las tuyas van en `KbOficiosDB.routes.mine[id]` (cuenta) y las de la hermandad en `KbOficiosDB.routes.guild[hermandad-reino][id]`. La cargada en cada zona, en `KbOficiosChar.routePick[mapa]` (nada = automática).
- Profesión de la ruta: `kinds`, letras `m` Minería, `h` Herboristería, `s` Desuello, `f` Pesca (penúltimo campo de `RT`); `nil` = según sus nodos y lo marcado (`ns.RouteKinds`). Lo que se encuentra: los nodos que une más `items`, marcado a mano (último campo de `RT`; `ns.RouteItems`). El filtro de la lista es por personaje: `KbOficiosChar.routeHide` (letras apagadas). Apartados plegados de la ventana: `KbOficiosChar.routeFold` (`opts`, `mine`, `guild`).
- `ns.BuildRoute` sigue la cargada (`ns.CustomRoute`) o la automática (`ns.AutoRoute`). Los puntos sin `k` son puntos de paso: no cuentan como nodos.
- Red: `Kaballaddon.Comm`, módulo `oficios`: `RI` (lista `id:rev` al entrar), `RT` (una ruta), `RX` (se dejó de compartir), `RQ` (ids que faltan). Cualquiera reenvía las que tiene, tras una espera al azar y solo si nadie se ha adelantado; así llegan sin su autor conectado. Gana la `rev` más alta y solo del mismo autor. El autor va dentro del mensaje: se confía en la hermandad, igual que con los nodos.
- Prueba: `texlua tools/simulador/prueba_rutas.lua`.

## Ritmo de recogida (Plan de Oficios, `Rates.lua`)

- Al recoger un nodo (`Nodes.lua` → `ns.RateGather`) empieza o sigue una «sesión» de esa profesión en esa zona. Cada 20 s se suman los minutos mientras sigas en la zona, no estés en grifo ni muerto y no lleves 15 min sin recoger (40 si el plan te tiene en esa zona: con plantas escasas, el rato buscando también cuenta).
- Se guarda en `KbOficiosDB.rates[mapa][línea] = { m = minutos, at, k = { [nodo] = recogidos } }`, con olvido (la mitad cada 14 días). Lo de los compañeros llega por la red de Oficios (prefijo `PlanOficios`, mensaje `R`: id y entradas `mapa:línea:minutos:nodo=décimas,...` en base 36; las versiones viejas lo ignoran) y se guarda en `rateNet[quién]`.
- `ns.NodeRate(mapa, nodo, línea, estimación)` = (recogidos + estimación × 0,5 h) / (horas medidas + 0,5 h). La estimación sin datos es para la zona entera (0,3 nodos/h por punto conocido, máximo 35) repartida por los puntos de cada nodo (`ns.RatePrior`).
- El plan de recolección ordena las zonas por oro por hora (oro) o puntos por hora (subir) y lo enseña en la línea «Ritmo».
- Prueba: `texlua tools/simulador/prueba_ritmo.lua`.

## Libranzas del artesano (Plan de Misiones, `Writs.lua`)

- Las 150 misiones «Craftsman's Writ» (ids 94004 y 94212-94360, seguidos por rango y profesión). Desde el 8-12-2026 cada una se hace una sola vez por personaje, y `IsQuestFlaggedCompleted` dice si está hecha: no se guarda nada.
- Objeto pedido, cliente y coordenadas: de Questie. Reputación y bolsa por rango: en `REWARD` (Questie trae de base la reputación de antes del cambio). Si Blizzard los cambia, se tocan ahí.
- Filtros por personaje en `PlanDeMisionesCharDB.writs` (`prof`, `tier`, `showDone`). `ns.WritItemLines(itemId)` pone en la ficha del papel si aún sirve.
- Prueba: `texlua tools/simulador/prueba_libranzas.lua`.
