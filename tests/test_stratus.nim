import std/[syncio, assertions, strutils]
import std/result
import std/http/httpmsg
import vessel
import stratus/http
import folio
import folio/doc
import stratus/assets
import folio/site
import folio/stratus
import ./harness

{.feature: "assumeSync".}

var g = newGraph()
let tags = newHttpTags()

proc freshExchange(): Exchange =
  let req = Request(meth: "GET", methodTag: TagId(0'u32), path: "/", query: "",
                    headers: newSeq[Header](), body: "", peer: "")
  result = newExchange(req, resolver(g), tags)

proc drive(s: Sealed; path: string): Exchange =
  let req = Request(meth: "GET", methodTag: TagId(0'u32), path: path, query: "",
                    headers: newSeq[Header](), body: "", peer: "")
  let x = newExchange(req, resolver(g), tags)
  s.dispatch(x)
  result = x

proc hasRoute(man: Manifest; path: string): bool =
  for r in man.routes:
    if r.path == path: return true
  result = false

# x.respond(doc) through the IntoResponse concept
let doc1 = el("p", [], doc.text("hola"))
let r1 = intoResponse(doc1)
eqInt(r1.status, 200, "intoResponse status")
eqStr(r1.headers.get("Content-Type"), "text/html; charset=utf-8",
      "intoResponse content type")
eqStr(r1.data, "<p>hola</p>", "intoResponse body")

let x1 = freshExchange()
x1.respond(el("p", [], doc.text("hi")))
check(x1.answered, "respond answers")
eqInt(x1.pending.status, 200, "respond status")
eqStr(x1.pending.data, "<p>hi</p>", "respond body")

# siteRouter: manifest carries sheets and the hashed asset
let siteAssets = Assets(
  items: @[Asset(name: "site.css", source: "tests/assets/site.css",
                 target: "site-0123abcd.css",
                 digest: "0123abcd0123abcd0123abcd0123abcd0123abcd0123abcd0123abcd0123abcd",
                 content: "body { color: red; }", cache: cpImmutable)],
  prefix: "/assets/")
let manifest = newSite(@[
  Sheet(path: "/", doc: el("h1", [], doc.text("Inicio"))),
  Sheet(path: "/precios", doc: el("h1", [], doc.text("Precios"))),
  Sheet(path: "/nosotros", doc: el("h1", [], doc.text("Nosotros")))],
  siteAssets, "dist")

let app = stratus(g).mount(siteRouter(manifest))
let sealed =
  case app.seal()
  of Ok(s): s
  of Err(e): raiseAssert("seal failed: " & $e)

let man = sealed.manifest
check(hasRoute(man, "/"), "manifest root")
check(hasRoute(man, "/precios"), "manifest precios")
check(hasRoute(man, "/nosotros"), "manifest nosotros")
check(hasRoute(man, "/assets/site-0123abcd.css"), "manifest asset")

let assetX = drive(sealed, "/assets/site-0123abcd.css")
eqInt(assetX.pending.status, 200, "asset status")
eqStr(assetX.pending.data, "body { color: red; }", "asset bytes")
eqStr(assetX.pending.headers.get("Content-Type"), "text/css; charset=utf-8",
      "asset content type")
eqStr(assetX.pending.headers.get("Cache-Control"),
      "public, max-age=31536000, immutable", "asset cache control")
eqStr(assetX.pending.headers.get("X-Content-Type-Options"), "nosniff",
      "asset nosniff")

let homeX = drive(sealed, "/")
eqInt(homeX.pending.status, 200, "home status")
check(homeX.pending.data.contains("<h1>Inicio</h1>"), "home body")
eqStr(homeX.pending.headers.get("Content-Type"), "text/html; charset=utf-8",
      "home content type")

# a root-mounted site's unmatched 404 ties with the App's own root
# fallback, and the first wins: problem+json (stratus router tie-break).
let missX = drive(sealed, "/nope")
eqInt(missX.pending.status, 404, "miss status")
eqStr(missX.pending.headers.get("Content-Type"), "application/problem+json",
      "miss uses the App root fallback")

# mounted on the App, siteFaults gives the site its HTML 404 page
var g2 = newGraph()
let app2 = stratus(g2).render(siteFaults()).mount(siteRouter(manifest))
let sealed2 =
  case app2.seal()
  of Ok(s): s
  of Err(e): raiseAssert("seal failed: " & $e)
let miss2 = drive(sealed2, "/nope")
eqInt(miss2.pending.status, 404, "site miss status")
check(miss2.pending.data.contains("Not Found"), "site miss title")
check(miss2.pending.headers.get("Content-Type").startsWith("text/html"),
      "site miss is html")

# content types by extension
eqStr(contentTypeOf("a.css"), "text/css; charset=utf-8", "ct css")
eqStr(contentTypeOf("a.JS"), "text/javascript; charset=utf-8", "ct js upper")
eqStr(contentTypeOf("a.wasm"), "application/wasm", "ct wasm")
eqStr(contentTypeOf("a.bin"), "application/octet-stream", "ct unknown")
eqStr(contentTypeOf("noext"), "application/octet-stream", "ct no ext")

# the Inertia shell as a Doc: same DOM contract as defaultRoot()
let ctx = RootContext(id: "app", entry: "/src/app.tsx", title: "Hola <x>",
                      url: "https://x.test/",
                      pageJson: "{\"a\":\"<b>\"}", nonce: "abc123")
let html = render(shell(ctx))
check(html.startsWith("<!doctype html>"), "shell doctype")
check(html.contains("<script data-page=\"app\" type=\"application/json\" nonce=\"abc123\">"),
      "shell page script")
check(html.contains("<div id=\"app\"></div>"), "shell mount div")
check(html.contains("<script type=\"module\" src=\"/src/app.tsx\" nonce=\"abc123\"></script>"),
      "shell entry script")
check(html.contains("<title>Hola &lt;x&gt;</title>"), "shell title escapes")
check(html.contains("{\"a\":\"\\u003cb>\"}"), "shell pageJson script-safe")
check(not html.contains("\"a\":\"<b>\""), "shell pageJson not raw")

let ctxNoNonce = RootContext(id: "app", entry: "/e.js", title: "T", url: "",
                             pageJson: "{}", nonce: "")
check(not render(shell(ctxNoNonce)).contains("nonce="), "shell nonce absent")

let hostile = RootContext(id: "a\"b", entry: "javascript:alert(1)", title: "T",
                          url: "", pageJson: "{}",
                          nonce: "x\"><script>")
let hh = render(shell(hostile))
check(hh.contains("data-page=\"a&quot;b\""), "hostile id in data-page")
check(hh.contains("id=\"a&quot;b\""), "hostile id in div")
check(hh.contains("src=\"#\""), "hostile entry neutralized")
check(not hh.contains("x\"><script>"), "hostile nonce escaped")
check(hh.contains("nonce=\"x&quot;&gt;&lt;script&gt;\""), "hostile nonce value")

eqStr(inertiaRoot().render(ctx), render(shell(ctx)), "inertiaRoot is shell")
let custom = docRoot(proc (c: RootContext): Doc {.closure.} =
  el("div", [], doc.text(c.id)))
eqStr(custom.render(ctx), "<div>app</div>", "docRoot renders the Doc")

# siteFaults: an Internal trace never reaches the client
let fr = siteFaults()
let x2 = freshExchange()
let resp500 = fr.render(x2, Fault(kind: Internal, trace: "SECRET-TRACE"))
eqInt(resp500.status, 500, "fault 500 status")
check(resp500.data.contains("Internal Server Error"), "fault 500 title")
check(not resp500.data.contains("SECRET-TRACE"), "fault 500 hides trace")
eqStr(resp500.headers.get("Content-Type"), "text/html; charset=utf-8",
      "fault content type")
let resp404 = fr.render(x2, notFound("/secreto"))
eqInt(resp404.status, 404, "fault 404 status")
check(resp404.data.contains("Not Found"), "fault 404 title")
check(resp404.data.contains("/secreto"), "fault 404 shows detail below 500")
let custom404 = siteFaults(el("p", [], doc.text("perdido")))
check(custom404.render(x2, notFound("/x")).data.contains("perdido"),
      "fault custom page")

# shell head parameter splices into <head>
let headDoc = el("meta", [attr("name", "generator"), attr("content", "folio")])
check(render(shell(ctx, headDoc)).contains("<meta name=\"generator\" content=\"folio\">"), "shell head splice")
eqStr(inertiaRoot(headDoc).render(ctx), render(shell(ctx, headDoc)), "inertiaRoot head")

# withRoot swaps the adapter shell
let ia = withRoot(inertia(entry = "/src/app.tsx"), inertiaRoot())
eqStr(ia.root.render(ctx), render(shell(ctx)), "withRoot uses inertiaRoot shell")

# duplicate sheet paths are a startup seal error, not a silent shadow
let dupSite = newSite(@[Sheet(path: "/", doc: el("h1", [], doc.text("a"))),
                        Sheet(path: "/", doc: el("h1", [], doc.text("b")))],
                      Assets(items: @[], prefix: "/assets/"), "dist")
let dup = stratus(newGraph()).mount(siteRouter(dupSite)).seal()
case dup
of Ok(s): check(false, "duplicate sheet path seals")
of Err(e): check(true, "duplicate sheet path fails seal")

# a prefix without its trailing slash registers the URL the pages link to
let oddAssets = Assets(
  items: @[Asset(name: "s.css", source: "tests/assets/site.css",
                 target: "s-1.css", content: "x")],
  prefix: "/assets")
eqStr(oddAssets.url("s.css"), "/assets/s-1.css", "url normalizes the prefix")
let oddSite = newSite(@[Sheet(path: "/", doc: el("h1", [], doc.text("x")))],
                      oddAssets, "dist")
let oddApp = stratus(newGraph()).mount(siteRouter(oddSite))
let oddSealed = case oddApp.seal()
  of Ok(s): s
  of Err(e): raiseAssert("seal failed: " & $e)
check(hasRoute(oddSealed.manifest, oddAssets.url("s.css")),
      "router registers the url the page links to")

# "/x" and "/x/" are one route in both terminals: the server must not see
# two routes where the writer writes one file
let slashSite = newSite(@[
  Sheet(path: "/precios/", doc: el("h1", [], doc.text("p")))],
  Assets(items: @[], prefix: "/assets/"), "dist")
eqStr(slashSite.sheets[0].path, "/precios", "newSite normalizes the route")
let slashApp = stratus(newGraph()).mount(siteRouter(slashSite))
let slashSealed = case slashApp.seal()
  of Ok(s): s
  of Err(e): raiseAssert("seal failed: " & $e)
check(hasRoute(slashSealed.manifest, "/precios"), "normalized route registered")
check(not hasRoute(slashSealed.manifest, "/precios/"), "no trailing-slash route")

# the canonical route also answers a trailing-slash request (the trie skips
# empty segments); the manifest just lists the canonical form
let slashX = drive(slashSealed, "/precios/")
eqInt(slashX.pending.status, 200, "trailing slash resolves to the route")
check(slashX.pending.data.contains("<h1>p</h1>"), "trailing slash body")

# a nested asset name is a multi-segment route, like its URL
let nestedAssets = Assets(
  items: @[Asset(name: "sub/i.svg", source: "x", target: "sub/i-1.svg",
                 content: "x")],
  prefix: "/assets/")
let nestedSite = newSite(@[Sheet(path: "/", doc: el("h1", [], doc.text("n")))],
                         nestedAssets, "dist")
let nestedApp = stratus(newGraph()).mount(siteRouter(nestedSite))
let nestedSealed = case nestedApp.seal()
  of Ok(s): s
  of Err(e): raiseAssert("seal failed: " & $e)
check(hasRoute(nestedSealed.manifest, "/assets/sub/i-1.svg"),
      "nested asset is a multi-segment route")

harness.finish()