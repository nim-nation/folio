# folio — escape contextual

Cada `{{ }}` se compila a una función distinta según dónde está. La decisión
es del parser, en compilación; en runtime no hay ramas.

| Dónde | Función | Qué hace |
|---|---|---|
| texto de un elemento | `escapeText` | `& < > " '` |
| atributo normal | `escapeText` | incluye comillas |
| `href`, `src`, `action`, `formaction`, `cite`, `poster` | `escapeUrl` | esquema permitido + percent-encoding mínimo |
| `style="…"` y `<style>` | `escapeCss` | allowlist conservadora; `#` si hay duda |
| `<script type="application/json">` | `escapeJsonScript` | `<` → `\u003c` |
| `<script>` (JS) | **error de compilación** | los datos van en `data-*` o JSON |
| nombre de tag o de atributo | **error de compilación** | no se interpola |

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

`<script type="application/json">{{ v.pageJson }}</script>` inserta el texto
JSON con `<` escapado. El valor tiene que ser JSON válido: folio no lo
parsea. Es la misma regla que `scriptSafe` de `stratus/http/inertia`.

## Lo que no se escapa

`raw(s)` devuelve un `Doc` que se emite tal cual. Es la única puerta y se lee
como una confesión. El texto del autor (el HTML del archivo) también se emite
tal cual, porque ya es markup.