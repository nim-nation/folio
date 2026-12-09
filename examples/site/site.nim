## The site: one file, two modes.
##
##   nimony c -r -d:folioStatic -p:src examples/site/site.nim                   # -> dist/
##   nimony c -r -p:src -p:../loam/src examples/site/site.nim                 # -> :8080
##
## Everything above the `when` is shared: types, views, data, assets, Site.
## The `when` only picks the terminal.
##
## Only `stratus` is from-imported: importing all of `stratus/http` would
## bring in its `text`/`empty` (Response helpers), which collide with
## folio's `text`/`empty` (Doc values) in every view in this module.
## See docs/adapters.md.

import std/[syncio, result, assertions]
import folio
import stratus/assets
import folio/site

import std/[envvars, strutils]

# Env config from the process environment only (PORT; see .env.example).
proc envPort(name: string, fallback: uint16): uint16 =
  let v = getEnv(name)
  if v.len == 0: return fallback
  try:
    result = parseInt(v).uint16
  except ErrorCode:
    echo "invalid ", name, ": ", v
    quit(1)

type
  NavLink* = object
    path*: string
    label*: string

  Nav* = object
    current*: string
    links*: seq[NavLink]

  Feature* = object
    title*, body*: string

  Price* = object
    name*, amount*, note*: string
    featured*: bool

  Chrome* = object          ## what a layout needs; every page embeds one
    title*, description*, css*: string
    year*: int
    nav*: Nav

  Home* = object
    chrome*: Chrome
    features*: seq[Feature]

  Pricing* = object
    chrome*: Chrome
    prices*: seq[Price]
    note*: string

  About* = object
    chrome*: Chrome
    body*: string

# ------------------------------------------------------------- loop helper --
# The generic loop ritual, preferred over a named loop per type
# (docs/views.md, "Versión genérica").

proc docsOf*[T](items: openArray[T]; f: proc (v: T): Doc): seq[Doc] =
  var kids: seq[Doc] = @[]
  for it in items:
    kids.add(f(it))
  result = kids

# ------------------------------------------------------------- components --

proc anchor*(l: NavLink): Doc =
  el("a", [href(l.path)], text(l.label))

proc nav*(v: Nav): Doc =
  el("nav", [cls("nav"), data("current", v.current)], docsOf(v.links, anchor))

proc feature*(v: Feature): Doc =
  el("article", [cls("feature")],
     el("h3", [], text(v.title)),
     el("p", [], text(v.body)))

proc price*(v: Price): Doc =
  let kind = if v.featured: "price price--featured" else: "price"
  el("article", [cls(kind)],
     el("h2", [], text(v.name)),
     el("p", [cls("amount")], text(v.amount)),
     el("p", [cls("note")], text(v.note)))

# ----------------------------------------------------------------- layouts --

proc base*(c: Chrome; content: Doc = empty): Doc =
  ## The skeleton.
  let main =
    if content.isEmpty:
      el("main", [cls("empty")],
         el("p", [], text("Esta página todavía no tiene contenido.")))
    else:
      content
  doc(
    raw("<!doctype html>"),
    el("html", [attr("lang", "es")],
       el("head", [],
          el("meta", [attr("charset", "utf-8")]),
          el("meta", [attr("name", "viewport"),
                      attr("content", "width=device-width, initial-scale=1")]),
          el("title", [], text(c.title)),
          el("meta", [attr("name", "description"),
                      attr("content", c.description)]),
          el("link", [attr("rel", "stylesheet"), href(c.css)])),
       el("body", [],
          main,
          el("footer", [], text("© " & $c.year & " Acme S.A.")))))

proc marketing*(c: Chrome; hero: Doc = empty; body: Doc = empty): Doc =
  ## Extending a layout is a call. Two slots with defaults, as templates had.
  let h =
    if hero.isEmpty: el("header", [cls("hero")], el("h1", [], text(c.title)))
    else: hero
  let b =
    if body.isEmpty: el("p", [], text(c.description))
    else: body
  base(c, content = doc(nav(c.nav), h, el("main", [], b)))

