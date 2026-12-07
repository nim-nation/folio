## folio's view plugin.
##
## Reads `view home(Home, "pages/home.html")`, parses the file with the same
## parser the tests use, and emits a plain proc:
##
##   proc home*(v: Home): Doc
##
## Everything is decided here, at compile time: element or component, which
## escape function each `{{ }}` becomes, which slots are parameters. The
## generated code is boring on purpose: one builder, ordinary `if` and `for`.

import std/[syncio, strutils, result]
import plugins, nimparser
import nifcore
import folio/parse

# ------------------------------------------------------------------ source --

proc nimLit(s: string): string =
  result = "\""
  for c in s:
    case c
    of '"': result.add "\\\""
    of '\\': result.add "\\\\"
    of '\n': result.add "\\n"
    of '\r': result.add "\\r"
    of '\t': result.add "\\t"
    else: result.add c
  result.add "\""

proc nameOf(n: NifCursor): string =
  if n.kind == Ident: identText(n) else: symText(n)

proc isUpper(c: char): bool =
  c >= 'A' and c <= 'Z'

const LowerLetters = "abcdefghijklmnopqrstuvwxyz"
const UpperLetters = "ABCDEFGHIJKLMNOPQRSTUVWXYZ"

proc lowerFirst(s: string): string =
  result = ""
  if s.len == 0: return
  var lowered = false
  var i = 0
  while i < UpperLetters.len and not lowered:
    if s[0] == UpperLetters[i]:
      result.add LowerLetters[i]
      lowered = true
    inc i
  if not lowered:
    result.add s[0]
  result.add s[1 .. ^1]

proc isWhitespaceText(n: Node): bool =
  if n.kind != nkText: return false
  for c in n.text:
    if c != ' ' and c != '\t' and c != '\n' and c != '\r': return false
  result = true

proc hasRealKids(kids: seq[Node]): bool =
  for k in kids:
    if not isWhitespaceText(k): return true
  result = false

# ----------------------------------------------------------------- emitter --

type
  Emitter = object
    code: string
    level: int
    tmp: int

proc addLine(e: var Emitter; s: string) =
  for _ in 0 ..< e.level:
    e.code.add "  "
  e.code.add s
  e.code.add "\n"

proc fresh(e: var Emitter; prefix: string): string =
  inc e.tmp
  result = prefix & $e.tmp

# attribute values --------------------------------------------------------

proc attrExpr(n: Node): string =
  ## One expression in an attribute, in the context the attribute has.
  case n.ctx
  of cxUrl: result = "folio.url(folio.part(" & n.text & "))"
  of cxCss: result = "folio.css(folio.part(" & n.text & "))"
  else: result = "folio.text(folio.part(" & n.text & "))"

proc componentAttrValue(a: AttrNode): string =
  ## Component attributes are data, not markup: a single expression keeps its
  ## type. The parser rejects control flow here, so there is no third case.
  if a.nodes.len == 0:
    return "true"
  if a.nodes.len == 1:
    if a.nodes[0].kind == nkExpr:
      return a.nodes[0].text
    return nimLit(a.nodes[0].text)
  result = ""

# nodes -------------------------------------------------------------------

proc emitNodes(e: var Emitter; b: string; kids: seq[Node])

proc emitComponent(e: var Emitter; b: string; n: Node) =
  let procName = lowerFirst(n.tag)
  var ctor = n.tag & "("
  var i = 0
  while i < n.attrs.len:
    if i > 0: ctor.add ", "
    ctor.add n.attrs[i].name & ": " & componentAttrValue(n.attrs[i])
    inc i
  ctor.add ")"

  if hasRealKids(n.kids):
    let c = e.fresh("c")
    e.addLine("var " & c & " = folio.newBuilder()")
    e.emitNodes(c, n.kids)
    e.addLine(b & ".doc(" & procName & "(" & ctor &
              ", content = " & c & ".finish()))")
  else:
    e.addLine(b & ".doc(" & procName & "(" & ctor & "))")

proc emitElement(e: var Emitter; b: string; n: Node) =
  if n.tag.len > 0 and isUpper(n.tag[0]):
    e.emitComponent(b, n)
    return
  e.addLine(b & ".open(" & nimLit(n.tag) & ")")
  var i = 0
  while i < n.attrs.len:
    let a = n.attrs[i]
    if a.nodes.len == 0:
      e.addLine(b & ".bareAttr(" & nimLit(a.name) & ")")
    elif a.nodes.len == 1 and a.nodes[0].kind == nkText:
      e.addLine(b & ".attr(" & nimLit(a.name) & ", folio.raw(" &
                nimLit(a.nodes[0].text) & "))")
    elif a.nodes.len == 1 and a.nodes[0].kind == nkExpr:
      e.addLine(b & ".attr(" & nimLit(a.name) & ", " &
                attrExpr(a.nodes[0]) & ")")
    else:
      let tmp = e.fresh("at")
      e.addLine("var " & tmp & " = folio.newBuilder()")
      e.emitNodes(tmp, a.nodes)
      e.addLine(b & ".attr(" & nimLit(a.name) & ", " & tmp & ".finish())")
    inc i
  e.emitNodes(b, n.kids)
  e.addLine(b & ".close()")

proc emitIf(e: var Emitter; b: string; n: Node) =
  var i = 0
  while i < n.branches.len:
    let br = n.branches[i]
    if i == 0:
      e.addLine("if " & br.cond & ":")
    elif br.cond.len > 0:
      e.addLine("elif " & br.cond & ":")
    else:
      e.addLine("else:")
    inc e.level
    if br.kids.len == 0:
      e.addLine("discard")
    else:
      e.emitNodes(b, br.kids)
    dec e.level
    inc i

