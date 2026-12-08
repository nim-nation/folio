---
name: folio-html-tags
description: Usá los helpers tipados de folio para escribir vistas HTML en Nimony; cubre la sintaxis, los aliases de keywords y el fallback a `el`.
---

# folio — tags HTML

Usá esta skill cuando tengas que escribir o revisar una vista `folio` y quieras
los elementos HTML como procs en vez de `el("tag", ...)`.

## Import

```nim
import folio
```

Los helpers ya vienen con el paquete; no hace falta importar otro módulo.

Sus nombres entran en la resolución de sobrecargas por firma: una variable
local `let link = ...` o un proc `link(label)` tuyo no tapan al helper
`link(attrs)`. Sólo choca una sobrecarga con la misma firma; ahí renombrás
o calificás con `import folio/elements as elements`.

## Forma de llamada

```nim
p([], text("hola"))
divTag([cls("card")], p([], text("uno")), p([], text("dos")))
img([src("/x.svg"), attr("alt", "x")])
```

- Atributos primero, hijos después.
- `[]` significa “sin atributos”; no se omite.
- Una `seq[Doc]` llena el slot de hijos sin corchetes.
- Los void elements no aceptan hijos, ni siquiera como parámetro:
  `br([])`, `hr([])`, `img([...])` — pasarles un hijo no compila.

## Keywords de Nim

Los tags que chocan con palabras clave llevan sufijo `Tag`:

| HTML | Helper |
|---|---|
| `<div>` | `divTag` |
| `<object>` | `objectTag` |
| `<template>` | `templateTag` |
| `<var>` | `varTag` |

Todo lo demás usa el nombre del tag: `a`, `p`, `section`, `ul`, `button`, …

`svg` y `math` también tienen helper: son los contenedores que HTML admite;
los hijos internos de esos lenguajes siguen por `el`.

## Atributo y elemento con el mismo nombre

`style`, `cite` y `data` existen en las dos formas; el primer argumento elige:

```nim
style("red")                      # Attr
style([], text("body{}"))         # elemento
cite("/src")                      # Attr
cite([], text("x"))               # elemento
data("kind", "demo")              # Attr
data([], text("x"))               # elemento
```

## Fallback a `el`

```nim
el("folio-card", [data("kind", "demo")], text("custom"))
```

Usalo para custom elements, tags obsoletos o un tag que sólo se conoce en
runtime. Los helpers no reemplazan a `el`; lo especializan.

## Verificación

```sh
./run-tests.sh
./ci/check_types.sh
./ci/check_examples.sh
```

`tests/test_tags.nim` compara cada helper con su llamada equivalente a `el`, y
`ci/check_types.sh` confirma que un hijo no-`Doc` sigue sin compilar.
