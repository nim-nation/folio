## The site: one type per layer, one declaration per view, one list of pages.
## `main` and `build` both import this module; neither owns the content.

import folio
import folio/build

type
  # components: plain values, passed by tag
  Nav* = object
    current*: string
    css*: string

  Feature* = object
    title*: string
    body*: string

  Price* = object
    name*, amount*, note*: string
    featured*: bool

  # layouts: inheritable skeletons
  Base* = ref object of RootObj
    title*: string
    description*: string
    css*: string
    year*: int

  Marketing* = ref object of Base
    nav*: Nav

  # pages: each adds only what it owns
  Home* = ref object of Marketing
    features*: seq[Feature]

  Pricing* = ref object of Marketing
    prices*: seq[Price]
    note*: string

  About* = ref object of Marketing
    body*: string

# declaration order matters: each view calls the previous ones
view nav(Nav, "examples/site/components/nav.html")
view feature(Feature, "examples/site/components/feature.html")
view price(Price, "examples/site/components/price.html")
view base(Base, "examples/site/layouts/base.html")
view marketing(Marketing, "examples/site/layouts/marketing.html")
view home(Home, "examples/site/pages/home.html")
view pricing(Pricing, "examples/site/pages/pricing.html")
view about(About, "examples/site/pages/about.html")

# ---------------------------------------------------------------- content --
# Demo data lives here, next to its page. In production this is siphon or a
# TOML file; folio never reads data on its own.

proc homeData*(css: string): Home =
  Home(title: "Hojas que se sirven rápido",
       description: "Landing pages compiladas, sin runtime.",
       css: css, year: 2026,
       nav: Nav(current: "home", css: css),
       features: @[
         Feature(title: "Compilado", body: "El HTML se chequea contra el tipo."),
         Feature(title: "Estático", body: "writeSite escribe dist/ y listo.")])

proc pricingData*(css: string): Pricing =
  Pricing(title: "Precios", description: "Tres planes, sin letra chica.",
          css: css, year: 2026,
          nav: Nav(current: "precios", css: css),
          prices: @[
            Price(name: "Solo", amount: "$0", note: "Una landing", featured: false),
            Price(name: "Pro", amount: "$12", note: "Todo el sitio", featured: true)],
          note: "Los precios no incluyen impuestos.")

proc aboutData*(css: string): About =
  About(title: "Nosotros", description: "Gente y hojas.",
        css: css, year: 2026,
        nav: Nav(current: "nosotros", css: css),
        body: "Somos un estudio chico.")

# ------------------------------------------------------------- the pages --

proc site*(css: string): seq[Sheet] =
  ## One list. `main` mounts it; `build` writes it. The file name of each
  ## sheet is inferred from its route.
  result = @[
    Sheet(path: "/", doc: staticView(home, homeData(css))),
    Sheet(path: "/precios", doc: staticView(pricing, pricingData(css))),
    Sheet(path: "/nosotros", doc: staticView(about, aboutData(css)))]