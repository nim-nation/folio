# folio — agent notes

- **El core es una hoja.** `import folio` no puede alcanzar `stratus`,
  `vessel`, `jot` ni `folio/stratus`. `folio/site` (el manifiesto) puede
  alcanzar exactamente `stratus/assets`: el valor de archivos declarados,
  std only, probado por `stratus/ci/check_kernel_independence.sh`. El kernel
  HTTP sigue prohibido. `ci/check_layering.sh` lo prueba con depfiles (dos
  probes: el core y el manifiesto). Los adapters viven en
  `src/folio/stratus.nim` y `src/folio/build.nim`. `folio/elements` es
  core: sólo envuelve `el`.
- **No hay plugin ni parser.** Una vista es `proc name(v: T): Doc`.
  `src/deps/` y `src/folio/parse.nim` no existen; si alguien los reinstaura,
  es una decisión de arquitectura, no un refactor.
- **`Doc` es un valor, no un ref.** Nimony no deja iterar una ubicación
  alcanzada por un `ref`; un árbol de refs obliga a `uncheckedBorrow`. Si
  tocás el modelo, mantené el valor. `kids: varargs[Doc]` y
  `attrs: openArray[Attr]`; `Doc` nunca es `ref`.
- **El contexto es del constructor.** `text`/`url`/`css`/`jsonScript` y el
  vocabulario de `folio/attrs` (`href`, `src`, `action`, `formAction`,
  `cite`, `poster`, `style`). `attr("href", v)` es un bug:
  `ci/check_attrs.sh` lo rechaza. Un contexto nuevo se agrega en
  `attrs.nim` **y** en `docs/escaping.md`.
- **El nombre del atributo es markup, no dato.** `data(name, v)` y
  `aria(name, v)` reciben un nombre literal; se sanitiza a `[a-z0-9_-]`
  (mayúsculas plegadas) y cualquier otra cosa cae a `data-invalid`/
  `aria-invalid`. `el(tag, …)` sigue siendo un literal del autor: no se
  valida.
- **`isEmpty` no pregunta si rinde algo.** Es el sentinel (`dkEmpty`):
  "nadie rellenó el slot". `doc(seqVacia)` y `empty & empty` no rinden nada
  pero no son `empty`; para la pregunta del render está `hasContent`.
- **Los `for` llevan un `let` intermedio** (`let items = v.features;
  for f in items:`): Nimony no deja iterar una ubicación alcanzada por un
  `ref`, y ahora eso lo escribe la persona, no el generador.
- **Nombres prohibidos en Nimony:** `out` es keyword; `+` no concatena
  strings (usá `&`); `int` e `int64` son el mismo tipo (no declares ambos
  overloads). `int`/`int64` y `float`/`float64`: un solo overload por familia.
- **Un solo `el`.** No agregues `el(tag, kids)` junto a
  `el(tag, attrs, kids)`: `el("br", [])` se vuelve ambiguo.
- **`Site` es el contrato.** Rutas, assets y `outDir` se declaran una vez en
  `newSite`; `writeSite` y `siteRouter` lo consumen. No dupliques un literal
  entre los dos modos.
- **Rutas y prefijos tienen una sola forma.** `normalizeRoute` (`/x`, nunca
  `/x/`) lo aplican `newSite` **y** los dos terminales; `assetPrefix` fuerza
  `/assets/` y `assetUrl` es el único productor de la ruta pública de un
  asset, así que `url()`, `writeSite` y `siteRouter` no pueden discrepar.
  `writeSite` devuelve `BuildError("duplicate output path")` si dos sheets
  (o dos assets) caen en el mismo archivo — lo que el server ya rechaza en
  `seal()`.
- **Assets en runtime.** El valor y el loader viven en `stratus/assets`
  (dueño único: no hay `folio/assets`); `assetsOf` usa los defaults de
  folio (`nmHashed`, `/assets/`). Lee y hashea al arrancar; `Asset.content` es la
  única fuente de bytes (se sirve y se escribe). El serving es de
  `stratus/http/assets`: una GET por archivo, cache por naming, ETag/304 y
  HEAD; el grupo de assets monta su propio `problemJson`. Editar el CSS se ve
  en la próxima corrida. Un nombre route-safe (`[A-Za-z0-9._-]`, sin `..`):
  `assetsOf` falla con otro nombre, porque no hay URL-encoding.
- **`writeSite` poda lo suyo.** Deja `.folio-manifest` en `outDir` y en la
  corrida siguiente borra los archivos que ya no produce y los directorios
  que quedaron vacíos (`tryRemoveFinalDir`, nunca recursivo). Un archivo que
  no escribió no se borra nunca.
- **Nada de `mount("/", …)`**; `siteRouter` devuelve un grupo y se monta con
  `mount(sub)`.
- **Los nombres de tags entran a la resolución por firma.** `import folio`
  trae los helpers de `folio/elements`; una `let` local o un proc homónimo
  de otra firma conviven con el helper. No definas un proc con la firma
  `(attrs, kids...)` y nombre de tag: la llamada se vuelve ambigua. Ante un
  choque, calificar con `import folio/elements as elements`.
- **`text`/`empty` colisionan con `stratus/http`.** Ese módulo exporta
  `text(s, status)` y `empty(status)` (Response); folio exporta `text(...)`
  y `empty` (Doc). Un módulo que importa ambos debe calificar
  (`doc.text(...)`, importando `folio/doc`) o importar sólo lo que necesita
  (`from stratus/http import stratus`). `src/folio/stratus.nim` y
  `examples/site/site.nim` son los ejemplos; `tests/test_stratus.nim` también.
- **Tests.** `./run-tests.sh`; un archivo por área (`test_escape`,
  `test_attrs`, `test_views`, `test_site`, `test_stratus`). Los snippets de
  los docs tienen que estar en `examples/site/site.nim` o en un test.
- **Ejemplo.** El manifiesto fuente es `folio.nimk` (`folio.nimble` se
  genera y está gitignored). Con `nimk`: `nimk install` (o
  `sh ci/bootstrap-nimble.sh && pnak fetch --parallel:auto`) una vez para
  llenar `deps/` (vía `nimony.paths`), después
  `nimony c -r -d:folioStatic examples/site/site.nim` escribe
  `dist/`; sin `-d:folioStatic` sirve. Nada de paths de hermanos ni `loam`.
  `dist/` es el golden.