## folio/elements — one proc per HTML element.
##
## These are thin wrappers over `el`: the same `Doc`, the same `Attr`
## vocabulary, the same escaping rules and the same renderer. A tag name that
## collides with a Nim keyword gets a `Tag` suffix (`divTag`, `objectTag`,
## `templateTag`, `varTag`); everything else keeps the HTML spelling.
##
## Void elements (`br`, `img`, `input`, ...) take only `attrs`: HTML gives
## them no children, so the signature makes a kid a compile error instead of
## letting `el` silently drop it at render time.

import ./doc

# ---------------------------------------------------------------- document --

proc html*(attrs: openArray[Attr]; kids: varargs[Doc]): Doc =
  el("html", attrs, kids)

proc head*(attrs: openArray[Attr]; kids: varargs[Doc]): Doc =
  el("head", attrs, kids)

proc body*(attrs: openArray[Attr]; kids: varargs[Doc]): Doc =
  el("body", attrs, kids)

proc base*(attrs: openArray[Attr]): Doc =
  el("base", attrs)

proc link*(attrs: openArray[Attr]): Doc =
  el("link", attrs)

proc meta*(attrs: openArray[Attr]): Doc =
  el("meta", attrs)

proc style*(attrs: openArray[Attr]; kids: varargs[Doc]): Doc =
  el("style", attrs, kids)

proc title*(attrs: openArray[Attr]; kids: varargs[Doc]): Doc =
  el("title", attrs, kids)

# ------------------------------------------------------- sections/grouping --

proc address*(attrs: openArray[Attr]; kids: varargs[Doc]): Doc =
  el("address", attrs, kids)

proc article*(attrs: openArray[Attr]; kids: varargs[Doc]): Doc =
  el("article", attrs, kids)

proc aside*(attrs: openArray[Attr]; kids: varargs[Doc]): Doc =
  el("aside", attrs, kids)

proc footer*(attrs: openArray[Attr]; kids: varargs[Doc]): Doc =
  el("footer", attrs, kids)

proc header*(attrs: openArray[Attr]; kids: varargs[Doc]): Doc =
  el("header", attrs, kids)

proc h1*(attrs: openArray[Attr]; kids: varargs[Doc]): Doc =
  el("h1", attrs, kids)

proc h2*(attrs: openArray[Attr]; kids: varargs[Doc]): Doc =
  el("h2", attrs, kids)

proc h3*(attrs: openArray[Attr]; kids: varargs[Doc]): Doc =
  el("h3", attrs, kids)

proc h4*(attrs: openArray[Attr]; kids: varargs[Doc]): Doc =
  el("h4", attrs, kids)

proc h5*(attrs: openArray[Attr]; kids: varargs[Doc]): Doc =
  el("h5", attrs, kids)

proc h6*(attrs: openArray[Attr]; kids: varargs[Doc]): Doc =
  el("h6", attrs, kids)

proc hgroup*(attrs: openArray[Attr]; kids: varargs[Doc]): Doc =
  el("hgroup", attrs, kids)

proc main*(attrs: openArray[Attr]; kids: varargs[Doc]): Doc =
  el("main", attrs, kids)

proc nav*(attrs: openArray[Attr]; kids: varargs[Doc]): Doc =
  el("nav", attrs, kids)

proc section*(attrs: openArray[Attr]; kids: varargs[Doc]): Doc =
  el("section", attrs, kids)

proc search*(attrs: openArray[Attr]; kids: varargs[Doc]): Doc =
  el("search", attrs, kids)

proc blockquote*(attrs: openArray[Attr]; kids: varargs[Doc]): Doc =
  el("blockquote", attrs, kids)

proc dd*(attrs: openArray[Attr]; kids: varargs[Doc]): Doc =
  el("dd", attrs, kids)

proc divTag*(attrs: openArray[Attr]; kids: varargs[Doc]): Doc =
  el("div", attrs, kids)

proc dl*(attrs: openArray[Attr]; kids: varargs[Doc]): Doc =
  el("dl", attrs, kids)

proc dt*(attrs: openArray[Attr]; kids: varargs[Doc]): Doc =
  el("dt", attrs, kids)

proc figcaption*(attrs: openArray[Attr]; kids: varargs[Doc]): Doc =
  el("figcaption", attrs, kids)

proc figure*(attrs: openArray[Attr]; kids: varargs[Doc]): Doc =
  el("figure", attrs, kids)

proc hr*(attrs: openArray[Attr]): Doc =
  el("hr", attrs)

proc li*(attrs: openArray[Attr]; kids: varargs[Doc]): Doc =
  el("li", attrs, kids)

proc menu*(attrs: openArray[Attr]; kids: varargs[Doc]): Doc =
  el("menu", attrs, kids)

proc ol*(attrs: openArray[Attr]; kids: varargs[Doc]): Doc =
  el("ol", attrs, kids)

proc p*(attrs: openArray[Attr]; kids: varargs[Doc]): Doc =
  el("p", attrs, kids)

