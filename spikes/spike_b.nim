## Spike B: the type model without the plugin.
##
## Proves ref inheritance as "extends", slots as parameters with a nil
## default, subtype passing, and staticView as a zero-cost alias.
##
##   nimony c -r -p:src spikes/spike_b.nim

import std/[syncio, assertions]

type
  Doc* = ref object
    text*: string

  Base* = ref object of RootObj
    title*: string
    year*: int

  Home* = ref object of Base
    features*: seq[string]

# A layout: every slot is a parameter with a nil default.
proc base(v: Base; content: nil Doc = nil): Doc =
  let inner = if content == nil: "<vacio>" else: content.text
  Doc(text: "<title>" & v.title & "</title>" & inner & "<footer>" & $v.year & "</footer>")

# A page: "extends base" becomes a call; Home is a subtype of Base.
proc home(v: Home): Doc =
  var body = ""
  let features = v.features
  for f in features:
    body.add "<li>" & f & "</li>"
  base(v, content = Doc(text: "<ul>" & body & "</ul>"))

template staticView*(render, data: untyped): untyped =
  render(data)

let page = staticView(home, Home(title: "Hojas", year: 2026,
                                 features: @["a", "b"]))
echo page.text
if page.text != "<title>Hojas</title><ul><li>a</li><li>b</li></ul><footer>2026</footer>":
  raiseAssert("unexpected output: " & page.text)
echo "spike_b: ok"