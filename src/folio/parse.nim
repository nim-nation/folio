## folio/parse — HTML plus three template constructs, into a tree.
##
## The parser is pure and total: it either returns a Template or a ParseError
## with a path, a line and a column. It never touches the filesystem and it
## never generates code; the plugin does that.
##
## The grammar is small on purpose:
##
##   {{ expr }}                    a Nim expression; the context is static
##   {% if c %} ... {% elif c %} ... {% else %} ... {% end if %}
##   {% for x in xs %} ... {% end for %}
##   {% let x = expr %}
##   {% extends base %}            a symbol, never a path
##   {% slot name %} ... {% end slot %}      a hole
##   {% block name %} ... {% end block %}    a fill
##   {# comment #}                 never reaches the output
##
## An attribute value is the same tree as element content, only with an
## attribute context: text, `{{ }}`, and control flow. `<` is rejected there,
## and a component tag (uppercase) only accepts a single value.
##
## Tags nest and must close. Void elements close themselves. <script> and
## <style> are raw text: no tags inside them, and `{{ }}` only in the
## contexts the engine can actually escape.

import std/[strutils, result]
import ./doc

type
  Ctx* = enum
    cxText, cxAttr, cxUrl, cxCss, cxJson

  NodeKind* = enum
    nkRoot, nkText, nkExpr, nkElement, nkIf, nkFor, nkLet,
    nkSlot, nkBlock

  Branch* = object
    cond*: string
    kids*: seq[Node]

  Node* = object
    kind*: NodeKind
    text*: string          ## raw text, expression source, or `let` source
    ctx*: Ctx
    tag*: string           ## element tag, slot name or block name
    attrs*: seq[AttrNode]
    kids*: seq[Node]
    branches*: seq[Branch]
    iterVar*, iterExpr*: string
    line*, col*: int

  AttrNode* = object
    name*: string
    nodes*: seq[Node]      ## empty = bare attribute
    line*, col*: int

  Template* = object
    path*: string
    nodes*: seq[Node]
    slots*: seq[string]
    blocks*: seq[string]
    extends*: string       ## "" when the file is a whole page

  ParseErrorKind* = enum
    peUnclosedExpr, peUnclosedStmt, peUnclosedComment, peUnclosedTag,
    peMismatchedTag, peStrayClose, peUnknownStmt, peEmptyExpr, peBadAttr,
    peScriptExpr, peBadBlock, peBadSegment, peExtendsNotTop, peAttrTag

  ParseError* = object
    kind*: ParseErrorKind
    path*: string
    line*, col*: int
    detail*: string

proc `$`*(e: ParseError): string =
  result = e.path & ":" & $e.line & ":" & $e.col & ": " & e.detail

const
  UrlAttrs = ["href", "src", "action", "formaction", "cite", "poster"]
  VoidTags = ["area", "base", "br", "col", "embed", "hr", "img", "input",
              "link", "meta", "param", "source", "track", "wbr"]

func isVoidTag(tag: string): bool =
  for v in VoidTags:
    if v == tag: return true
  result = false

func isUrlAttr(name: string): bool =
  let lower = toLowerAscii(name)
  for u in UrlAttrs:
    if u == lower: return true
  result = false

func isNameChar(c: char): bool =
  (c >= 'a' and c <= 'z') or (c >= 'A' and c <= 'Z') or
  (c >= '0' and c <= '9') or c == '-' or c == '_' or c == ':' or c == '.'

func isComponentName(s: string): bool =
  s.len > 0 and s[0] >= 'A' and s[0] <= 'Z'

type
  FKind = enum fkRoot, fkElement, fkIf, fkFor, fkSlot, fkBlock

  Frame = object
    kind: FKind
    node: Node

  Parser = object
    text: string
    path: string
    i: int
    line: int
    col: int
    frames: seq[Frame]
    tmpl: Template
    rawTag: string       ## "script" or "style" while inside one
    rawIsJson: bool
    stopQuote: char      ## ' or " while parsing an attribute value
    attrCtx: Ctx
    pending: string
    pendingLine, pendingCol: int

# ---------------------------------------------------------------- errors --

proc fail(p: var Parser; kind: ParseErrorKind; detail: string;
          line = -1; col = -1): ParseError =
  let l = if line >= 0: line else: p.line
  let c = if col >= 0: col else: p.col
  result = ParseError(kind: kind, path: p.path, line: l, col: c, detail: detail)

# --------------------------------------------------------------- movement --

