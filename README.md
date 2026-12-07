# folio

Plantillas HTML para **Nimony 0.6.5**, compiladas, con contrato tipado y escape
contextual. Una página es un valor; `folio` la escribe.

`folio` es agnóstico: el core sólo conoce `std` y produce `Doc`s. El servidor,
el sitio estático y los assets son adapters que viven en el mismo paquete y
nunca contaminan el core (`ci/check_layering.sh` lo prueba).

## Quick start

```nim
# site.nim — el contrato y la declaración, en el mismo lugar
import folio

type
  Base* = ref object of RootObj
    title*: string
  Home* = ref object of Base
    features*: seq[string]

view base(Base, "layouts/base.html")      # lleva {% slot content %}
view home(Home, "pages/home.html")        # extiende base

let data = Home(title: "Hola", features: @["tipado", "estático"])
```

```html
<!-- layouts/base.html -->
<!doctype html>
<html><head><title>{{ v.title }}</title></head>
<body>
  {% slot content %}<p>sin contenido</p>{% end slot %}
</body></html>
```

```html
<!-- pages/home.html -->
{% extends base %}
{% block content %}
  <h1>{{ v.title }}</h1>
  {% for f in v.features %}<li>{{ f }}</li>{% end for %}
{% end block %}
```

```nim
# main.nim — el terminal es el de siempre
import folio, folio/stratus
x.respond(staticView(home, data))        # text/html
```

```nim
# build.nim — el mismo Doc, a disco
import folio/build
discard writeSite("dist", @[
  Sheet(path: "/", doc: staticView(home, data))])
```

## Superficie

| Símbolo | Qué hace |
|---|---|
| `view name(Type, "file.html")` | compila el archivo a `proc name*(v: Type): Doc` |
| `staticView(view, data)` | el terminal estático: un `Doc` |
| `{{ expr }}` | expresión Nim; el contexto decide el escape |
| `{% if %}` / `{% elif %}` / `{% else %}` / `{% end if %}` | control |
| `{% for x in xs %}` / `{% end for %}` | control |
| `{% let x = expr %}` | binding local |
| `{% extends symbol %}` | herencia tipada (`Type = ref object of Base`) |
| `{% slot name %}` / `{% end slot %}` | agujero con default; es un parámetro |
| `{% block name %}` / `{% end block %}` | relleno de un slot del padre |
| `<Tag .../>` / `<Tag>…</Tag>` | componente: un proc importado |
| `writeSite(dir, sheets, assets)` | escribe rutas → `index.html` |
| `assetsOf(dir, names)` | lee, hashea (sha256) y devuelve URLs |
| `Doc` | `IntoResponse`: `x.respond(doc)` |

## Qué no hace

No hay parser en runtime, ni contexto global, ni `include`, ni reflexión.
`{% %}` no se permite dentro de valores de atributo. `<script>` no interpola
JS: los datos van en `data-*` o en `<script type="application/json">`.
Inertia no aparece: `dynamicView` es de la app o de `breeze`, no de `folio`.

## Estado

v0.1: Doc + render contextual, parser, plugin NIF, `folio/stratus`,
`folio/build`, `folio/assets`, ejemplo en [examples/site](examples/site).
Tests: `./run-tests.sh`; capas: `./ci/check_layering.sh`.

## Documentación

- [docs/design.md](docs/design.md) — las decisiones y sus porqués.
- [docs/template-reference.md](docs/template-reference.md) — la gramática.
- [docs/escaping.md](docs/escaping.md) — los contextos y qué es error.
- [docs/adapters.md](docs/adapters.md) — `staticView`, Inertia y el shell.