proc pre*(attrs: openArray[Attr]; kids: varargs[Doc]): Doc =
  el("pre", attrs, kids)

proc ul*(attrs: openArray[Attr]; kids: varargs[Doc]): Doc =
  el("ul", attrs, kids)

# ------------------------------------------------------------- inline text --

proc a*(attrs: openArray[Attr]; kids: varargs[Doc]): Doc =
  el("a", attrs, kids)

proc abbr*(attrs: openArray[Attr]; kids: varargs[Doc]): Doc =
  el("abbr", attrs, kids)

proc b*(attrs: openArray[Attr]; kids: varargs[Doc]): Doc =
  el("b", attrs, kids)

proc bdi*(attrs: openArray[Attr]; kids: varargs[Doc]): Doc =
  el("bdi", attrs, kids)

proc bdo*(attrs: openArray[Attr]; kids: varargs[Doc]): Doc =
  el("bdo", attrs, kids)

proc br*(attrs: openArray[Attr]): Doc =
  el("br", attrs)

proc cite*(attrs: openArray[Attr]; kids: varargs[Doc]): Doc =
  el("cite", attrs, kids)

proc code*(attrs: openArray[Attr]; kids: varargs[Doc]): Doc =
  el("code", attrs, kids)

proc data*(attrs: openArray[Attr]; kids: varargs[Doc]): Doc =
  el("data", attrs, kids)

proc dfn*(attrs: openArray[Attr]; kids: varargs[Doc]): Doc =
  el("dfn", attrs, kids)

proc em*(attrs: openArray[Attr]; kids: varargs[Doc]): Doc =
  el("em", attrs, kids)

proc i*(attrs: openArray[Attr]; kids: varargs[Doc]): Doc =
  el("i", attrs, kids)

proc kbd*(attrs: openArray[Attr]; kids: varargs[Doc]): Doc =
  el("kbd", attrs, kids)

proc mark*(attrs: openArray[Attr]; kids: varargs[Doc]): Doc =
  el("mark", attrs, kids)

proc q*(attrs: openArray[Attr]; kids: varargs[Doc]): Doc =
  el("q", attrs, kids)

proc rp*(attrs: openArray[Attr]; kids: varargs[Doc]): Doc =
  el("rp", attrs, kids)

proc rt*(attrs: openArray[Attr]; kids: varargs[Doc]): Doc =
  el("rt", attrs, kids)

proc ruby*(attrs: openArray[Attr]; kids: varargs[Doc]): Doc =
  el("ruby", attrs, kids)

proc s*(attrs: openArray[Attr]; kids: varargs[Doc]): Doc =
  el("s", attrs, kids)

proc samp*(attrs: openArray[Attr]; kids: varargs[Doc]): Doc =
  el("samp", attrs, kids)

proc small*(attrs: openArray[Attr]; kids: varargs[Doc]): Doc =
  el("small", attrs, kids)

proc span*(attrs: openArray[Attr]; kids: varargs[Doc]): Doc =
  el("span", attrs, kids)

proc strong*(attrs: openArray[Attr]; kids: varargs[Doc]): Doc =
  el("strong", attrs, kids)

proc sub*(attrs: openArray[Attr]; kids: varargs[Doc]): Doc =
  el("sub", attrs, kids)

proc sup*(attrs: openArray[Attr]; kids: varargs[Doc]): Doc =
  el("sup", attrs, kids)

proc time*(attrs: openArray[Attr]; kids: varargs[Doc]): Doc =
  el("time", attrs, kids)

proc u*(attrs: openArray[Attr]; kids: varargs[Doc]): Doc =
  el("u", attrs, kids)

proc varTag*(attrs: openArray[Attr]; kids: varargs[Doc]): Doc =
  el("var", attrs, kids)

proc wbr*(attrs: openArray[Attr]): Doc =
  el("wbr", attrs)

# ------------------------------------------------------------- media/embed --

proc area*(attrs: openArray[Attr]): Doc =
  el("area", attrs)

proc audio*(attrs: openArray[Attr]; kids: varargs[Doc]): Doc =
  el("audio", attrs, kids)

proc img*(attrs: openArray[Attr]): Doc =
  el("img", attrs)

proc map*(attrs: openArray[Attr]; kids: varargs[Doc]): Doc =
  el("map", attrs, kids)

proc track*(attrs: openArray[Attr]): Doc =
  el("track", attrs)

proc video*(attrs: openArray[Attr]; kids: varargs[Doc]): Doc =
  el("video", attrs, kids)

proc embed*(attrs: openArray[Attr]): Doc =
  el("embed", attrs)

proc iframe*(attrs: openArray[Attr]; kids: varargs[Doc]): Doc =
  el("iframe", attrs, kids)

proc objectTag*(attrs: openArray[Attr]; kids: varargs[Doc]): Doc =
  el("object", attrs, kids)

