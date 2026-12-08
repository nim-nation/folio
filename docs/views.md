# folio — vistas

Una vista es un proc de un valor tipado a un `Doc`. Un componente es el mismo
proc, más chico. Un layout es un proc con parámetros `Doc`. No hay archivos
de plantilla: todo lo que sigue está en `examples/site/site.nim`, en
`examples/tags/tags.nim` o en los tests, compilando.

```nim
type Nav = object
  current: string

proc nav*(v: Nav): Doc =
  nav([cls("nav"), data("current", v.current)],
     a([href("/")], text("Inicio")),
     a([href("/precios")], text("Precios")),
     a([href("/nosotros")], text("Nosotros")))
```

## Elementos y fragmentos

- `tag(attrs, kids...)` — cada elemento HTML estándar es un proc:
  `p`, `a`, `section`, `ul`, … Atributos primero (pueden ser `[]`),
  hijos después, sin corchetes. Los void (`br`, `img`, `input`, …) sólo
  toman atributos: `br([])`, `img([src("/x.svg")])` — un hijo no compila,
  en vez de perderse en silencio al renderizar.
- `el(tag, attrs, kids...)` — el fallback para custom elements, tags
  obsoletos o un tag que sólo existe en runtime. Mantiene la misma firma.
- `doc(kids...)` — un fragmento: el cuerpo de una página o el argumento de un
  slot. No tiene tag propio.
- `raw(s)` — markup verbatim (el doctype, lo que ya es HTML).
- `empty` — el `Doc` vacío: identidad de `&`, default de slot.
- `&` compone dos `Doc` en un fragmento. Nunca concatena strings: para eso
  está `&` entre strings.

Hay un solo `el`: `el("br", [])` es un elemento sin atributos ni hijos, sin
ambigüedad. Los helpers no agregan otra forma de construir elementos, sólo
especializan la primera con un nombre que el compilador ya conoce.

Los tags que chocan con palabras clave de Nim llevan sufijo `Tag`:
`divTag`, `objectTag`, `templateTag` y `varTag`. `style`, `cite` y `data`
existen como atributo y como elemento; el primer argumento elige la
sobrecarga. `svg` y `math` también tienen helper: son los contenedores que
HTML admite; los hijos internos de esos lenguajes siguen yendo por `el`.

Los nombres de tags entran a la resolución de sobrecargas, que es por firma:
una `let link = "/docs"` local o un proc `link(label: string)` propio no
tapan al helper `link(attrs)` — el compilador elige por los argumentos
(`tests/test_tags.nim` lo afirma). El choque verdadero es un proc propio
con la misma firma `(attrs, kids...)`: la llamada queda ambigua y hay que
renombrar o calificar con `import folio/elements as elements`.

El chequeo es el tipo del parámetro: `kids: varargs[Doc]`. Un `User` en
posición de hijo no compila (`ci/check_types.sh`), y los escalares que sí
quieres imprimir tienen overloads de `text` (abajo). Una `seq[Doc]` llena
todo el slot `varargs`: el resultado de un loop se pasa sin corchetes.

## Valores

| Constructor | Uso |
|---|---|
| `text(s: string)` | texto escapado |
| `text(x: int)` / `text(x: float)` / `text(x: bool)` / `text(x: char)` | escalares, vía `$` |
| `url(s)` | valor en contexto URL (lo usan los atributos de abajo) |
| `css(s)` | valor en contexto CSS |
| `jsonScript(s)` | JSON dentro de `<script type="application/json">` |

`int` e `int64` son el mismo tipo en Nimony: hay un solo overload por
familia. Otros enteros (`int32`, `uint`) necesitan `$` en el call site.

## Atributos

El constructor fija el contexto de escape. URL y CSS primero:

- `href`, `src`, `action`, `formAction`, `cite`, `poster` — filtran el
  esquema (`javascript:`/`data:` ⇒ `#`) y percent-encodan lo mínimo.
- `style` — allowlist CSS conservadora; ante la duda, `#`.

Texto, escritos una vez: `cls` (uno o una lista: `cls("nav")`,
`cls(["a", "b"])` ⇒ `class="a b"`), `id`, `data(name, v)`, `aria(name, v)`.
En `data`/`aria` el nombre es **literal** (`"current"`): se sanitiza a
`[a-z0-9_-]` —mayúsculas plegadas— y cualquier otra cosa cae a
`data-invalid`/`aria-invalid`, porque el nombre del atributo es markup y no
dato.
El resto (`lang`, `charset`, `name`, `content`, `rel`, …) va con `attr(nombre,
valor)`, que escapa como texto — correcto para esos atributos. `attr(nombre)`
es bare (`disabled`). `attrRaw` emite verbatim. Ojo: `attr("href", v)` es un
bug (ver [escaping.md](escaping.md)); `type` es keyword en Nimony, así que
`attr("type", "module")`.

