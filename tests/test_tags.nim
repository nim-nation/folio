import folio
import folio/elements as elements
import ./harness

# Every helper is the same element `el` would build: same tag, same attrs,
# same kids, same render. `checkTag` compares against `el` directly, so a
# wrapper that changes the tag, drops attrs or mishandles kids cannot pass.
proc checkTag(name: string; got: Doc) =
  eqStr(render(got), render(el(name, [], text("x"))), name & " helper")

proc checkVoid(name: string; got: Doc) =
  eqStr(render(got), render(el(name, [])), name & " void helper")

# Exhaustive but minimal: this section only proves that each proc maps to
# its tag. Attributes, several kids, seq[Doc], overloads and bare attrs have
# their own assertions below.
# ---------------------------------------------------------------- document --
checkTag("html", html([], text("x")))
checkTag("head", head([], text("x")))
checkTag("body", body([], text("x")))
checkVoid("base", base([]))
checkVoid("link", link([]))
checkVoid("meta", meta([]))
checkTag("style", style([], text("x")))
checkTag("title", title([], text("x")))

# ------------------------------------------------------- sections/grouping --
checkTag("address", address([], text("x")))
checkTag("article", article([], text("x")))
checkTag("aside", aside([], text("x")))
checkTag("footer", footer([], text("x")))
checkTag("header", header([], text("x")))
checkTag("h1", h1([], text("x")))
checkTag("h2", h2([], text("x")))
checkTag("h3", h3([], text("x")))
checkTag("h4", h4([], text("x")))
checkTag("h5", h5([], text("x")))
checkTag("h6", h6([], text("x")))
checkTag("hgroup", hgroup([], text("x")))
checkTag("main", main([], text("x")))
checkTag("nav", nav([], text("x")))
checkTag("section", section([], text("x")))
checkTag("search", search([], text("x")))
checkTag("blockquote", blockquote([], text("x")))
checkTag("dd", dd([], text("x")))
checkTag("div", divTag([], text("x")))
checkTag("dl", dl([], text("x")))
checkTag("dt", dt([], text("x")))
checkTag("figcaption", figcaption([], text("x")))
checkTag("figure", figure([], text("x")))
checkVoid("hr", hr([]))
checkTag("li", li([], text("x")))
checkTag("menu", menu([], text("x")))
checkTag("ol", ol([], text("x")))
checkTag("p", p([], text("x")))
checkTag("pre", pre([], text("x")))
checkTag("ul", ul([], text("x")))

# ------------------------------------------------------------- inline text --
checkTag("a", a([], text("x")))
checkTag("abbr", abbr([], text("x")))
checkTag("b", b([], text("x")))
checkTag("bdi", bdi([], text("x")))
checkTag("bdo", bdo([], text("x")))
checkVoid("br", br([]))
checkTag("cite", cite([], text("x")))
checkTag("code", code([], text("x")))
checkTag("data", data([], text("x")))
checkTag("dfn", dfn([], text("x")))
checkTag("em", em([], text("x")))
checkTag("i", i([], text("x")))
checkTag("kbd", kbd([], text("x")))
checkTag("mark", mark([], text("x")))
checkTag("q", q([], text("x")))
checkTag("rp", rp([], text("x")))
checkTag("rt", rt([], text("x")))
checkTag("ruby", ruby([], text("x")))
checkTag("s", s([], text("x")))
checkTag("samp", samp([], text("x")))
checkTag("small", small([], text("x")))
checkTag("span", span([], text("x")))
checkTag("strong", strong([], text("x")))
checkTag("sub", sub([], text("x")))
checkTag("sup", sup([], text("x")))
checkTag("time", time([], text("x")))
checkTag("u", u([], text("x")))
checkTag("var", varTag([], text("x")))
checkVoid("wbr", wbr([]))

# ------------------------------------------------------------- media/embed --
checkVoid("area", area([]))
checkTag("audio", audio([], text("x")))
checkVoid("img", img([]))
checkTag("map", map([], text("x")))
checkVoid("track", track([]))
checkTag("video", video([], text("x")))
checkVoid("embed", embed([]))
checkTag("iframe", iframe([], text("x")))
checkTag("object", objectTag([], text("x")))
checkTag("picture", picture([], text("x")))
checkVoid("source", source([]))
checkTag("svg", svg([], text("x")))
checkTag("math", math([], text("x")))

# ---------------------------------------------------- scripting and edits --
checkTag("canvas", canvas([], text("x")))
checkTag("noscript", noscript([], text("x")))
checkTag("script", script([], text("x")))
checkTag("del", del([], text("x")))
checkTag("ins", ins([], text("x")))