proc bump(p: var Parser) =
  if p.i < p.text.len:
    if p.text[p.i] == '\n':
      inc p.line
      p.col = 1
    else:
      inc p.col
    inc p.i

proc bumpN(p: var Parser; n: int) =
  for _ in 0 ..< n: bump(p)

func atEnd(p: Parser): bool =
  p.i >= p.text.len

func peek(p: Parser; off = 0): char =
  if p.i + off < p.text.len: p.text[p.i + off] else: '\0'

func startsWith(p: Parser; s: string): bool =
  if p.i + s.len > p.text.len: return false
  for j in 0 ..< s.len:
    if p.text[p.i + j] != s[j]: return false
  result = true

func inAttribute(p: Parser): bool =
  p.stopQuote != '\0'

# ------------------------------------------------------------------ tree --

proc addNode(p: var Parser; n: Node) =
  let top = p.frames.len - 1
  case p.frames[top].kind
  of fkIf:
    let b = p.frames[top].node.branches.len - 1
    p.frames[top].node.branches[b].kids.add n
  else:
    p.frames[top].node.kids.add n

proc flushText(p: var Parser) =
  if p.pending.len > 0:
    p.addNode Node(kind: nkText, text: p.pending,
                   line: p.pendingLine, col: p.pendingCol)
    p.pending = ""

proc pushText(p: var Parser; s: string) =
  if p.pending.len == 0:
    p.pendingLine = p.line
    p.pendingCol = p.col
  p.pending.add s

# ---------------------------------------------------------- whitespace --

proc onlyWhitespaceBefore(p: Parser): bool =
  ## True when everything between the previous newline and p.i is blank.
  var j = p.i - 1
  while j >= 0 and p.text[j] != '\n':
    if p.text[j] != ' ' and p.text[j] != '\t' and p.text[j] != '\r':
      return false
    dec j
  result = true

proc trimLineTail(p: var Parser) =
  ## Removes the indentation that belongs to a statement-only line.
  while p.pending.len > 0:
    let c = p.pending[p.pending.len - 1]
    if c == ' ' or c == '\t':
      p.pending.setLen(p.pending.len - 1)
    else:
      break

proc skipLineTail(p: var Parser) =
  ## After a statement-only line, consumes the rest of the line.
  var j = p.i
  while j < p.text.len and (p.text[j] == ' ' or p.text[j] == '\t' or
                            p.text[j] == '\r'):
    inc j
  if j < p.text.len and p.text[j] == '\n':
    while p.i <= j:
      p.bump()

# ------------------------------------------------------------ diagnostics --

func startsIdent(s: string; prefix: string): bool =
  if s.len < prefix.len: return false
  if s[0 ..< prefix.len] != prefix: return false
  if s.len == prefix.len: return true
  let c = s[prefix.len]
  result = c == ' ' or c == '\t' or c == '\n' or c == '\r'

proc trim(s: string): string =
  var a = 0
  var b = s.len
  while a < b and (s[a] == ' ' or s[a] == '\t' or s[a] == '\n' or s[a] == '\r'):
    inc a
  while b > a and (s[b-1] == ' ' or s[b-1] == '\t' or s[b-1] == '\n' or s[b-1] == '\r'):
    dec b
  result = s[a ..< b]

# -------------------------------------------------------------- templates --

proc readUntil(p: var Parser; close: string; dest: var string): bool =
  ## Reads until `close`, honouring single and double quoted strings so a
  ## `}}` inside a literal does not end the expression early.
  let line = p.line
  let col = p.col
  var quote = '\0'
  dest = ""
  result = false
  while not p.atEnd:
    if quote == '\0' and p.startsWith(close):
      return true
    let c = p.peek()
    if quote != '\0':
      if c == '\\':
        dest.add c
        p.bump()
        if not p.atEnd:
          dest.add p.peek()
          p.bump()
        continue
      if c == quote:
        quote = '\0'
    elif c == '"' or c == '\'':
      quote = c
    dest.add c
    p.bump()
  p.line = line
  p.col = col
  result = false

proc exprContext(p: Parser): Ctx =
  if p.inAttribute: return p.attrCtx
  if p.rawTag.len > 0:
    if p.rawTag == "style": return cxCss
    if p.rawIsJson: return cxJson
    return cxText   # the caller rejects this for <script>
  result = cxText

proc parseNodes(p: var Parser; err: var ParseError): bool