La tabla completa de qué constructor va en cada contexto, con ejemplos de
entrada y salida, está en [escaping.md](escaping.md).

`withAttrs(d, attrs)` agrega atributos a un `Doc` ya construido.

## Layouts y slots

Un layout recibe `Doc`s por parámetro, con default `empty`:

```nim
proc marketing*(c: Chrome; hero: Doc = empty; body: Doc = empty): Doc =
  let h =
    if hero.isEmpty: el("header", [cls("hero")], el("h1", [], text(c.title)))
    else: hero
```

`isEmpty` es la pregunta "¿nadie rellenó este slot?" (sólo `dkEmpty`).
Cuando la pregunta es "¿esto rinde algo?" —un `doc(seqVacia)` o un
`empty & empty` no rinden nada pero no son `empty`— usá `hasContent`:

```nim
  let main =
    if hasContent(content): content
    else: el("main", [cls("empty")], el("p", [], text("sin contenido")))
```

Extender un layout es
una llamada con argumentos nombrados (`hero = ...`, `body = ...`, con `=`, no
`:`). Cada página incrusta el valor que el layout necesita (en el ejemplo,
`Chrome`) en su propio tipo.

## Loops

Nimony no deja iterar una ubicación alcanzada por un `ref`, así que el
iterable se ata a un `let` primero — lo escribes tú, ya no un generador:

```nim
  let items = v.features          # a `let` before the loop: Nimony + refs
  var kids: seq[Doc] = @[]
  for f in items:
    kids.add(feature(f))
```

Las rutinas se pueden usar antes de su declaración: no hay orden obligatorio
entre vistas (los tipos sí deben preceder a su uso).

Ese ritual (`let` + `var` + `for` + `add`) tiene dos salidas con nombre, y
una trampa: no lo llames `for` — es keyword y el proc ni siquiera se declara.

### Patrón explícito, sin helper

Cuando el loop no es un mapeo puro —filtra, tiene `else`, acumula estado—
va a mano (`kitchen`, en `tests/test_views.nim`):

```nim
  let items = v.features
  let kind = if items.len > 0: "count full" else: "count"
  var kids: seq[Doc] = @[]
  if items.len > 0:
    for f in items:
      kids.add(el("li", [], text(f.title)))
```

### Versión específica: un proc por tipo

Si el mapeo es siempre el mismo para un tipo, se nombra en él. En
`tests/test_views.nim` es para `Feature`; el análogo para `NavLink` del
ejemplo sería `navAnchors`:

```nim
proc featureDocs(items: seq[Feature]): seq[Doc] =
  ## The one-off version: same loop, named for this one type.
  var kids: seq[Doc] = @[]
  for f in items:
    kids.add(feature(f))
  result = kids
```

Se lee como dominio (`v.features.featureDocs`), pero el ritual se
reescribe por cada tipo nuevo.

### Versión genérica (la preferida)

```nim
proc docsOf[T](items: openArray[T]; f: proc (v: T): Doc): seq[Doc] =
  var kids: seq[Doc] = @[]
  for it in items:
    kids.add(f(it))
  result = kids
```

```nim
el("section", [cls("features")], docsOf(v.features, feature))
```

Se prefiere la genérica porque el ritual se escribe **una** vez y sirve para
cualquier `T -> Doc` (`feature`, `price`, los anchors de un `seq[NavLink]`):
el `let` intermedio queda encapsulado —adentro se itera el parámetro
`openArray`, no una ubicación alcanzada por un `ref`— y el call site queda
declarativo. La específica sólo gana cuando quieres que el nombre de dominio
cargue la intención en ese único lugar; si un tercer tipo necesita el mismo
loop, la genérica ya lo cubre sin escribir otro proc. El ejemplo la aplica
en `nav`, `home` y `pricing` (`examples/site/site.nim`).

## Qué entregás a cambio

- Nada de HTML editable por fuera del código: una diseñadora no abre un
  archivo y ve la página.
- Sin control de whitespace: la salida es una línea, salvo `raw("\n")`.
- El contexto de escape es disciplina del autor (`href()` sí, `attr("href")`
  no), con `ci/check_attrs.sh` como red.
- Más tokens por página que el HTML equivalente; a cambio, tipos reales
  sobre el markup.