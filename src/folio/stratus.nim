## folio/stratus — the only module that knows HTTP.
##
## A Doc is a View, so the terminal is the one the stack already has:
## `x.respond(doc)`. There is no second verb and no adapter in the handler.
## `siteRouter` mounts a whole `Site` (sheets + content-hashed assets) as one
## group; the serving of the assets is stratus's (`staticRouter`), so folio
## keeps the naming and stratus owns Content-Type, cache and ETag.

import stratus/http
import ./doc
import ./attrs
import ./site

export assetHandler
export contentTypeOf

proc view*(d: Doc): View =
  ## The page as a value. `server` and the Inertia shell share the same
  ## terminal: `x.respond(view)`.
  result = document(render(d))

proc htmlResponse*(d: Doc; status = 200): Response =
  ## A UTF-8 HTML body. The Doc has already escaped every value it carries.
  result = document(render(d), status).intoResponse()

proc intoResponse*(d: Doc): Response =
  result = d.view().intoResponse()

proc sheetHandler*(sheet: Sheet): Handler =
  ## A factory, not a loop closure: the parameter is a fresh location per
  ## call, so every route keeps its own Doc. Capturing the loop variable
  ## would leave every handler pointing at the last sheet.
  result = proc (x: Exchange) {.passive, closure.} =
    x.respond(sheet.doc)

# ------------------------------------------------------------------- faults --

proc defaultFaultPage*(f: Fault): Doc =
  ## The HTML fault page: the title always, the detail only below 500. An
  ## Internal fault's trace never reaches the client.
  let detail = if statusOf(f) < 500: detailOf(f) else: ""
  var bodyKids: seq[Doc] = @[el("h1", [], doc.text(titleOf(f)))]
  if detail.len > 0:
    bodyKids.add el("p", [], doc.text(detail))
  result = doc(
    raw("<!doctype html>"),
    el("html", [attr("lang", "en")],
       el("head", [], el("title", [], doc.text(titleOf(f)))),
       el("body", [], bodyKids)))

proc siteFaults*(page: Doc = doc.empty): FaultRenderer =
  ## An HTML fault renderer for a site, so a 404 is a page and not
  ## `application/problem+json`. Pass your own page to own the look. Mount it
  ## with `.render(siteFaults())`; mounting sets `rendererSet`, which stops
  ## the Inertia fault bridge from overwriting it.
  result = viewFaults(proc (x: Exchange; f: Fault): View {.closure.} =
    let d = if page.isEmpty: defaultFaultPage(f) else: page
    result = document(render(d), statusOf(f)))

# ------------------------------------------------------------------- assets --

proc assetResponse*(a: Asset): Response =
  ## The bytes that were hashed, with the policy the asset carries.
  ## `assetsOf` names with the content hash, so its assets are `immutable`.
  result = assetBody(a)

proc siteRouter*(s: Site): Router =
  ## The whole site as one group: one GET per sheet, and the declared assets
  ## under their prefix through stratus's static router. For an HTML 404 page
  ## on a root-mounted site, render `siteFaults()` on the App: a root group's
  ## own fallback ties with the App's and loses (docs/adapters.md). Never
  ## `mount("/", ...)` a site: mount the group.
  result = group("")
  let sheets = s.sheets
  for sh in sheets:
    result = result.get(normalizeRoute(sh.path), sheetHandler(sh))
  if s.assets.count() > 0:
    result = result.mount(staticRouter(s.assets))

# --------------------------------------------------------------- inertia shell --

proc shell*(ctx: RootContext; head: Doc = doc.empty): Doc =
  ## The Inertia shell as a Doc. Same DOM contract as stratus's
  ## `defaultRoot()`: the data-page JSON script, the mount div, the module
  ## entry. `pageJson` arrives script-safe from `shellHtml`; `jsonScript`
  ## only rewrites `<`, so applying it again is idempotent. Never `text()`:
  ## that would HTML-escape the JSON and break the page.
  var pageAttrs: seq[Attr] = @[attr("data-page", ctx.id),
                               attr("type", "application/json")]
  var entryAttrs: seq[Attr] = @[attr("type", "module"), src(ctx.entry)]
  if ctx.nonce.len > 0:
    pageAttrs.add attr("nonce", ctx.nonce)
    entryAttrs.add attr("nonce", ctx.nonce)
  var links: seq[Doc] = @[]
  for style in ctx.styles:
    links.add el("link", [attr("rel", "stylesheet"), href(style)])
  result = doc(
    raw("<!doctype html>"),
    el("html", [attr("lang", "en")],
       el("head", [],
          el("meta", [attr("charset", "utf-8")]),
          el("meta", [attr("name", "viewport"),
                      attr("content", "width=device-width, initial-scale=1")]),
          el("title", [], doc.text(ctx.title)),
          doc(links),
          head),
       el("body", [],
          el("script", pageAttrs, jsonScript(ctx.pageJson)),
          el("div", [attr("id", ctx.id)]),
          el("script", entryAttrs))))

proc inertiaRoot*(head: Doc = doc.empty): RootTemplate =
  ## The bridge: a RootTemplate whose shell is a Doc. Use with `withRoot()`.
  let extra = head
  result = rootTemplate(proc (ctx: RootContext): string {.closure.} =
    result = render(shell(ctx, extra)))

proc docRoot*(f: proc (ctx: RootContext): Doc {.closure.}): RootTemplate =
  ## A RootTemplate from any Doc renderer: the app owns the shell entirely.
  result = rootTemplate(proc (ctx: RootContext): string {.closure.} =
    result = render(f(ctx)))