## Spike A: the minimal folio plugin.
##
## Proves the three mechanisms the design depends on:
##   1. a template plugin emits a real proc;
##   2. dependsOn() invalidates the cache when the .html changes;
##   3. errorTree() points at the template file, not the call site.
##
## The template language is intentionally tiny: {{ v.field }} only.

import std/[syncio, strutils]
import plugins, nimparser
import nifcore

proc fieldName(expr: string): string =
  ## "v.title" -> "title".
  result = expr[2 .. ^1]

proc findClose(text: string; start: int): int =
  ## Index of the next "}}", or -1. Hand-rolled: strutils.find's bounds are
  ## stricter than the loop needs.
  var i = start
  while i + 1 < text.len:
    if text[i] == '}' and text[i+1] == '}':
      return i
    inc i
  result = -1

proc templateError(path, msg: string; line, col: int): NifBuilder =
  ## The filename is interned in the same pool as the generated tree, so the
  ## compiler reports pages/x.html:line:col even though it never opened it.
  let fid = nifcore.fallbackPool.filenames.getOrIncl(path)
  let at = LineInfo(file: fid, line: int32(line), col: int32(col),
                    comment: nifcore.StrId(0))
  result = errorTree(msg, at)

proc transform(n: NifCursor): NifBuilder =
  var args = callArgs(n)
  if not args.hasMore:
    return errorTree("demo: missing template path")

  let path = stringValue(args)
  dependsOn(path)

  var text = ""
  try:
    text = slurp(path)
  except:
    return errorTree("demo: cannot read " & path)

  var i = 0
  var line = 1
  var col = 1
  while i + 1 < text.len:
    if text[i] == '\n':
      inc line
      col = 1
    elif text[i] == '{' and text[i+1] == '{':
      let close = findClose(text, i + 2)
      if close < 0:
        return templateError(path, "demo: unclosed {{", line, col)
      let inner = strip(text[i+2 ..< close])
      if inner.len == 0:
        return templateError(path, "demo: empty {{ }}", line, col)
      if inner != "v.title" and inner != "v.subtitle":
        return templateError(path, "demo: unknown field '" & inner &
                                   "' (fields: title, subtitle)", line, col + 2)
      text = text[0 ..< i] & "\" & v." & fieldName(inner) & " & \"" &
             text[close+2 .. ^1]
      i = close
    else:
      inc i
      inc col

  let source = "proc demoPage(v: Demo): string =\n  \"" & text & "\"\n"
  var parsed = parseStmt(source, n.info)
  result = createTree()
  result.takeTree parsed

var inp = loadPluginInput()
saveTree transform(inp)