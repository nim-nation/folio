# folio — adapters

## staticView

```nim
x.respond(staticView(home, data))     # Doc -> text/html
```

`Doc` implementa `IntoResponse` en `folio/stratus`, así que el terminal es el
de siempre. `staticView` es un template de una línea (`render(data)`): existe
para que el call site diga el modo.

## Inertia

`folio` no importa Inertia. `dynamicView` es de la app, o de `breeze`:

```nim
# app/inertia_bridge.nim
import stratus, jot
proc dynamicView*[T](component: string; data: T): Page =
  page(component).put("data", data)
```

La razón es que no son el mismo artefacto: `home` es un `.html` compilado a un
`Doc`; `"Home"` es un componente del cliente con props JSON.

## El shell de Inertia

`RootTemplate` es la costura que `stratus` dejó abierta. Si querés que el shell
sea un archivo en vez de un proc con `&`, alcanza con:

```nim
type Shell = object
  id, title, entry, nonce: string
  pageJson: Doc

view shell(Shell, "shells/app.html")

proc appShell(): RootTemplate =
  rootTemplate(proc (ctx: RootContext): string {.closure.} =
    render(shell(Shell(id: ctx.id, title: ctx.title,
                       entry: ctx.entry, nonce: ctx.nonce,
                       pageJson: raw(ctx.pageJson)))))
```

`raw` es correcto acá: Inertia ya serializó y sanitizó el JSON.

## Servir un manifest

```nim
let app = stratus(newGraph())
  .mount("/", mountSheets(routes(), site(css)))
```

`mountSheets` vive en `folio/stratus`: un handler por `Sheet`, cerrando sobre
su `Doc`. El mismo manifest lo escribe `writeSite`.