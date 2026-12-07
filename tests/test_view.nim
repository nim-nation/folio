import std/[syncio, strutils]
import ../src/folio
import ./harness

type
  Feature = object
    title: string
    body: string

  Base = ref object of RootObj
    title: string

  Landing = ref object of Base
    features: seq[Feature]

view feature(Feature, "tests/views/feature.html")
view base(Base, "tests/views/base.html")
view landing(Landing, "tests/views/landing.html")
view kitchen(Landing, "tests/views/kitchen.html")

let data = Landing(title: "Hola", features: @[
  Feature(title: "A", body: "B"),
  Feature(title: "C", body: "D")])

let html = render(staticView(landing, data))

check(html.contains("<title>Hola</title>"), "layout title")
check(html.contains("<h1>Hola</h1>"), "page heading")
check(html.contains("<article class=\"feature\"><h3>A</h3><p>B</p></article>"),
      "component rendered")
check(html.contains("<article class=\"feature\"><h3>C</h3><p>D</p></article>"),
      "loop rendered twice")
check(not html.contains("sin contenido"), "slot filled by the page")
check(html.contains("<footer>fin</footer>"), "layout footer")

# the slot default applies when nobody fills it
let bare = render(base(Base(title: "Solo")))
check(bare.contains("sin contenido"), "slot default")

# escaping reaches text and attributes
let tricky = Landing(title: "<x>", features: @[])
let escaped = render(landing(tricky))
check(escaped.contains("<title>&lt;x&gt;</title>"), "text escapes")
check(escaped.contains("<h1>&lt;x&gt;</h1>"), "h1 escapes")

let full = render(kitchen(data))
check(full.contains("<li>A</li>"), "kitchen loop")
check(full.contains("<li>C</li>"), "kitchen second item")
check(not full.contains("vacio"), "kitchen then-branch")
check(full.contains("class=\"count full\""), "attribute control flow")

let vacio = render(kitchen(Landing(title: "Vacio", features: @[])))
check(vacio.contains("vacio"), "kitchen else-branch")
check(vacio.contains("class=\"count\""), "attribute else")

let quoted = render(feature(Feature(title: "a\"b", body: "x")))
check(quoted.contains("a&quot;b"), "attribute escape")

harness.finish()