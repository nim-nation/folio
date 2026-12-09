# folio — adapters

El core no conoce HTTP ni disco. Un `Site` (rutas + assets + `outDir`) es el
contrato completo, y lo consumen dos terminales: `writeSite` para generar, y
`siteRouter` para servir. Lo de abajo son líneas del ejemplo
(`examples/site/site.nim`) y de los tests, tal como compilan.

## El valor único

```nim
when defined(folioStatic):
  import folio/build
  let report = writeSite(site())
```

```nim
let app = stratus(newGraph()).mount(siteRouter(site()))
```

Mismo `site()`, dos modos, elegidos por `-d:folioStatic`. Con el define, el
programa ni siquiera importa stratus ni loam: compila sin
`-p:../loam/src` y no linkea un servidor HTTP.

## Servir

`folio/stratus` convierte un `Doc` en un `View` y `IntoResponse` lo
mantiene, así que `respond` es el terminal de siempre — el mismo que usa
Inertia:

```nim
x.respond(sheet.doc)        # equivale a x.respond(view(sheet.doc))
```

`siteRouter(site)` devuelve un grupo: un GET por hoja y, si hay assets, el
router de assets de stratus (`staticRouter`) con el prefijo por defecto
(`/assets/` normaliza a `/assets`). Se monta con `mount(sub)`; nunca
`mount("/", …)`.

Las rutas duplicadas no son un problema silencioso: `seal()` las reporta
como error de arranque, y `writeSite` devuelve `BuildError` con
`"duplicate output path"` (dos sheets —o dos assets— al mismo archivo).

Las rutas tienen una sola ortografía: `normalizeRoute` quita la barra final
(`/precios/` → `/precios`) y la aplican `newSite` y los dos terminales, así
que `seal()` no ve dos rutas donde `writeSite` escribe un solo archivo. Un
request a `/precios/` igual resuelve (el trie de stratus ignora los
segmentos vacíos), pero la forma canónica es la que aparece en el manifiesto,
en `sheetFile` y en los links del ejemplo (`routes()`).

`s.assets.prefix` también se normaliza (`assetPrefix`): `/assets`,
`assets`, `/assets/` y `//assets//` son `/assets/`, y `assetUrl` es el
único lugar que arma la ruta pública. La URL que enlaza una página y la ruta
que registra el router no pueden discrepar, ni siquiera si el prefijo se
escribió sin su barra final.

### El choque `text`/`empty`

`stratus/http` exporta `text(s, status)` y `empty(status)` (Response); folio
exporta `text(...)` y `empty` (Doc). Un módulo que importa ambos deja
`text(...)` ambiguo en todo el archivo. Dos salidas, ambas en el repo:

- importar sólo lo que se necesita: `from stratus/http import stratus`
  (así lo hace el ejemplo), o
- calificar lo de folio: `doc.text(...)` / `doc.empty`, importando
  `folio/doc` (así lo hacen `folio/stratus` y `tests/test_stratus.nim`).

## Assets

El valor vive en `stratus/assets` (solo std; folio no tiene un módulo de
assets propio): un solo loader y un solo hash para folio y para los bundles
de Inertia. `assetsOf` (con los defaults de folio: `nmHashed`, `/assets/`)
lee cada archivo una vez, lo hashea (sha256, primeros 8 hex) y guarda los
bytes en `Asset.content`. Esos bytes son los únicos que existen:
`writeSite` los escribe y `siteRouter` los sirve, así que hash, disco y HTTP
no pueden discrepar; y editar el CSS no requiere recompilar (se relee al
arrancar, la URL cambia sola).

El servidor responde en memoria (sin abrir el archivo por request) con:

- `Content-Type` por extensión (`contentTypeOf`): css, js, json, svg,
  fuentes, wasm…; desconocido ⇒ `application/octet-stream`, nunca HTML.
- `Cache-Control: public, max-age=31536000, immutable` — seguro porque el
  nombre lleva el hash: si cambia un byte, cambia la URL.
- `ETag: W/"<sha256>"` y `304` ante `If-None-Match` (también en un asset
  immutable: el cliente puede revalidar un reload forzado).
- `HEAD` responde como la GET (sin body, que lo suprime el runtime).
- `X-Content-Type-Options: nosniff`.

