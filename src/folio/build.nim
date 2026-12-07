## folio/build — write the same Docs the server would answer.
##
## A Sheet is a route and a page: `Sheet(path: "/precios", doc: ...)`. The
## file name is inferred from the route (`precios/index.html`), so a site
## declares its pages once and both the router and the writer use it.

import std/[syncio, strutils, result]
import std/dirs, std/paths
import ./doc
import ./assets

type
  Sheet* = object
    path*: string   ## the route: "/", "/precios"
    doc*: Doc

  BuildError* = object
    path*: string
    detail*: string

  BuildReport* = object
    files*: seq[string]
    bytes*: int

func `$`*(e: BuildError): string =
  result = e.path & ": " & e.detail

func sheetFile*(route: string): string =
  ## "/" -> index.html, "/precios" -> precios/index.html.
  ## The route is the only source of truth for the output path.
  var r = route
  if r.len == 0 or r[0] != '/':
    r = "/" & r
  if r == "/":
    return "index.html"
  if r[r.len - 1] == '/':
    r = r[0 ..< r.len - 1]
  result = r[1 .. ^1] & "/index.html"

func parentDir(file: string): string =
  var slash = -1
  for i, c in file:
    if c == '/': slash = i
  if slash <= 0:
    result = ""
  else:
    result = file[0 ..< slash]

proc ensureDir(dir: string) =
  if dir.len > 0:
    try:
      createDir(path(dir))
    except:
      discard

proc writeSite*(outDir: string; sheets: seq[Sheet];
                assets = Assets(items: @[], prefix: "/assets/")):
                Result[BuildReport, BuildError] =
  ## Writes every sheet and every declared asset under `outDir`.
  var report = BuildReport(files: @[], bytes: 0)

  try:
    createDir(path(outDir))
  except:
    return err(BuildError(path: outDir, detail: "cannot create output directory"))

  for a in assets.items:
    let target = outDir & assets.prefix & a.target
    ensureDir(outDir & assets.prefix)
    var content = ""
    try:
      content = readFile(a.source)
      writeFile(target, content)
    except:
      return err(BuildError(path: a.source, detail: "cannot copy asset"))
    report.files.add target
    report.bytes += content.len

  for s in sheets:
    let file = outDir & "/" & sheetFile(s.path)
    ensureDir(parentDir(file))
    let html = render(s.doc)
    try:
      writeFile(file, html)
    except:
      return err(BuildError(path: file, detail: "cannot write page"))
    report.files.add file
    report.bytes += html.len

  result = ok(report)