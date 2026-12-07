# folio — agent notes

- **El core es una hoja.** `import folio` y `folio/site` no pueden alcanzar
  `stratus`, `vessel`, `jot` ni `folio/stratus`. `ci/check_layering.sh` lo
  prueba con depfiles (dos probes: el core y el manifiesto). Los adapters
  viven en `src/folio/stratus.nim`, `src/folio/build.nim`,
  `src/folio/assets.nim`.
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
- **Assets en runtime.** `assetsOf` lee y hashea al arrancar; `Asset.content`
  es la única fuente de bytes (se sirve y se escribe). No hay invalidación
  de compilación que mantener para assets: editar el CSS se ve en la próxima
  corrida.
- **Nada de `mount("/", …)`**; `siteRouter` devuelve un grupo y se monta con
  `mount(sub)`.
- **`text`/`empty` colisionan con `stratus/http`.** Ese módulo exporta
  `text(s, status)` y `empty(status)` (Response); folio exporta `text(...)`
  y `empty` (Doc). Un módulo que importa ambos debe calificar
  (`doc.text(...)`, importando `folio/doc`) o importar sólo lo que necesita
  (`from stratus/http import stratus`). `src/folio/stratus.nim` y
  `examples/site/site.nim` son los ejemplos; `tests/test_stratus.nim` también.
- **Tests.** `./run-tests.sh`; un archivo por área (`test_escape`,
  `test_attrs`, `test_views`, `test_site`, `test_stratus`). Los snippets de
  los docs tienen que estar en `examples/site/site.nim` o en un test.
- **Ejemplo.** `nimony c -r -d:folioStatic -p:src -p:../loam/src
  examples/site/site.nim` escribe `dist/`; sin `-d:folioStatic` sirve.
  `dist/` es el golden.