Un nombre de asset es relativo y route-safe (`[A-Za-z0-9._-]`, sin
segmentos vacíos ni `..`): `assetsOf` devuelve `Err` con un nombre
inválido (`logo (1).png`, `icon@2x.svg`), porque no hay URL-encoding en el
router. Los dotfiles (`.DS_Store`) tampoco se sirven.

Techo conocido: 8 hex chars = 32 bits de hash. Con un puñado de assets la
probabilidad de colisión es despreciable; si algún día un sitio declara
miles, se ensancha el corte del digest en `assetsOf` (es el único lugar) —
con `immutable`, una colisión cachearía los bytes equivocados para siempre.

El serving es de stratus (`stratus/http/assets`): una GET por archivo, sin
directorios ni parseo de paths, así que no hay superficie de traversal. El
grupo de assets monta su propio `problemJson`, así que un asset faltante es
un 404 de protocolo y no una página HTML. `writeSite` sigue siendo de folio.

`writeSite` es dueño de lo que escribió: deja un `.folio-manifest` en
`outDir` con los archivos de la última corrida y, en la siguiente, borra los
que ya no produce (el asset hasheado cuyo contenido cambió, la página que se
movió) y los directorios que quedaron vacíos. Un archivo que el writer nunca
reclamó no se toca: podés tener lo tuyo al lado de lo generado. `BuildReport`
trae `files`, `removed` y `bytes`.

## Inertia: el shell como Doc

`folio/stratus` ofrece el shell de Inertia construido con el DSL: `shell(ctx)`
es el `Doc`, `inertiaRoot(head)` lo envuelve como `RootTemplate` para
`withRoot`, y `docRoot(f)` acepta cualquier renderer `RootContext -> Doc`
para quien quiera el shell entero. Del test:

```nim
eqStr(inertiaRoot().render(ctx), render(shell(ctx)), "inertiaRoot is shell")
```

```nim
let custom = docRoot(proc (c: RootContext): Doc {.closure.} =
  el("div", [], doc.text(c.id)))
```

```nim
let ia = withRoot(inertia(entry = "/src/app.tsx"), inertiaRoot())
eqStr(ia.root.render(ctx), render(shell(ctx)), "withRoot uses inertiaRoot shell")
```

Qué constructor va con cada campo de `RootContext` (el contrato DOM es el
mismo que el shell por defecto de stratus):

| Campo | Constructor | Por qué |
|---|---|---|
| `id` | `attr("data-page", id)`, `attr("id", id)` | texto, como el escape HTML de stratus |
| `entry` | `src(entry)` | URL: filtra `javascript:`/`data:`; el atributo de un `<script>` es `src`, no `href` |
| `title` | `text(title)` | texto |
| `pageJson` | `jsonScript(pageJson)` | ya viene script-safe; re-aplicarlo es idempotente. Nunca `text()`: escaparía el JSON |
| `nonce` | `attr("nonce", nonce)` en los dos `script`, sólo si no está vacío | igual que el default |
| `styles` | `for s in ctx.styles: el("link", [attr("rel", "stylesheet"), href(s)])` | el CSS que sirve el adapter; un shell propio que no lo linkee pierde el build |
| `url` | sin uso por defecto | un canonical va con `docRoot` y `href(ctx.url)` |
| `head` (parámetro) | un `Doc` más en el `<head>` | `empty` no rinde nada |

## Faults HTML

`siteFaults()` es un `FaultRenderer` construido con `viewFaults` (el mismo
seam que usa la página `Error` de Inertia): el título siempre, el detalle
sólo si el status es < 500; el trace de un fault `Internal` nunca llega al
cliente. `siteFaults(page)` usa tu página en vez de la default
(`defaultFaultPage`).

Dónde montarlo importa: `fallbackIndex` de stratus elige el prefijo más largo
y en empate gana el primero, así que un grupo en la raíz empata con el
fallback raíz del `App` y pierde — el 404 sin ruta sale `application/problem+JSON`
aunque el grupo tenga `.render(siteFaults())`. Para un sitio en la raíz,
montá el renderer en el `App` (del test):

```nim
let app2 = stratus(g2).render(siteFaults()).mount(siteRouter(manifest))
```

Montar un renderer explícito marca `rendererSet`, que es exactamente lo que
detiene al bridge de faults de Inertia en ese subárbol.