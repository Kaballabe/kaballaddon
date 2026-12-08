# Cómo colaborar en Kaballaddon

Guía para la gente de Kaballabe que quiere mejorar el addon. No hace falta saber programar: cada uno trabaja con su Claude, y este repositorio ya le explica a Claude cómo está hecho el addon y qué reglas seguir (`CLAUDE.md`).

## La idea en 30 segundos

- **`main`** es la versión buena. Nadie la cambia directamente.
- Cada mejora se hace en una **rama** (una copia aparte) y se propone con una **pull request** (PR).
- GitHub **comprueba la PR** solo y deja un zip de prueba. Cuando está en verde, quien la hizo la **junta** con `main` (no hace falta que nadie la apruebe). Si es un cambio grande, mejor que otro la pruebe antes.
- De vez en cuando alguien **publica una versión**: GitHub hace solo el zip con el instalador y lo deja en **Releases** para toda la hermandad.

## Primera vez (una sola vez)

1. **Cuenta de GitHub**: créala gratis en https://github.com/signup si no tienes.
2. **Pide entrar** en la organización **Kaballabe**: pásale tu nombre de usuario de GitHub a quien la administra. Te llegará una invitación por correo (o en https://github.com/orgs/Kaballabe/invitation): acéptala.
3. **Conecta GitHub a tu Claude**: en claude.ai → Ajustes → Conectores → GitHub. Cuando GitHub pregunte a qué cuentas puede entrar, marca también la organización Kaballabe.
4. Abre una sesión de Claude que pueda trabajar con código (Claude Code, o la app de Claude con GitHub conectado) y pégale esto:

   > Vamos a trabajar en el addon de mi hermandad, el repositorio Kaballabe/kaballaddon de GitHub. Clónalo, lee CLAUDE.md y COLABORAR.md y dime en dos líneas qué módulos tiene y qué incidencias hay abiertas.

## Hacer una mejora o arreglar un error

1. **Mira si ya existe** en [Incidencias](../../issues). Si no, créala ("Idea o mejora" o "Algo no funciona") y **asígnatela**: así nadie más empieza lo mismo.
2. Pídeselo a tu Claude. Por ejemplo:

   > Quiero hacer la incidencia #12 de Kaballabe/kaballaddon: [explica lo que quieres]. Sigue CLAUDE.md: rama nueva, sube la versión del módulo con sus novedades en español e inglés, pasa tools/comprobar.py y abre la pull request. Explícame qué vas a cambiar antes de hacerlo.

3. Claude abre la PR y te da el enlace. Cuando la comprobación sale en verde, dile que la junte. Avisa en la hermandad de lo que has cambiado (y, si es algo grande, pide que alguien lo pruebe antes con el zip de prueba).
4. Si alguien deja comentarios o pide cambios, pásaselos a tu Claude:

   > Revisa los comentarios de la PR #15 de Kaballabe/kaballaddon y arréglalos en la misma rama.

## Revisar la PR de otro (opcional)

1. Abre la PR en GitHub. En la parte de abajo verás si las comprobaciones han pasado (✔ verde).
2. **Para probarla en el juego**: pestaña *Checks* → *Comprobar* → abajo, en *Artifacts*, descarga `Kaballaddon-prueba-PRxx`. Descomprímelo dos veces (GitHub lo mete en otro zip), cierra el juego y ejecuta `Instalar.bat`. Al acabar, vuelve a instalar la versión normal de Releases si no se aprueba.
3. Si quieres ayuda para entenderla, pídesela a tu Claude:

   > Revisa la pull request #15 de Kaballabe/kaballaddon siguiendo CLAUDE.md. Dime qué cambia, si ves algún riesgo y si la aprobarías. No la apruebes tú.

4. Si está bien: *Files changed* → *Review changes* → **Approve**. Si no: **Request changes** y explica qué falla. Con las comprobaciones en verde, quien la hizo pulsa **Squash and merge** (no hace falta aprobación, pero si alguien pide cambios, mejor esperar a arreglarlos).

## Publicar una versión para la hermandad

Cuando se han juntado una o varias mejoras y queréis repartirlas. Lo hace alguien con permiso de mantenimiento. Pídeselo a Claude:

> Prepara la publicación de una versión nueva de Kaballabe/kaballaddon siguiendo docs/publicar-version.md.

Claude sube la versión del núcleo con sus novedades y abre una PR. Cuando se aprueba y entra, creas la Release `vX.Y.Z` en la web (*Releases* → *Draft a new release*; Claude no puede hacerlo desde sus sesiones) y GitHub le adjunta el zip y las novedades solo. Avisad en la hermandad: Kaballaddon ya avisa en el juego cuando alguien tiene una versión más nueva.

## Normas de convivencia

- **Una incidencia, una persona.** Si está asignada a otro, habla con él antes de tocar lo mismo.
- **PRs pequeñas**: una mejora por PR. Son más fáciles de revisar y chocan menos.
- **Nunca** subas cosas de tu carpeta `WTF` (son tus datos y los de tu cuenta), ni contraseñas.
- Si dos PRs tocan lo mismo y GitHub dice que hay **conflicto**, pídele a tu Claude: *"Actualiza mi rama de la PR #N con main y resuelve los conflictos, explicándome qué has decidido."*
- Lo que publicamos lo instala toda la hermandad: ante la duda, que alguien lo pruebe en el juego antes de juntarlo.

## Palabras que vas a ver

| Palabra | Qué es |
|---|---|
| Repositorio (repo) | La carpeta del proyecto en GitHub, con todo su historial. |
| Rama (branch) | Una copia aparte donde haces tu cambio sin tocar `main`. |
| Commit | Un guardado con descripción. |
| Pull request (PR) | La propuesta de juntar tu rama con `main`. |
| Revisión (review) | Otra persona mira la PR y la aprueba o pide cambios. |
| Merge | Juntar la PR con `main`. |
| Incidencia (issue) | Un error o una idea apuntados para no olvidarlos. |
| Etiqueta (tag) / Release | La marca de una versión (`v1.8.0`) y la página de descarga con su zip. |
