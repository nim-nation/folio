# folio — escape contextual

Cada valor dinámico lleva su contexto en el constructor que lo creó. La
decisión es del código de la vista, en compilación; en runtime no hay ramas
que adivinar.

| Dónde | Constructor | Qué hace |
|---|---|---|
| texto de un elemento | `text(v)` | `& < > " '` |
| atributo normal | `attr("title", v)` | texto (incluye comillas) |
| `href`, `src`, `action`, `formaction`, `cite`, `poster` | `href(v)`, `src(v)`, … | `escapeUrl`: esquema permitido + percent-encoding mínimo |
| `style="…"` | `style(v)` | `escapeCss`: allowlist conservadora; `#` si hay duda |
| `<script type="application/json">` | `jsonScript(v)` | `<` → `\u003c` |
| `<script>` (JS) | *(convención, no error)* | los datos van en `data-*` o en JSON |
| nombre de tag o de atributo | literal del autor | no interpolás datos ahí; `data`/`aria` sanitizan a `[a-z0-9_-]` y caen a `*-invalid` |

Regla práctica: el nombre del atributo elige el constructor. `attr("href",
v)` es un bug —escapa como texto y deja pasar `javascript:`— y
`ci/check_attrs.sh` lo rechaza en `src/` y `examples/` (el único lugar que
puede escribirlo es la definición misma, en `folio/attrs`).

## URLs

Esquemas permitidos: `http`, `https`, `mailto`, `tel`, y relativas
(`/x`, `#x`, `?x`, `x`). `javascript:`, `vbscript:` y `data:` se neutralizan a
`#`, que es un link válido y visible en devtools. `data:` se rechaza entero:
un SVG puede traer script.

## CSS

Una allowlist (`a-z A-Z 0-9 space . , # % - _ ( ) /`) y `#` ante cualquier
otra cosa. `expression` y `javascript:` se rechazan. Es conservador a
propósito: un valor raro debe romper el estilo, no la página.

## JSON

`<script type="application/json">` con un hijo sirve para incrustar el texto
JSON con `<` escapado. El valor tiene que ser JSON válido: folio no lo
parsea. Es la misma regla que `scriptSafe` de `stratus/http/inertia` (en el
shell de Inertia, `pageJson` ya viene script-safe y `jsonScript` lo deja
igual: nunca uses `text()` ahí, escaparía el JSON y rompería la página).

## Lo que no se escapa

`raw(s)` devuelve un `Doc` que se emite tal cual, y `attrRaw` hace lo mismo
en un atributo. Es la única puerta y se lee como una confesión: el doctype en
el ejemplo es `raw("<!doctype html>")`, markup del autor escrito en código.

## Lo que se cedió

- `attr("href", v)` compila. Antes, la posición en un archivo decidía el
  contexto y el error era imposible. Mitigación: el vocabulario de
  `folio/attrs` + `ci/check_attrs.sh` (un grep, no un sistema de tipos).
- Un `text(v)` dentro de un `<script>` JS ya no es error de compilación.
  Mitigación: convención y revisión. Los datos de página van en `data-*` o
  en `<script type="application/json">` con `jsonScript`.
- El nombre de tag es un `string` común (`el(tag, ...)`): escribilo como
  literal del autor, nunca con datos.