proc parseAttributeValue(p: var Parser; attr: var AttrNode; quote: char;
                         component: bool; err: var ParseError): bool =
  ## The value is parsed with the same loop as element content: text,
  ## `{{ }}`, and `{% %}`, stopping at the closing quote.
  let savedFrames = p.frames
  let savedStop = p.stopQuote
  let savedCtx = p.attrCtx
  let savedRaw = p.rawTag
  let savedJson = p.rawIsJson
  let savedPending = p.pending

  var ctx = cxAttr
  if attr.name == "style":
    ctx = cxCss
  elif isUrlAttr(attr.name):
    ctx = cxUrl

  p.frames = @[Frame(kind: fkRoot, node: Node(kind: nkRoot,
                                              line: p.line, col: p.col))]
  p.stopQuote = quote
  p.attrCtx = ctx
  p.rawTag = ""
  p.rawIsJson = false
  p.pending = ""

  var ok = p.parseNodes(err)
  var nodes: seq[Node] = @[]
  if ok:
    nodes = p.frames[0].node.kids
    if component:
      var i = 0
      while i < nodes.len:
        let n = nodes[i]
        if n.kind != nkText and n.kind != nkExpr:
          err = p.fail(peBadSegment,
                       "component attributes are values: a {% %} inside '" &
                       attr.name & "' cannot be compiled to a field. " &
                       "Compute the string in the view type.", n.line, n.col)
          ok = false
          break
        inc i

  p.frames = savedFrames
  p.stopQuote = savedStop
  p.attrCtx = savedCtx
  p.rawTag = savedRaw
  p.rawIsJson = savedJson
  p.pending = savedPending
  attr.nodes = nodes
  result = ok

proc parseTag(p: var Parser; err: var ParseError): bool =
  ## Called with p at '<'. Handles comments, doctype, close and open tags.
  let sl = p.line
  let sc = p.col

  if p.startsWith("<!--"):
    p.bumpN(4)
    var body = "<!--"
    while not p.atEnd and not p.startsWith("-->"):
      body.add p.peek()
      p.bump()
    if p.atEnd:
      err = p.fail(peUnclosedComment, "unclosed <!--", sl, sc)
      return false
    body.add "-->"
    p.bumpN(3)
    p.flushText()
    p.addNode Node(kind: nkText, text: body, line: sl, col: sc)
    return true

  if p.peek(1) == '!':
    var body = ""
    while not p.atEnd and p.peek() != '>':
      body.add p.peek()
      p.bump()
    if p.atEnd:
      err = p.fail(peUnclosedTag, "unclosed <!...>", sl, sc)
      return false
    body.add ">"
    p.bump()
    p.flushText()
    p.addNode Node(kind: nkText, text: body, line: sl, col: sc)
    return true

  if p.peek(1) == '/':
    p.bumpN(2)
    var name = ""
    while not p.atEnd and isNameChar(p.peek()):
      name.add p.peek()
      p.bump()
    while not p.atEnd and p.peek() != '>':
      p.bump()
    if p.atEnd:
      err = p.fail(peUnclosedTag, "unclosed </" & name & ">", sl, sc)
      return false
    p.bump()
    p.flushText()
    if name == p.rawTag:
      p.rawTag = ""
      p.rawIsJson = false
      if p.frames.len <= 1 or p.frames[^1].kind != fkElement:
        err = p.fail(peStrayClose, "</" & name & "> without <" & name & ">", sl, sc)
        return false
      let n = p.frames.pop()
      p.addNode n.node
      return true
    if p.frames.len <= 1 or p.frames[^1].kind != fkElement:
      err = p.fail(peStrayClose, "</" & name & "> without <" & name & ">", sl, sc)
      return false
    if p.frames[^1].node.tag != name:
      err = p.fail(peMismatchedTag, "</" & name & "> closes <" &
                   p.frames[^1].node.tag & "> (opened at line " &
                   $p.frames[^1].node.line & ")", sl, sc)
      return false
    let n = p.frames.pop()
    p.addNode n.node
    return true

  # open tag
  p.bump()
  var name = ""
  while not p.atEnd and isNameChar(p.peek()):
    name.add p.peek()
    p.bump()
  if name.len == 0:
    err = p.fail(peBadAttr, "'<' is not a tag", sl, sc)
    return false

  var node = Node(kind: nkElement, tag: name, line: sl, col: sc)
  var selfClose = false
  while true:
    while not p.atEnd and (p.peek() == ' ' or p.peek() == '\t' or
                           p.peek() == '\n' or p.peek() == '\r'):
      p.bump()
    if p.atEnd:
      err = p.fail(peUnclosedTag, "unclosed <" & name & ">", sl, sc)
      return false
    if p.peek() == '>':
      p.bump()
      break
    if p.peek() == '/' and p.peek(1) == '>':
      p.bumpN(2)
      selfClose = true
      break
    let al = p.line
    let ac = p.col
    var aname = ""
    while not p.atEnd and isNameChar(p.peek()):
      aname.add p.peek()
      p.bump()
    if aname.len == 0:
      err = p.fail(peBadAttr, "expected an attribute name in <" & name & ">",
                   al, ac)
      return false
    var a = AttrNode(name: aname, line: al, col: ac)
    while not p.atEnd and (p.peek() == ' ' or p.peek() == '\t'):
      p.bump()
    if p.peek() == '=':
      p.bump()
      while not p.atEnd and (p.peek() == ' ' or p.peek() == '\t'):
        p.bump()
      if p.peek() == '"' or p.peek() == '\'':
        let q = p.peek()
        p.bump()
        if not p.parseAttributeValue(a, q, isComponentName(name), err):
          return false
        if p.atEnd or p.peek() != q:
          err = p.fail(peUnclosedTag, "unclosed attribute '" & aname & "'")
          return false
        p.bump()
      else:
        var value = ""
        while not p.atEnd and p.peek() != '>' and p.peek() != ' ' and
              p.peek() != '\t' and p.peek() != '\n':
          value.add p.peek()
          p.bump()
        if value.len == 0:
          err = p.fail(peBadAttr, "empty value for attribute '" & aname & "'",
                       al, ac)
          return false
        a.nodes.add Node(kind: nkText, text: value, line: al, col: ac)
    node.attrs.add a

  p.flushText()

  # raw text elements: the element stays open, its body is scanned as text
  if name == "script" or name == "style":
    if selfClose:
      p.addNode node
      return true
    p.frames.add Frame(kind: fkElement, node: node)
    p.rawTag = name
    p.rawIsJson = false
    if name == "script":
      var ai = 0
      while ai < node.attrs.len:
        if node.attrs[ai].name == "type":
          var si = 0
          while si < node.attrs[ai].nodes.len:
            let part = node.attrs[ai].nodes[si]
            if part.kind == nkText and part.text == "application/json":
              p.rawIsJson = true
            inc si
        inc ai
    return true

  if selfClose or isVoidTag(name):
    p.addNode node
    return true

  p.frames.add Frame(kind: fkElement, node: node)
  result = true

