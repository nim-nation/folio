## folio/stratus — the only module that knows HTTP.
##
## A Doc is `IntoResponse`, so the terminal is the one the stack already has:
## `x.respond(doc)`. There is no second verb and no adapter in the handler.
## `siteRouter` mounts a whole `Site` (sheets + content-hashed assets) as one
## group; stratus has no static serving, so folio registers one route per
## hashed asset and serves the exact bytes that were hashed.

import std/strutils
import stratus/http
import ./doc
import ./attrs
import ./site
import ./assets

proc htmlResponse*(d: Doc; status = 200): Response =
  ## A UTF-8 HTML body. The Doc has already escaped every value it carries.
  result = text(render(d), status)
  result.setHeader("Content-Type", "text/html; charset=utf-8")

proc intoResponse*(d: Doc): Response =
  result = htmlResponse(d)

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
  result = renderer(proc (x: Exchange; f: Fault): Response {.closure.} =
    let d = if page.isEmpty: defaultFaultPage(f) else: page
    result = htmlResponse(d, statusOf(f)))

# ------------------------------------------------------------------- assets --

func contentTypeOf*(name: string): string =
  ## By extension, lowercased. Unknown is octet-stream — never text/html.
  result = "application/octet-stream"
  var dot = -1
  for i, c in name:
    if c == '.': dot = i
  if dot < 0: return
  let ext = toLowerAscii(name[dot + 1 .. ^1])
  case ext
  of "css": result = "text/css; charset=utf-8"
  of "js", "mjs": result = "text/javascript; charset=utf-8"
  of "json", "map": result = "application/json; charset=utf-8"
  of "svg": result = "image/svg+xml"
  of "png": result = "image/png"
  of "jpg", "jpeg": result = "image/jpeg"
  of "gif": result = "image/gif"
  of "webp": result = "image/webp"
  of "avif": result = "image/avif"
  of "ico": result = "image/x-icon"
  of "woff": result = "font/woff"
  of "woff2": result = "font/woff2"
  of "ttf": result = "font/ttf"
  of "otf": result = "font/otf"
  of "txt": result = "text/plain; charset=utf-8"
  of "html": result = "text/html; charset=utf-8"
  of "xml": result = "application/xml; charset=utf-8"
  of "wasm": result = "application/wasm"
  of "pdf": result = "application/pdf"
  of "mp4": result = "video/mp4"
  of "webm": result = "video/webm"
  else: discard

proc assetResponse*(a: Asset): Response =
  ## The hashed bytes, with immutable caching: safe because the file name
  ## carries the content hash, so a changed byte changes the URL.
  result = Response(status: 200, headers: newSeq[Header](), body: bkBytes,
                    data: a.content)
  result.setHeader("Content-Type", contentTypeOf(a.target))
  result.setHeader("Cache-Control", "public, max-age=31536000, immutable")
  result.setHeader("X-Content-Type-Options", "nosniff")

proc assetHandler*(a: Asset): Handler =
  ## A factory like sheetHandler: each route owns its Asset.
  result = proc (x: Exchange) {.passive, closure.} =
    x.respond(assetResponse(a))

proc siteRouter*(s: Site): Router =
  ## The whole site as one group: one GET per sheet, and one GET per
  ## content-hashed asset under `s.assets.prefix`. For an HTML 404 page on
  ## a root-mounted site, render `siteFaults()` on the App: a root group's
  ## own fallback ties with the App's and loses (docs/adapters.md). Never
  ## `mount("/", ...)` a site: mount the group.
  result = group("")
  let sheets = s.sheets
  for sh in sheets:
    result = result.get(normalizeRoute(sh.path), sheetHandler(sh))
  if s.assets.count() > 0:
    # `group` normalizes "/assets/" to "/assets" and the GET adds "/", so the
    # registered path is exactly `assetUrl` — the path the pages link to.
    var assetGroup = group(assetPrefix(s.assets.prefix))
    let items = s.assets.items
    for a in items:
      assetGroup = assetGroup.get("/" & a.target, assetHandler(a))
    result = result.mount(assetGroup)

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
  result = doc(
    raw("<!doctype html>"),
    el("html", [attr("lang", "en")],
       el("head", [],
          el("meta", [attr("charset", "utf-8")]),
          el("meta", [attr("name", "viewport"),
                      attr("content", "width=device-width, initial-scale=1")]),
          el("title", [], doc.text(ctx.title)),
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