## folio/doc — the whole page model.
##
## A page is a value, literally: `Doc` is an object with a seq of children,
## not a ref. That makes it copyable, nil-free and iterable, which Nimony's
## aliasing rules otherwise forbid.
##
## Four shapes: a raw fragment of markup, a dynamic value in one of four
## contexts, an element, or a group. Everything else is a function.

import ./escape

type
  DocKind* = enum
    dkEmpty      ## no output; the identity of `&` and the default value
    dkRaw        ## markup emitted exactly as written (author text or verbatim)
    dkText       ## dynamic string, HTML-escaped
    dkUrl        ## dynamic string in a URL attribute
    dkCss        ## dynamic string in a style value
    dkJson       ## JSON text inside <script type="application/json">
    dkElement    ## <tag attrs>kids</tag>
    dkFragment   ## a sequence of docs

  Attr* = object
    name*: string
    value*: Doc
    bare*: bool   ## `disabled`, not `disabled=""`

  Doc* = object
    kind*: DocKind
    text*: string
    tag*: string
    attrs*: seq[Attr]
    kids*: seq[Doc]

# ------------------------------------------------------------- constructors --

const empty* = Doc(kind: dkEmpty)

proc raw*(s: string): Doc =
  ## Markup that is already what it should be. Author text goes through the
  ## parser, not here; this is the explicit escape hatch for trusted values.
  Doc(kind: dkRaw, text: s)

proc text*(s: string): Doc =
  ## A dynamic string in text position. Escaped at render time.
  Doc(kind: dkText, text: s)

proc url*(s: string): Doc =
  ## A dynamic string in a URL attribute. Filtered at render time.
  Doc(kind: dkUrl, text: s)

proc css*(s: string): Doc =
  ## A dynamic string in a style value. Filtered at render time.
  Doc(kind: dkCss, text: s)

proc jsonScript*(s: string): Doc =
  ## JSON text for <script type="application/json">.
  Doc(kind: dkJson, text: s)

proc el*(tag: string; kids: openArray[Doc]): Doc =
  result = Doc(kind: dkElement, tag: tag)
  for k in kids: result.kids.add k

proc doc*(kids: openArray[Doc]): Doc =
  result = Doc(kind: dkFragment)
  for k in kids: result.kids.add k

proc attr*(name, value: string): Attr =
  ## An attribute whose value is data: escaped as text.
  Attr(name: name, value: text(value), bare: false)

proc attr*(name: string): Attr =
  Attr(name: name, value: empty, bare: true)

proc attr*(name: string; value: Doc): Attr =
  ## An attribute whose value already knows its context (URL, CSS, text).
  Attr(name: name, value: value, bare: false)

proc attrRaw*(name, value: string): Attr =
  ## Author text in an attribute: emitted as written.
  Attr(name: name, value: raw(value), bare: false)

proc withAttrs*(d: Doc; attrs: openArray[Attr]): Doc =
  ## Element attributes, as a value. The builder API is `b.attr`.
  result = d
  for a in attrs: result.attrs.add a

# ---------------------------------------------------------------- builder --

type
  Builder* = object
    ## Imperative assembly: the shape the plugin generates.
    ## `open` pushes, `close` attaches the finished element to its parent,
    ## `finish` returns the root fragment.
    root: Doc
    stack: seq[Doc]
    top: Doc

proc newBuilder*(): Builder =
  result = Builder(root: Doc(kind: dkFragment), stack: @[],
                   top: Doc(kind: dkFragment))

proc open*(b: var Builder; tag: string) =
  b.stack.add b.top
  b.top = Doc(kind: dkElement, tag: tag)

proc close*(b: var Builder) =
  let finished = b.top
  b.top = b.stack[b.stack.len - 1]
  b.stack.setLen(b.stack.len - 1)
  b.top.kids.add finished

proc attr*(b: var Builder; name: string; value: Doc) =
  b.top.attrs.add Attr(name: name, value: value, bare: false)

proc attr*(b: var Builder; name, value: string) =
  b.top.attrs.add Attr(name: name, value: text(value), bare: false)