proc parseRawText(p: var Parser; err: var ParseError): bool =
  ## Inside <script>/<style>: text, `{{ }}`, and the matching close tag.
  let sl = p.line
  let sc = p.col
  var text = ""
  while not p.atEnd:
    if p.startsWith("</" & p.rawTag):
      if text.len > 0:
        p.addNode Node(kind: nkText, text: text, ctx: cxText, line: sl, col: sc)
        text = ""
      return true
    if p.peek() == '{' and p.peek(1) == '{':
      if text.len > 0:
        p.addNode Node(kind: nkText, text: text, ctx: cxText, line: sl, col: sc)
        text = ""
      if p.rawTag == "script" and not p.rawIsJson:
        err = p.fail(peScriptExpr,
                     "{{ }} is not allowed in <script>; put data in a " &
                     "data-* attribute or in <script type=\"application/json\">",
                     p.line, p.col)
        return false
      let esl = p.line
      let esc = p.col
      p.bumpN(2)
      var inner = ""
      if not p.readUntil("}}", inner):
        err = p.fail(peUnclosedExpr, "unclosed {{", esl, esc)
        return false
      p.bumpN(2)
      let src = trim(inner)
      if src.len == 0:
        err = p.fail(peEmptyExpr, "empty {{ }}", esl, esc)
        return false
      p.addNode Node(kind: nkExpr, text: src, ctx: p.exprContext(),
                     line: esl, col: esc + 2)
      continue
    text.add p.peek()
    p.bump()
  err = p.fail(peUnclosedTag, "unclosed <" & p.rawTag & ">", sl, sc)
  result = false

