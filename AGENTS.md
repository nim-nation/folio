# folio — agent notes

- **El core es una hoja.** `import folio` y `folio/parse` no pueden alcanzar
  `stratus`, `vessel`, `jot` ni `folio/stratus`. `ci/check_layering.sh` lo
  prueba con un depfile. Los adapters viven en `src/folio/stratus.nim`,
  `src/folio/build.nim`, `src/folio/assets.nim`.
- **Plugin, no macro.** La compilación de plantillas es un NIF plugin
  (`src/deps/folioview.nim`, declarado en `src/folio.nim`). No lo reemplaces
  por `std/macros`: `dependsOn` y el `LineInfo` del template dependen del
  plugin. El plugin usa `nimparser` sólo para convertir el fuente generado a
  NIF.
- **`Doc` es un valor, no un ref.** Nimony no deja iterar una ubicación
  alcanzada por un `ref`; un árbol de refs obliga a `uncheckedBorrow`. Si
  tocás el modelo, mantené el valor.
- **El contexto es del parser.** Cada `{{ }}` lleva su `Ctx` desde
  `parse.nim`; el generador no lo recalcula. Un contexto nuevo (por ejemplo
  `srcset`) se agrega en los dos lados y en `docs/escaping.md`.
- **El código generado es aburrido.** Builder, `if` y `for`; los `for` llevan
  un `let` intermedio porque el iterable puede ser un campo de un `ref`.
- **Nombres prohibidos en Nimony:** `out` es keyword; `+` no concatena
  strings (usá `&`); `int` e `int64` son el mismo tipo (no declares ambos
  overloads).
- **Tests.** `./run-tests.sh`; un archivo por área (`test_escape`,
  `test_parse`, `test_view`, `test_build`). Los snippets de los docs tienen
  que estar en `examples/site/` o en un test.
- **Ejemplo.** `nimony c -r -p:src examples/site/build.nim` escribe `dist/`;
  compararlo es el golden del sitio.