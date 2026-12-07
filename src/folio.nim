## folio — a page is a value; folio writes it.
##
## The core knows std only: no HTTP, no JSON, no files. It produces `Doc`s,
## and a Doc renders to HTML in one pass with the context each value was
## compiled for.

import ./folio/doc

export doc

template view*(decl: untyped) {.plugin: "deps/folioview".}
  ## Declare a view from a template file:
  ##
  ##   view home(Home, "pages/home.html")
  ##
  ## Expands to `proc home(v: Home): Doc`, plus one `nil Doc` parameter per
  ## `{% slot %}` the file declares. The template is read and parsed at
  ## compile time; the program never parses it.

template staticView*(render, data: untyped): untyped =
  ## The terminal: a view applied to its data, still a value.
  ##
  ##   x.respond(staticView(home, homeData()))
  ##
  ## It is the same as `home(homeData())` and exists so the call site says
  ## which mode renders the page. `dynamicView` is Inertia's, not folio's.
  render(data)