proc emitFor(e: var Emitter; b: string; n: Node) =
  let items = e.fresh("it")
  e.addLine("let " & items & " = " & n.iterExpr)
  e.addLine("for " & n.iterVar & " in " & items & ":")
  inc e.level
  if n.kids.len == 0:
    e.addLine("discard")
  else:
    e.emitNodes(b, n.kids)
  dec e.level

proc emitSlot(e: var Emitter; b: string; n: Node) =
  e.addLine("if folio.isEmpty(" & n.tag & "):")
  inc e.level
  if n.kids.len == 0:
    e.addLine("discard")
  else:
    e.emitNodes(b, n.kids)
  dec e.level
  e.addLine("else:")
  inc e.level
  e.addLine(b & ".doc(" & n.tag & ")")
  dec e.level

proc emitNodes(e: var Emitter; b: string; kids: seq[Node]) =
  var i = 0
  while i < kids.len:
    let n = kids[i]
    case n.kind
    of nkText:
      if n.text.len > 0:
        e.addLine(b & ".raw(" & nimLit(n.text) & ")")
    of nkExpr:
      case n.ctx
      of cxText: e.addLine(b & ".emitText(" & n.text & ")")
      of cxUrl: e.addLine(b & ".emitUrl(" & n.text & ")")
      of cxCss: e.addLine(b & ".emitCss(" & n.text & ")")
      of cxJson: e.addLine(b & ".emitJson(" & n.text & ")")
      of cxAttr: e.addLine(b & ".emitText(" & n.text & ")")
    of nkElement:
      e.emitElement(b, n)
    of nkIf:
      e.emitIf(b, n)
    of nkFor:
      e.emitFor(b, n)
    of nkLet:
      e.addLine("let " & n.text)
    of nkSlot:
      e.emitSlot(b, n)
    of nkBlock:
      # A block nested inside anything else is just its content here; the
      # top level is the only place where blocks become arguments.
      e.emitNodes(b, n.kids)
    of nkRoot:
      e.emitNodes(b, n.kids)
    inc i

# ---------------------------------------------------------------- the proc --

proc buildProc(t: Template; name, ty: string): string =
  var e = Emitter(code: "", level: 0, tmp: 0)

  # signature
  var sig = "proc " & name & "*(v: " & ty
  var s = 0
  while s < t.slots.len:
    sig.add "; " & t.slots[s] & ": Doc = folio.empty"
    inc s
  sig.add "): Doc ="
  e.addLine(sig)
  inc e.level

  if t.extends.len == 0:
    e.addLine("var b = folio.newBuilder()")
    e.emitNodes("b", t.nodes)
    e.addLine("result = b.finish()")
  else:
    # Every top-level block becomes a builder; the parent call is the result.
    var blocks: seq[string] = @[]
    var i = 0
    while i < t.nodes.len:
      let n = t.nodes[i]
      if n.kind == nkBlock:
        let b = "b" & n.tag
        blocks.add n.tag
        e.addLine("var " & b & " = folio.newBuilder()")
        e.emitNodes(b, n.kids)
      elif not isWhitespaceText(n):
        discard   # validated by the caller
      inc i
    var call = "result = " & t.extends & "(v"
    var k = 0
    while k < blocks.len:
      call.add ", " & blocks[k] & " = b" & blocks[k] & ".finish()"
      inc k
    call.add ")"
    e.addLine(call)

  dec e.level
  result = e.code

# ------------------------------------------------------------------ errors --

proc templateError(path, msg: string; line, col: int): NifBuilder =
  let fid = nifcore.fallbackPool.filenames.getOrIncl(path)
  let at = LineInfo(file: fid, line: int32(line), col: int32(col),
                    comment: nifcore.StrId(0))
  result = errorTree(msg, at)

proc bad(n: NifCursor; msg: string): NifBuilder =
  result = errorTree("folio: " & msg, n.info)

# ------------------------------------------------------------------ plugin --

proc transform(n: NifCursor): NifBuilder =
  var args = callArgs(n)
  if not args.hasMore:
    return bad(n, "expected view name(Type, \"path\")")

  var name = ""
  var ty = ""
  var path = ""

  if args.exprKind == CallX:
    let c = asCall(args)
    name = nameOf(c.fn)
    var idx = 0
    for a in args(c):
      case idx
      of 0: ty = nameOf(a)
      of 1: path = stringValue(a)
      else: discard
      inc idx
  else:
    var idx = 0
    while args.hasMore:
      case idx
      of 0: name = nameOf(args)
      of 1: ty = nameOf(args)
      of 2: path = stringValue(args)
      else: discard
      inc idx
      skip args

  if name.len == 0 or ty.len == 0 or path.len == 0:
    return bad(n, "expected view name(Type, \"path\")")

  dependsOn(path)

  var text = ""
  try:
    text = slurp(path)
  except:
    return templateError(path, "folio: cannot read " & path, 1, 1)

  var t: Template
  case parseTemplate(path, text)
  of Ok(parsed):
    t = parsed
  of Err(e):
    return templateError(path, "folio: " & e.detail, e.line, e.col)

  if t.extends.len > 0:
    var i = 0
    while i < t.nodes.len:
      let nd = t.nodes[i]
      if nd.kind != nkBlock and not isWhitespaceText(nd):
        return templateError(path,
          "folio: a template with {% extends %} may only contain {% block %}",
          nd.line, nd.col)
      inc i
    if t.blocks.len == 0:
      return templateError(path,
        "folio: a template with {% extends %} needs at least one {% block %}",
        1, 1)

  let source = buildProc(t, name, ty)
  var parsed = parseStmt(source, n.info)
  result = createTree()
  result.takeTree parsed

var inp = loadPluginInput()
saveTree transform(inp)