# folio — escape contextual

Cada valor dinámico lleva su contexto en el constructor que lo creó. La
decisión es del código de la vista, en compilación; en runtime no hay ramas
que adivinar. Los helpers de `folio/elements` no cambian esta tabla: son `el`
con el tag ya escrito, así que el contexto sigue eligiéndolo el constructor
del valor, no el nombre del proc.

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

## El bug que el vocabulario evita

```nim
# MAL: attr() no sabe que el atributo es una URL
el("a", [attr("href", "javascript:alert(1)")], text("clic"))
# <a href="javascript:alert(1)">clic</a>   ← ejecuta JS al hacer clic

# BIEN: href() fija el contexto URL
el("a", [href("javascript:alert(1)")], text("clic"))
# <a href="#">clic</a>
```

`attr()` **sí** escapa las comillas (`"` → `&quot;`), así que no rompe el
atributo ni permite inyectar markup: lo que deja pasar es el **esquema**. El
daño es el `javascript:` en el `href`, no el HTML.

## URLs

Esquemas permitidos: `http`, `https`, `mailto`, `tel`, y relativas
(`/x`, `#x`, `?x`, `x`). `javascript:`, `vbscript:` y `data:` se neutralizan a
`#`, que es un link válido y visible en devtools. `data:` se rechaza entero:
un SVG puede traer script.

Dos pasos: se decide el esquema y después se percent-encodea lo mínimo
(espacio, comillas, `<`, `>`, backtick, barra invertida, controles) y se
escapa como texto. Salidas verificadas:

| Entrada | Render |
|---|---|
| `javascript:alert(1)` | `href="#"` |
| `JaVaScRiPt:alert(1)` | `href="#"` (el esquema se compara en minúsculas) |
| `data:image/svg+xml,<svg onload=…>` | `href="#"` |
| ` javaScript:alert(1)` | `href="%20javaScript:alert(1)"` — sin esquema válido es una relativa, y el espacio se codifica |
| `java<TAB>script:alert(1)` | `href="java%09script:alert(1)"` |
| `/a b` | `href="/a%20b"` |
| `https://x.test/a?b=1&c=2` | `href="https://x.test/a?b=1&amp;c=2"` |
| `mailto:a@b.test?subject=hi` | `href="mailto:a@b.test?subject=hi"` |
| `//otro.host/x` | `href="//otro.host/x"` |

Las filas con espacio o tab muestran por qué no son un bypass: sin un
esquema parseable el navegador resuelve una ruta relativa.

El filtro valida **esquemas, no hosts**: `//otro.host/x` pasa. Si el `href`
viene de datos y no querés links salientes, validá el destino aparte
(`startsWith("/")` o una allowlist propia); `href()` no es un
anti-open-redirect.

## CSS

Una allowlist (`a-z A-Z 0-9 space . , # % - _ ( ) /`) y `#` ante cualquier
otra cosa. `expression` y `javascript:` se rechazan. Es conservador a
propósito: un valor raro debe romper el estilo, no la página.

| Entrada | Render |
|---|---|
| `red` | `style="red"` |
| `#ff0000` | `style="#ff0000"` |
| `color:red` | `style="#"` — `:` no está en la allowlist |
| `red; background:url(x)` | `style="#"` — `;` tampoco |
| `url(x)` | `style="url(x)"` — sin `:` no puede escapar de la declaración |

`style()` sirve para **un valor**, no para una declaración entera: si
necesitás varias propiedades, usá clases.

## Texto

`text(v)` escapa `& < > " '`, así que sirve tanto en contenido como en un
atributo normal:

```nim
text("<b>hi</b>")                  # &lt;b&gt;hi&lt;/b&gt;
el("p", [attr("title", "a\"b")])   # <p title="a&quot;b">
```

## JSON

`<script type="application/json">` con un hijo sirve para incrustar el texto
JSON con `<` escapado. El valor tiene que ser JSON válido: folio no lo
parsea. Es la misma regla que `scriptSafe` de `stratus/http/inertia` (en el
shell de Inertia, `pageJson` ya viene script-safe y `jsonScript` lo deja
igual: nunca uses `text()` ahí, escaparía el JSON y rompería la página).

```nim
el("script", [attr("type", "application/json")], jsonScript("{\"a\":\"<b>\"}"))
# <script type="application/json">{"a":"\u003cb>"}</script>
```

## data y aria

El valor se escapa como texto, pero el **nombre** se concatena al atributo
(`"data-" & name`), así que se sanitiza a `[a-z0-9_-]`: mayúsculas plegadas
y cualquier otra cosa cae a `*-invalid` (visible en devtools, inerte).

| Llamada | Render |
|---|---|
| `data("current", "home")` | `data-current="home"` |
| `data("currentValue", "home")` | `data-currentvalue="home"` |
| `data("x onload=alert(1)", "v")` | `data-invalid="v"` |
| `data("user.id", "v")` | `data-invalid="v"` (más estricto que HTML) |
| `data("", "v")` | `data-invalid="v"` |
| `aria("label", "x")` | `aria-label="x"` |
| `aria("a\" onclick=\"b", "v")` | `aria-invalid="v"` |

El nombre va **literal** (`"current"`); el valor puede ser dato.

## Lo que no se escapa

`raw(s)` devuelve un `Doc` que se emite tal cual, y `attrRaw` hace lo mismo
en un atributo. Es la única puerta y se lee como una confesión: el doctype en
el ejemplo es `raw("<!doctype html>")`, markup del autor escrito en código.

```nim
raw("<b>hi</b>")                    # <b>hi</b>
el("p", [attrRaw("title", "<x>")])  # <p title="<x>">
```

## Qué atrapa el gate

`ci/check_attrs.sh` busca `attr("href"|"src"|"action"|"formaction"|"cite"|
"poster"|"style"` en `src/` y `examples/` (excepto `attrs.nim`) y falla con
"use href()/src()/style() — attr() escapes as text".

Lo que **no** atrapa, y queda a revisión:

- `attr(name, v)` con el nombre en una variable.
- `attrRaw(...)` y `raw(...)`: son puertas explícitas.
- El nombre del tag (`el(tag, …)`): tratalo como literal del autor.
- Un `<script>` JS con hijos `text(...)`: convención, no error.

## Cómo agregar un contexto nuevo

1. El constructor en `src/folio/attrs.nim`:
   `proc foo*(v: string): Attr = attr("foo", url(v))`.
2. La fila en este archivo (qué constructor va dónde) y en la tabla de
   arriba.
3. Un caso en `tests/test_attrs.nim`: entrada peligrosa → salida
   neutralizada.

## Lo que se cedió

- `attr("href", v)` compila. Antes, la posición en un archivo decidía el
  contexto y el error era imposible. Mitigación: el vocabulario de
  `folio/attrs` + `ci/check_attrs.sh` (un grep, no un sistema de tipos).
- Un `text(v)` dentro de un `<script>` JS ya no es error de compilación.
  Mitigación: convención y revisión. Los datos de página van en `data-*` o
  en `<script type="application/json">` con `jsonScript`.
- El nombre de tag es un `string` común (`el(tag, ...)`): escribilo como
  literal del autor, nunca con datos.