proc bareAttr*(b: var Builder; name: string) =
  b.top.attrs.add Attr(name: name, value: empty, bare: true)

proc text*(b: var Builder; s: string) =
  b.top.kids.add Doc(kind: dkText, text: s)

proc url*(b: var Builder; s: string) =
  b.top.kids.add Doc(kind: dkUrl, text: s)

proc css*(b: var Builder; s: string) =
  b.top.kids.add Doc(kind: dkCss, text: s)

proc jsonScript*(b: var Builder; s: string) =
  b.top.kids.add Doc(kind: dkJson, text: s)

proc raw*(b: var Builder; s: string) =
  b.top.kids.add Doc(kind: dkRaw, text: s)

proc doc*(b: var Builder; d: Doc) =
  b.top.kids.add d

proc finish*(b: var Builder): Doc =
  result = b.top

# --------------------------------------------------------------- emit API --
## The plugin compiles each `{{ }}` to one of these, chosen by its context.
## Overloads are the type check: a `User` has no `emitText`, so it does not
## compile in a template. There is no generic fallback on purpose.

proc emitText*(b: var Builder; s: string) = b.text(s)
proc emitText*(b: var Builder; d: Doc) = b.doc(d)
proc emitText*(b: var Builder; x: int) = b.text($x)
proc emitText*(b: var Builder; x: float) = b.text($x)
proc emitText*(b: var Builder; x: bool) = b.text($x)
proc emitText*(b: var Builder; x: char) = b.text($x)

proc emitUrl*(b: var Builder; s: string) = b.url(s)
proc emitCss*(b: var Builder; s: string) = b.css(s)
proc emitJson*(b: var Builder; s: string) = b.jsonScript(s)

proc part*(s: string): string = s
proc part*(x: int): string = $x
proc part*(x: float): string = $x
proc part*(x: bool): string = $x
proc part*(x: char): string = $x

# ----------------------------------------------------------------- render --

const VoidElements = ["area", "base", "br", "col", "embed", "hr", "img",
                      "input", "link", "meta", "param", "source", "track",
                      "wbr"]

func isVoid(tag: string): bool =
  for v in VoidElements:
    if v == tag: return true
  result = false

proc renderTo*(dest: var string; d: Doc)

proc renderAttrs(dest: var string; attrs: seq[Attr]) =
  for a in attrs:
    dest.add " "
    dest.add a.name
    if not a.bare:
      dest.add "=\""
      renderTo(dest, a.value)
      dest.add "\""

proc renderTo*(dest: var string; d: Doc) =
  case d.kind
  of dkEmpty: discard
  of dkRaw: dest.add d.text
  of dkText: dest.add escapeText(d.text)
  of dkUrl: dest.add escapeUrl(d.text)
  of dkCss: dest.add escapeCss(d.text)
  of dkJson: dest.add escapeJsonScript(d.text)
  of dkElement:
    dest.add "<"
    dest.add d.tag
    renderAttrs(dest, d.attrs)
    dest.add ">"
    if not isVoid(d.tag):
      var i = 0
      while i < d.kids.len:
        renderTo(dest, d.kids[i])
        inc i
      dest.add "</"
      dest.add d.tag
      dest.add ">"
  of dkFragment:
    var i = 0
    while i < d.kids.len:
      renderTo(dest, d.kids[i])
      inc i

proc render*(d: Doc): string =
  result = ""
  renderTo(result, d)

proc `$`*(d: Doc): string =
  result = render(d)

func isEmpty*(d: Doc): bool =
  ## A Doc with no nodes: the sentinel a slot uses for "not filled".
  result = d.kind == dkEmpty

proc `&`*(a, b: Doc): Doc =
  ## Composition. Never string concatenation: two Docs know how to be one.
  result = Doc(kind: dkFragment)
  if a.kind == dkFragment:
    var i = 0
    while i < a.kids.len:
      result.kids.add a.kids[i]
      inc i
  else:
    result.kids.add a
  if b.kind == dkFragment:
    var j = 0
    while j < b.kids.len:
      result.kids.add b.kids[j]
      inc j
  else:
    result.kids.add b