## One page built with the tag helpers instead of `el("tag", ...)`.
##
##   nimony c -r -p:src examples/tags/tags.nim
##
## The helpers are the same elements `el` builds; `el` stays for custom
## elements and obsolete tags.

import std/syncio
import folio

type
  TagsDemo* = object
    title*: string
    links*: seq[string]

proc navLinks*(links: seq[string]): Doc =
  let items = links
  var kids: seq[Doc] = @[]
  for it in items:
    kids.add(li([], a([href("/" & it)], text(it))))
  nav([cls("nav")], ul([], kids))

proc page*(v: TagsDemo): Doc =
  doc(
    raw("<!doctype html>"),
    html([attr("lang", "es")],
      head([],
        meta([attr("charset", "utf-8")]),
        title([], text(v.title))),
      body([cls("page")],
        header([], h1([], text(v.title))),
        main([],
          p([], text("Cada elemento HTML estándar es un proc.")),
          divTag([cls("card")],
            navLinks(v.links),
            img([src("/folio.svg"), attr("alt", "folio")]),
            p([cls("hint")], text("Los void tags no cierran: "), br([]),
              text("sigue en la misma línea."))),
          search([],
            form([action("/search")],
              label([attr("for", "q")], text("Buscar")),
              input([id("q"), attr("name", "q"), attr("type", "search")]),
              button([attr("type", "submit")], text("Ir")))),
          details([],
            summary([], text("¿Y si necesito un custom element?")),
            p([], text("Usá el(...), igual que antes.")),
            el("folio-card", [data("kind", "demo")], text("custom element")))),
        footer([], text("el queda como fallback, no como obligación.")))))

let demo = TagsDemo(title: "Tags de HTML en folio", links: @["inicio", "precios"])
echo render(page(demo))