proc picture*(attrs: openArray[Attr]; kids: varargs[Doc]): Doc =
  el("picture", attrs, kids)

proc source*(attrs: openArray[Attr]): Doc =
  el("source", attrs)

proc svg*(attrs: openArray[Attr]; kids: varargs[Doc]): Doc =
  el("svg", attrs, kids)

proc math*(attrs: openArray[Attr]; kids: varargs[Doc]): Doc =
  el("math", attrs, kids)

# ---------------------------------------------------- scripting and edits --

proc canvas*(attrs: openArray[Attr]; kids: varargs[Doc]): Doc =
  el("canvas", attrs, kids)

proc noscript*(attrs: openArray[Attr]; kids: varargs[Doc]): Doc =
  el("noscript", attrs, kids)

proc script*(attrs: openArray[Attr]; kids: varargs[Doc]): Doc =
  el("script", attrs, kids)

proc del*(attrs: openArray[Attr]; kids: varargs[Doc]): Doc =
  el("del", attrs, kids)

proc ins*(attrs: openArray[Attr]; kids: varargs[Doc]): Doc =
  el("ins", attrs, kids)

# ------------------------------------------------------------------ tables --

proc caption*(attrs: openArray[Attr]; kids: varargs[Doc]): Doc =
  el("caption", attrs, kids)

proc col*(attrs: openArray[Attr]): Doc =
  el("col", attrs)

proc colgroup*(attrs: openArray[Attr]; kids: varargs[Doc]): Doc =
  el("colgroup", attrs, kids)

proc table*(attrs: openArray[Attr]; kids: varargs[Doc]): Doc =
  el("table", attrs, kids)

proc tbody*(attrs: openArray[Attr]; kids: varargs[Doc]): Doc =
  el("tbody", attrs, kids)

proc td*(attrs: openArray[Attr]; kids: varargs[Doc]): Doc =
  el("td", attrs, kids)

proc tfoot*(attrs: openArray[Attr]; kids: varargs[Doc]): Doc =
  el("tfoot", attrs, kids)

proc th*(attrs: openArray[Attr]; kids: varargs[Doc]): Doc =
  el("th", attrs, kids)

proc thead*(attrs: openArray[Attr]; kids: varargs[Doc]): Doc =
  el("thead", attrs, kids)

proc tr*(attrs: openArray[Attr]; kids: varargs[Doc]): Doc =
  el("tr", attrs, kids)

# ------------------------------------------------------------------- forms --

proc button*(attrs: openArray[Attr]; kids: varargs[Doc]): Doc =
  el("button", attrs, kids)

proc datalist*(attrs: openArray[Attr]; kids: varargs[Doc]): Doc =
  el("datalist", attrs, kids)

proc fieldset*(attrs: openArray[Attr]; kids: varargs[Doc]): Doc =
  el("fieldset", attrs, kids)

proc form*(attrs: openArray[Attr]; kids: varargs[Doc]): Doc =
  el("form", attrs, kids)

proc input*(attrs: openArray[Attr]): Doc =
  el("input", attrs)

proc label*(attrs: openArray[Attr]; kids: varargs[Doc]): Doc =
  el("label", attrs, kids)

proc legend*(attrs: openArray[Attr]; kids: varargs[Doc]): Doc =
  el("legend", attrs, kids)

proc meter*(attrs: openArray[Attr]; kids: varargs[Doc]): Doc =
  el("meter", attrs, kids)

proc optgroup*(attrs: openArray[Attr]; kids: varargs[Doc]): Doc =
  el("optgroup", attrs, kids)

proc option*(attrs: openArray[Attr]; kids: varargs[Doc]): Doc =
  el("option", attrs, kids)

proc output*(attrs: openArray[Attr]; kids: varargs[Doc]): Doc =
  el("output", attrs, kids)

proc progress*(attrs: openArray[Attr]; kids: varargs[Doc]): Doc =
  el("progress", attrs, kids)

proc select*(attrs: openArray[Attr]; kids: varargs[Doc]): Doc =
  el("select", attrs, kids)

proc selectedcontent*(attrs: openArray[Attr]; kids: varargs[Doc]): Doc =
  el("selectedcontent", attrs, kids)

proc textarea*(attrs: openArray[Attr]; kids: varargs[Doc]): Doc =
  el("textarea", attrs, kids)

# --------------------------------------------- interactive and components --

proc details*(attrs: openArray[Attr]; kids: varargs[Doc]): Doc =
  el("details", attrs, kids)

proc dialog*(attrs: openArray[Attr]; kids: varargs[Doc]): Doc =
  el("dialog", attrs, kids)

proc summary*(attrs: openArray[Attr]; kids: varargs[Doc]): Doc =
  el("summary", attrs, kids)

proc slot*(attrs: openArray[Attr]; kids: varargs[Doc]): Doc =
  el("slot", attrs, kids)

proc templateTag*(attrs: openArray[Attr]; kids: varargs[Doc]): Doc =
  el("template", attrs, kids)