# ------------------------------------------------------------------ tables --
checkTag("caption", caption([], text("x")))
checkVoid("col", col([]))
checkTag("colgroup", colgroup([], text("x")))
checkTag("table", table([], text("x")))
checkTag("tbody", tbody([], text("x")))
checkTag("td", td([], text("x")))
checkTag("tfoot", tfoot([], text("x")))
checkTag("th", th([], text("x")))
checkTag("thead", thead([], text("x")))
checkTag("tr", tr([], text("x")))

# ------------------------------------------------------------------- forms --
checkTag("button", button([], text("x")))
checkTag("datalist", datalist([], text("x")))
checkTag("fieldset", fieldset([], text("x")))
checkTag("form", form([], text("x")))
checkVoid("input", input([]))
checkTag("label", label([], text("x")))
checkTag("legend", legend([], text("x")))
checkTag("meter", meter([], text("x")))
checkTag("optgroup", optgroup([], text("x")))
checkTag("option", option([], text("x")))
checkTag("output", output([], text("x")))
checkTag("progress", progress([], text("x")))
checkTag("select", select([], text("x")))
checkTag("selectedcontent", selectedcontent([], text("x")))
checkTag("textarea", textarea([], text("x")))

# --------------------------------------------- interactive and components --
checkTag("details", details([], text("x")))
checkTag("dialog", dialog([], text("x")))
checkTag("summary", summary([], text("x")))
checkTag("slot", slot([], text("x")))
checkTag("template", templateTag([], text("x")))

# --------------------------------------------------------- ergonomics kept --
# The README quick start, spelled with the helpers instead of `el`.
type Nav = object
  current: string

proc nav(v: Nav): Doc =
  nav([cls("nav"), data("current", v.current)],
     a([href("/")], text("Inicio")),
     a([href("/precios")], text("Precios")),
     a([href("/nosotros")], text("Nosotros")))

eqStr(render(nav(Nav(current: "home"))),
      "<nav class=\"nav\" data-current=\"home\">" &
        "<a href=\"/\">Inicio</a>" &
        "<a href=\"/precios\">Precios</a>" &
        "<a href=\"/nosotros\">Nosotros</a></nav>",
      "nav view")

# attrs, several kids and a seq of Docs go through the wrappers unchanged.
eqStr(render(divTag([cls("card")],
                    p([], text("one")), p([], text("two")))),
      "<div class=\"card\"><p>one</p><p>two</p></div>",
      "attrs and several kids")

let kids: seq[Doc] = @[li([], text("a")), li([], text("b"))]
eqStr(render(ul([cls("list")], kids)),
      "<ul class=\"list\"><li>a</li><li>b</li></ul>",
      "seq of kids")

eqStr(render(img([src("/x.svg"), attr("alt", "x")])),
      "<img src=\"/x.svg\" alt=\"x\">",
      "void element with attrs")

# The same wrapper carries every attribute you hand it, in order.
eqStr(render(a([href("/docs"), attr("target", "_blank"),
                 attr("rel", "noopener")], text("docs"))),
      "<a href=\"/docs\" target=\"_blank\" rel=\"noopener\">docs</a>",
      "anchor attrs reach the output")

eqStr(render(button([attr("type", "submit"), formAction("/go")],
                    text("go"))),
      "<button type=\"submit\" formaction=\"/go\">go</button>",
      "button attrs reach the output")

eqStr(render(input([attr("type", "checkbox"), attr("checked")])),
      "<input type=\"checkbox\" checked>",
      "bare attrs reach the output")

# `style`, `cite` and `data` exist as both an attribute and an element; the
# first argument picks the overload, so both spellings stay available.
eqStr(render(divTag([style("red")], text("x"))),
      "<div style=\"red\">x</div>", "style attribute")
eqStr(render(style([], text("body{}"))), "<style>body{}</style>", "style element")
eqStr(render(blockquote([cite("/src")], text("x"))),
      "<blockquote cite=\"/src\">x</blockquote>", "cite attribute")
eqStr(render(cite([], text("x"))), "<cite>x</cite>", "cite element")
eqStr(render(divTag([data("kind", "x")], text("y"))),
      "<div data-kind=\"x\">y</div>", "data attribute")
eqStr(render(data([], text("x"))), "<data>x</data>", "data element")

# Tag helpers join overload resolution by signature: a same-named local and
# a same-named proc with another signature coexist with the helper, and the
# module-qualified spelling stays available as the remedy for a true clash.
proc link(label: string): string = "user:" & label

proc shadowDemo(): string =
  let link = "/docs"
  result = render(link([]))
  result &= "|" & link("/x")
  result &= "|" & link
  result &= "|" & render(elements.link([]))

eqStr(shadowDemo(), "<link>|user:/x|/docs|<link>",
      "helpers coexist with same-named local and proc")

# `el` is still the escape hatch for custom elements and obsolete tags.
eqStr(render(el("folio-card", [data("kind", "demo")], text("x"))),
      "<folio-card data-kind=\"demo\">x</folio-card>",
      "custom element")

harness.finish()
