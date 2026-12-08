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
  ## Markup that is already what it should be. This is the explicit escape
  ## hatch for trusted values (the doctype, verbatim author markup).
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

proc el*(tag: string; attrs: openArray[Attr]; kids: varargs[Doc]): Doc =
  ## The element. Attributes first (they may be `[]`), children last.
  result = Doc(kind: dkElement, tag: tag)
  for a in attrs: result.attrs.add a
  for k in kids: result.kids.add k

proc doc*(kids: varargs[Doc]): Doc =
  ## A fragment: the argument of a layout slot, the body of a page.
  result = Doc(kind: dkFragment)
  for k in kids: result.kids.add k

# The type check lives at the call site: `kids: varargs[Doc]` means a value
# with no `text` overload does not compile in a view. No generic fallback on
# purpose. `int` and `int64` are the same type in Nimony: ONE overload.
proc text*(x: int): Doc = text($x)
proc text*(x: float): Doc = text($x)
proc text*(x: bool): Doc = text($x)
proc text*(x: char): Doc = text($x)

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
  ## Element attributes, as a value: add attributes to a Doc you did not
  ## build (or built once and reuse with different attributes).
  result = d
  for a in attrs: result.attrs.add a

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
  ## The "nobody filled this slot" sentinel: only `dkEmpty`. A fragment of
  ## empty docs renders nothing but is not `empty`; ask `hasContent` when the
  ## question is "does this render anything".
  result = d.kind == dkEmpty

func hasContent*(d: Doc): bool =
  ## Whether the Doc renders anything. A fragment with no kids — or whose kids
  ## are all empty — has no content; a node is content even when its text is
  ## "" (the author wrote it).
  case d.kind
  of dkEmpty:
    result = false
  of dkFragment:
    result = false
    var i = 0
    while i < d.kids.len:
      if hasContent(d.kids[i]):
        return true
      inc i
  else:
    result = true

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