proc parseStmt(p: var Parser; inner: string; sl, sc: int;
               err: var ParseError): bool =
  let s = trim(inner)
  if s.len == 0:
    err = p.fail(peEmptyExpr, "empty {% %}", sl, sc)
    return false

  if p.inAttribute and (startsIdent(s, "extends") or startsIdent(s, "slot") or
                        startsIdent(s, "block")):
    err = p.fail(peBadSegment,
                 "{% " & s & " %} is not allowed inside an attribute value",
                 sl, sc)
    return false

  if startsIdent(s, "end"):
    var what = trim(s[3 .. ^1])
    if p.frames.len <= 1:
      err = p.fail(peUnknownStmt, "{% end " & what & " %} without a block", sl, sc)
      return false
    let top = p.frames[^1]
    var expected = ""
    case top.kind
    of fkIf: expected = "if"
    of fkFor: expected = "for"
    of fkSlot: expected = "slot"
    of fkBlock: expected = "block"
    else:
      err = p.fail(peUnknownStmt, "{% end %} outside a block", sl, sc)
      return false
    if what.len > 0 and what != expected:
      err = p.fail(peUnknownStmt, "{% end " & what & "%} closes a {% " &
                   expected & " %} (line " & $top.node.line & ")", sl, sc)
      return false
    let n = p.frames.pop()
    p.addNode n.node
    return true

  if startsIdent(s, "if"):
    let cond = trim(s[2 .. ^1])
    if cond.len == 0:
      err = p.fail(peEmptyExpr, "{% if %} without a condition", sl, sc)
      return false
    p.flushText()
    var node = Node(kind: nkIf, line: sl, col: sc)
    node.branches.add Branch(cond: cond, kids: @[])
    p.frames.add Frame(kind: fkIf, node: node)
    return true

  if startsIdent(s, "elif"):
    if p.frames.len <= 1 or p.frames[^1].kind != fkIf:
      err = p.fail(peUnknownStmt, "{% elif %} outside {% if %}", sl, sc)
      return false
    let cond = trim(s[4 .. ^1])
    if cond.len == 0:
      err = p.fail(peEmptyExpr, "{% elif %} without a condition", sl, sc)
      return false
    p.flushText()
    p.frames[^1].node.branches.add Branch(cond: cond, kids: @[])
    return true

  if startsIdent(s, "else"):
    if p.frames.len <= 1 or p.frames[^1].kind != fkIf:
      err = p.fail(peUnknownStmt, "{% else %} outside {% if %}", sl, sc)
      return false
    p.flushText()
    p.frames[^1].node.branches.add Branch(cond: "", kids: @[])
    return true

  if startsIdent(s, "for"):
    let rest = trim(s[3 .. ^1])
    var inPos = -1
    var i = 0
    while i + 1 < rest.len:
      if rest[i] == ' ' and rest[i+1] == 'i' and rest[i+2] == 'n' and
         (i + 3 >= rest.len or rest[i+3] == ' '):
        inPos = i
        break
      inc i
    if inPos < 0:
      err = p.fail(peUnknownStmt, "{% for %} needs 'x in xs'", sl, sc)
      return false
    let v = trim(rest[0 ..< inPos])
    let e = trim(rest[inPos + 3 .. ^1])
    if v.len == 0 or e.len == 0:
      err = p.fail(peUnknownStmt, "{% for %} needs 'x in xs'", sl, sc)
      return false
    p.flushText()
    var node = Node(kind: nkFor, iterVar: v, iterExpr: e, line: sl, col: sc)
    p.frames.add Frame(kind: fkFor, node: node)
    return true

  if startsIdent(s, "let"):
    let rest = trim(s[3 .. ^1])
    if rest.len == 0:
      err = p.fail(peEmptyExpr, "{% let %} needs an assignment", sl, sc)
      return false
    p.flushText()
    p.addNode Node(kind: nkLet, text: rest, line: sl, col: sc)
    return true

  if startsIdent(s, "extends"):
    let name = trim(s[7 .. ^1])
    if name.len == 0:
      err = p.fail(peEmptyExpr, "{% extends %} needs a view name", sl, sc)
      return false
    if p.frames.len > 1:
      err = p.fail(peExtendsNotTop, "{% extends %} must be at the top level",
                   sl, sc)
      return false
    if p.tmpl.extends.len > 0:
      err = p.fail(peBadBlock, "duplicate {% extends %}", sl, sc)
      return false
    p.tmpl.extends = name
    return true

  if startsIdent(s, "slot"):
    let name = trim(s[4 .. ^1])
    if name.len == 0:
      err = p.fail(peEmptyExpr, "{% slot %} needs a name", sl, sc)
      return false
    var dup = false
    var si = 0
    while si < p.tmpl.slots.len:
      if p.tmpl.slots[si] == name: dup = true
      inc si
    if dup:
      err = p.fail(peBadBlock, "duplicate slot '" & name & "'", sl, sc)
      return false
    p.flushText()
    p.tmpl.slots.add name
    var node = Node(kind: nkSlot, tag: name, line: sl, col: sc)
    p.frames.add Frame(kind: fkSlot, node: node)
    return true

  if startsIdent(s, "block"):
    let name = trim(s[5 .. ^1])
    if name.len == 0:
      err = p.fail(peEmptyExpr, "{% block %} needs a name", sl, sc)
      return false
    if p.frames.len > 1:
      err = p.fail(peBadBlock,
                   "{% block %} must be at the top level; a nested hole is a {% slot %}",
                   sl, sc)
      return false
    p.flushText()
    p.tmpl.blocks.add name
    var node = Node(kind: nkBlock, tag: name, line: sl, col: sc)
    p.frames.add Frame(kind: fkBlock, node: node)
    return true

  err = p.fail(peUnknownStmt, "unknown statement '{% " & s & " %}'", sl, sc)
  result = false