# ------------------------------------------------------------------ pages --

proc home*(v: Home): Doc =
  marketing(v.chrome,
    hero = el("header", [cls("hero")],
              el("h1", [], text(v.chrome.title)),
              el("p", [], text(v.chrome.description)),
              el("a", [cls("cta"), href("/precios")], text("Ver precios"))),
    body = el("section", [cls("features")], docsOf(v.features, feature)))

proc pricing*(v: Pricing): Doc =
  marketing(v.chrome,
    hero = el("header", [cls("hero")],
              el("h1", [], text("Precios")),
              el("p", [], text("Sin sorpresas."))),
    body = doc(el("section", [cls("prices")], docsOf(v.prices, price)),
               el("p", [cls("note")], text(v.note))))

proc about*(v: About): Doc =
  marketing(v.chrome,
    hero = el("header", [cls("hero")], el("h1", [], text("Nosotros"))),
    body = el("p", [], text(v.body)))

# ------------------------------------------------------------------- data --

# Every route, once: the nav and the `Site` read the same constants, so a
# path is spelled in exactly one place. Only the view differs per route.
const
  pHome* = "/"
  pPricing* = "/precios"
  pAbout* = "/nosotros"

proc routes*(): seq[NavLink] =
  @[NavLink(path: pHome, label: "Inicio"),
    NavLink(path: pPricing, label: "Precios"),
    NavLink(path: pAbout, label: "Nosotros")]

proc homeData*(css: string): Home =
  Home(chrome: Chrome(title: "Hojas que se sirven rápido",
                      description: "Landing pages compiladas, sin runtime.",
                      css: css, year: 2026, nav: Nav(current: "home", links: routes())),
       features: @[
         Feature(title: "Compilado", body: "El HTML se chequea contra el tipo."),
         Feature(title: "Estático", body: "writeSite escribe dist/ y listo.")])

proc pricingData*(css: string): Pricing =
  Pricing(chrome: Chrome(title: "Precios", description: "Tres planes, sin letra chica.",
                         css: css, year: 2026, nav: Nav(current: "precios", links: routes())),
          prices: @[
            Price(name: "Solo", amount: "$0", note: "Una landing", featured: false),
            Price(name: "Pro", amount: "$12", note: "Todo el sitio", featured: true)],
          note: "Los precios no incluyen impuestos.")

proc aboutData*(css: string): About =
  About(chrome: Chrome(title: "Nosotros", description: "Gente y hojas.",
                       css: css, year: 2026, nav: Nav(current: "nosotros", links: routes())),
        body: "Somos un estudio chico.")

# ------------------------------------------------------------------- site --

proc site*(): Site =
  ## One value: routes + assets + out dir. Both modes consume it, so
  ## "examples/site/assets", "site.css" and "dist" are written exactly once.
  let assets = case assetsOf("examples/site/assets", @["site.css"])
    of Ok(a): a
    of Err(e): raiseAssert("assets: " & $e)
  let css = assets.url("site.css")
  result = newSite(
    sheets = @[Sheet(path: pHome, doc: home(homeData(css))),
               Sheet(path: pPricing, doc: pricing(pricingData(css))),
               Sheet(path: pAbout, doc: about(aboutData(css)))],
    assets = assets,
    outDir = "dist")

# ------------------------------------------------------------------ modes --

when defined(folioStatic):
  import folio/build
  let report = writeSite(site())
  case report
  of Ok(r):
    echo "wrote ", r.files.len, " files, ", r.bytes, " bytes"
    if r.removed.len > 0:
      echo "pruned ", r.removed.len, " stale files"
  of Err(e): quit("build: " & $e)   # non-zero: a failed build is not a run
else:
  import std/logging
  import vessel
  from stratus/http import stratus
  import stratus/serve
  import folio/stratus

  let port = envPort("PORT", 8080'u16)
  let app = stratus(newGraph()).mount(siteRouter(site()))

  proc serve() {.passive, raises.} =
    info("folio site on ", port)
    run(app, defaultConfig(port))

  try:
    serve()
  except:
    echo "server failed"
