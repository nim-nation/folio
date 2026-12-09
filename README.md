# folio

Vistas HTML tipadas para **Nimony 0.6.5**, compiladas. Una página es un
valor `Doc`; una vista es un proc `proc nombre(v: Tipo): Doc`. No hay
archivos de plantilla, ni parser, ni plugin: el chequeo de tipos es el del
compilador en el call site.

`folio` es agnóstico: el core sólo conoce `std` y produce `Doc`s. El sitio
es un valor `Site` (rutas + assets + `outDir`) que consumen dos terminales:
`writeSite(site)` escribe `dist/` y `siteRouter(site)` monta las rutas y los
assets en stratus. Ningún literal se declara dos veces.

## Quick start

```nim
# tests/test_tags.nim — la misma vista, con los helpers en vez de `el`
type Nav = object
  current: string

proc nav*(v: Nav): Doc =
  nav([cls("nav"), data("current", v.current)],
     a([href("/")], text("Inicio")),
     a([href("/precios")], text("Precios")),
     a([href("/nosotros")], text("Nosotros")))
```

```nim
# el mismo archivo, dos modos
when defined(folioStatic):
  import folio/build
  let report = writeSite(site())
```

```nim
# sin -d:folioStatic: el mismo Site, servido
let app = stratus(newGraph()).mount(siteRouter(site()))
```

Un layout es un proc con parámetros `Doc` (`content`, `hero`, `body`); el
default es `empty` y se detecta con `isEmpty`. Datos: procs `*Data(css)`
junto a cada página, como en el ejemplo.

## Superficie

| Símbolo | Qué hace |
|---|---|
| `tag(attrs, kids...)` | elemento HTML estándar (`p`, `a`, `divTag`, `img`, …) |
| `el(tag, attrs, kids...)` | fallback para custom elements, tags obsoletos o dinámicos |
| `doc(kids...)` | fragmento: cuerpo de un slot, de una página |
| `text(s/int/float/bool/char)` | valor escapado como texto |
| `url(s)` / `css(s)` / `jsonScript(s)` / `raw(s)` | el contexto, en el constructor |
| `href` `src` `action` `formAction` `cite` `poster` | atributos URL (filtran el esquema) |
| `style` | atributo CSS (allowlist) |
| `cls` `id` `data` `aria` | atributos de texto, escritos una vez |
| `attr(name, value)` / `attr(name)` / `attrRaw` | genéricos: texto, bare, verbatim |
| `withAttrs(d, attrs)` | atributos sobre un `Doc` ya construido |
| `empty` / `isEmpty` / `hasContent` / `&` | identidad de composición, "slot sin rellenar", "¿rinde algo?" |
| `render(d)` / `$d` | HTML en una pasada |
| `Sheet{path, doc}` / `Site` / `newSite(sheets, assets, outDir)` | el manifiesto |
| `writeSite(site)` | rutas → `index.html` bajo `outDir` + assets, podando lo de la corrida anterior |
| `assetsOf(dir, names)` | lee, hashea (sha256[:8]) y conserva los bytes (valor en `stratus/assets`) |
| `siteRouter(site)` | grupo stratus: rutas + assets hasheados (serving en `stratus/http/assets`) |
| `x.respond(doc)` | `Doc` se convierte en `View` (`view(d)`, en `folio/stratus`) |
| `shell(ctx)` / `inertiaRoot()` / `docRoot(f)` | el shell de Inertia como `Doc` |
| `siteFaults(page)` | renderer de faults HTML (404 de sitio) |

Nota de nombres: `stratus/http` exporta `text`/`empty` de Response y folio
los de Doc; un módulo que importa ambos califica (`doc.text(...)`) o importa
sólo lo que necesita. Ver [docs/adapters.md](docs/adapters.md).

`assetsOf`/`Assets` no están en `folio`: importá `stratus/assets`
explícitamente (folio no re-exporta la API de stratus). `import folio` sigue
siendo std-only y no arrastra el kernel HTTP.

`import folio` también trae los ~115 helpers de tags (`p`, `a`, `link`, …)
a la resolución de sobrecargas. Como es por firma, una `let` local con ese
nombre y un proc homónimo de otra firma conviven con el helper (ver
`tests/test_tags.nim`); el choque real es una sobrecarga con la misma firma
`(attrs, kids)`, que el compilador marca ambigua. La salida es renombrar o
calificar: `import folio/elements as elements` y `elements.link([])`.

Los tags que chocan con palabras clave de Nim llevan sufijo `Tag`
(`divTag`, `objectTag`, `templateTag`, `varTag`). `style`, `cite` y `data`
existen como atributo y como elemento; el primer argumento elige la
sobrecarga. `svg` y `math` también tienen helper; sus hijos internos siguen
por `el`.

## Qué no hace

No hay parser de plantillas ni runtime: todo es Nim tipado, compilado. No
hay HTML editable por diseñadoras (todo es código), ni control de whitespace
en la salida (una línea, salvo `raw("\n")`). El contexto de escape lo elige
quien escribe la vista: `attr("href", v)` escapa como texto — `href(v)` es la
forma correcta y `ci/check_attrs.sh` rechaza la otra. Un `<script>` JS con
hijos `text()` ya no es error de compilación: es convención (datos en
`data-*` o en `<script type="application/json">`).

## Estado

v0.4: `Doc` + DSL `el`/`doc` + helpers de tags HTML, vocabulario de
atributos, `Site` único, writer estático, adapter stratus completo (rutas,
serving delegado en `stratus/http/assets`, shell Inertia, faults HTML) y
`Doc` convertido a `View` (`view(d)`). Los assets son de `stratus/assets`:
folio no tiene módulo propio. Ejemplo de un archivo dos modos en
[examples/site](examples/site) y ejemplo de sólo tags en
[examples/tags](examples/tags). Tests: `./run-tests.sh`; todo el gate:
`./ci/check.sh`.

## Documentación

- [docs/design.md](docs/design.md) — las decisiones y sus porqués.
- [docs/views.md](docs/views.md) — cómo se escribe una vista.
- [docs/escaping.md](docs/escaping.md) — qué constructor usar dónde.
- [docs/adapters.md](docs/adapters.md) — `Site`, assets, Inertia y faults.
- [skills/folio-html-tags/SKILL.md](skills/folio-html-tags/SKILL.md) — skill de uso de los helpers de HTML.