proc parseNodes(p: var Parser; err: var ParseError): bool =
  while not p.atEnd:
    if p.inAttribute and p.peek() == p.stopQuote:
      break
    if p.rawTag.len > 0:
      if not p.parseRawText(err):
        return false
      continue
    let c = p.peek()
    if c == '<':
      if p.inAttribute:
        err = p.fail(peAttrTag,
                     "tags are not allowed inside attribute values", p.line, p.col)
        return false
      if not p.parseTag(err):
        return false
      continue
    if c == '{' and p.peek(1) == '{':
      p.flushText()
      let sl = p.line
      let sc = p.col
      p.bumpN(2)
      var inner = ""
      if not p.readUntil("}}", inner):
        err = p.fail(peUnclosedExpr, "unclosed {{", sl, sc)
        return false
      p.bumpN(2)
      let src = trim(inner)
      if src.len == 0:
        err = p.fail(peEmptyExpr, "empty {{ }}", sl, sc)
        return false
      p.addNode Node(kind: nkExpr, text: src, ctx: p.exprContext(),
                     line: sl, col: sc + 2)
      continue
    if c == '{' and p.peek(1) == '#':
      let alone = not p.inAttribute and onlyWhitespaceBefore(p)
      let sl = p.line
      let sc = p.col
      if alone: p.trimLineTail()
      p.bumpN(2)
      while not p.atEnd and not (p.peek() == '#' and p.peek(1) == '}'):
        p.bump()
      if p.atEnd:
        err = p.fail(peUnclosedComment, "unclosed {#", sl, sc)
        return false
      p.bumpN(2)
      if alone: p.skipLineTail()
      continue
    if c == '{' and p.peek(1) == '%':
      let alone = not p.inAttribute and onlyWhitespaceBefore(p)
      if alone: p.trimLineTail()
      p.flushText()
      let sl = p.line
      let sc = p.col
      p.bumpN(2)
      var inner = ""
      if not p.readUntil("%}", inner):
        err = p.fail(peUnclosedStmt, "unclosed {%", sl, sc)
        return false
      p.bumpN(2)
      if alone: p.skipLineTail()
      if not p.parseStmt(inner, sl, sc, err):
        return false
      continue
    p.pushText($c)
    p.bump()

  p.flushText()
  result = true

proc parseTemplate*(path, text: string): Result[Template, ParseError] =
  var p = Parser(text: text, path: path, i: 0, line: 1, col: 1,
                 frames: @[], pending: "", pendingLine: 1, pendingCol: 1)
  p.tmpl.path = path
  p.frames.add Frame(kind: fkRoot, node: Node(kind: nkRoot, line: 1, col: 1))
  var err = ParseError(kind: peBadAttr, path: p.path)

  if not p.parseNodes(err):
    return err(err)

  if p.frames.len > 1:
    let top = p.frames[^1]
    var what = "element"
    case top.kind
    of fkElement: what = "<" & top.node.tag & ">"
    of fkIf: what = "{% if %}"
    of fkFor: what = "{% for %}"
    of fkSlot: what = "{% slot " & top.node.tag & " %}"
    of fkBlock: what = "{% block " & top.node.tag & " %}"
    else: discard
    err = p.fail(peUnclosedTag, "unclosed " & what & " (opened at line " &
                 $top.node.line & ")", top.node.line, top.node.col)
    return err(err)

  p.tmpl.nodes = p.frames[0].node.kids
  result = ok(p.tmpl)