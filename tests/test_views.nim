import std/[syncio, strutils]
import folio
import ./harness

type
  Feature = object
    title: string
    body: string

  Price = object
    name: string
    amount: string
    featured: bool

  Chrome = object
    title: string
    description: string

  Landing = object
    chrome: Chrome
    features: seq[Feature]

proc feature(v: Feature): Doc =
  el("article", [cls("feature")],
     el("h3", [], text(v.title)),
     el("p", [], text(v.body)))

# The loop ritual, named once generically (docs/views.md prefers this) ...
proc docsOf[T](items: openArray[T]; f: proc (v: T): Doc): seq[Doc] =
  var kids: seq[Doc] = @[]
  for it in items:
    kids.add(f(it))
  result = kids

# ... or named per type, the one-off version (docs/views.md keeps both).
proc featureDocs(items: seq[Feature]): seq[Doc] =
  ## The one-off version: same loop, named for this one type.
  var kids: seq[Doc] = @[]
  for f in items:
    kids.add(feature(f))
  result = kids

proc price(v: Price): Doc =
  let kind = if v.featured: "price price--featured" else: "price"
  el("article", [cls(kind)],
     el("h2", [], text(v.name)),
     el("p", [cls("amount")], text(v.amount)))

# A page proc declared BEFORE the layouts it calls: routines may be used
# before their declaration point, so there is no declaration order.
proc landing(v: Landing): Doc =
  base(v.chrome, content = doc(
    el("h1", [], text(v.chrome.title)),
    el("section", [cls("features")], docsOf(v.features, feature))))

proc kitchen(v: Landing): Doc =
  let items = v.features
  let kind = if items.len > 0: "count full" else: "count"
  var kids: seq[Doc] = @[]
  if items.len > 0:
    for f in items:
      kids.add(el("li", [], text(f.title)))
  else:
    kids.add(el("li", [], text("vacio")))
  el("section", [cls(kind)], kids)

proc base*(c: Chrome; content: Doc = empty): Doc =
  let main =
    if content.isEmpty:
      el("main", [cls("empty")],
         el("p", [], text("Esta página todavía no tiene contenido.")))
    else:
      content
  doc(
    el("html", [],
       el("head", [], el("title", [], text(c.title))),
       el("body", [], main, el("footer", [], text("fin")))))

proc marketing*(c: Chrome; hero: Doc = empty; body: Doc = empty): Doc =
  let h =
    if hero.isEmpty: el("header", [cls("hero")], el("h1", [], text(c.title)))
    else: hero
  let b =
    if body.isEmpty: el("p", [], text(c.description))
    else: body
  base(c, content = doc(h, el("main", [], b)))

let data = Landing(chrome: Chrome(title: "Hola", description: "desc"),
                   features: @[
                     Feature(title: "A", body: "B"),
                     Feature(title: "C", body: "D")])

let html = render(landing(data))
check(html.contains("<title>Hola</title>"), "layout title")
check(html.contains("<h1>Hola</h1>"), "page heading")
check(html.contains("<article class=\"feature\"><h3>A</h3><p>B</p></article>"),
      "component rendered")
check(html.contains("<article class=\"feature\"><h3>C</h3><p>D</p></article>"),
      "loop rendered twice")
check(not html.contains("no tiene contenido"), "slot filled by the page")
check(html.contains("<footer>fin</footer>"), "layout footer")

# the slot default applies when nobody fills it
let bare = render(base(Chrome(title: "Solo", description: "d")))
check(bare.contains("no tiene contenido"), "slot default")

# isEmpty is the sentinel; hasContent is the render question
let noItems: seq[Doc] = @[]
check(not isEmpty(doc(noItems)), "isEmpty is only dkEmpty")
check(not hasContent(doc(noItems)), "empty fragment has no content")
check(not hasContent(doc()), "doc() has no content")
check(not hasContent(empty), "empty has no content")
check(not hasContent(empty & empty), "a fragment of empties has no content")
check(hasContent(text("")), "a node is content even when its text is empty")
check(hasContent(doc(empty, text("x"))), "one non-empty kid is content")

proc shellWithFallback(c: Chrome; content: Doc = empty): Doc =
  let main =
    if hasContent(content):
      content
    else:
      el("main", [cls("empty")], el("p", [], text("sin contenido")))
  el("div", [], main)

check(render(shellWithFallback(Chrome(title: "T", description: "d"),
                               content = doc(noItems))).contains("sin contenido"),
      "hasContent falls back on an empty fragment")
check(not render(shellWithFallback(Chrome(title: "T", description: "d"),
                                   content = el("p", [], text("ok"))))
        .contains("sin contenido"), "hasContent keeps filled content")

# escaping reaches text
let tricky = Landing(chrome: Chrome(title: "<x>", description: "d"),
                     features: @[])
let escaped = render(landing(tricky))
check(escaped.contains("<title>&lt;x&gt;</title>"), "text escapes")
check(escaped.contains("<h1>&lt;x&gt;</h1>"), "h1 escapes")

let full = render(kitchen(data))
check(full.contains("<li>A</li>"), "kitchen loop")
check(full.contains("<li>C</li>"), "kitchen second item")
check(not full.contains("vacio"), "kitchen then-branch")
check(full.contains("class=\"count full\""), "attribute control flow")

let vacio = render(kitchen(Landing(chrome: Chrome(title: "Vacio",
                                                  description: "d"),
                                   features: @[])))
check(vacio.contains("vacio"), "kitchen else-branch")
check(vacio.contains("class=\"count\""), "attribute else")

let quoted = render(feature(Feature(title: "a\"b", body: "x")))
check(quoted.contains("a&quot;b"), "quote escapes")

# conditional class through an ordinary Nim if
check(render(price(Price(name: "Pro", amount: "$12", featured: true)))
        .contains("price--featured"), "featured class")
check(not render(price(Price(name: "Solo", amount: "$0", featured: false)))
        .contains("price--featured"), "plain class")

# marketing with no hero/body renders both defaults
let defaults = render(marketing(Chrome(title: "T", description: "D")))
check(defaults.contains("<h1>T</h1>"), "marketing hero default")
check(defaults.contains("<p>D</p>"), "marketing body default")
let filled = render(marketing(Chrome(title: "T", description: "D"),
                              hero = el("h1", [], text("Custom")),
                              body = el("p", [], text("Body"))))
check(filled.contains("<h1>Custom</h1>"), "marketing hero filled")
check(filled.contains("<p>Body</p>"), "marketing body filled")

# specific version: the named loop for one type also renders every item
let specific = render(el("section", [], featureDocs(data.features)))
check(specific.contains("<h3>A</h3>"), "featureDocs first")
check(specific.contains("<h3>C</h3>"), "featureDocs second")

harness.finish()