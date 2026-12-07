## folio/build — write the same Docs the server would answer.
##
## A `Site` is routes + assets + outDir; `writeSite` writes all of it under
## `outDir` (route -> file via `sheetFile`). Asset bytes are `Asset.content`:
## the same bytes that were hashed, never re-read from disk.

import std/[syncio, result]
import std/dirs, std/paths
import ./doc
import ./site

type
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

proc writeSite*(s: Site): Result[BuildReport, BuildError] =
  ## Writes every sheet and every declared asset under `s.outDir`.
  var report = BuildReport(files: @[], bytes: 0)

  try:
    createDir(path(s.outDir))
  except:
    return err(BuildError(path: s.outDir,
                          detail: "cannot create output directory"))

  let items = s.assets.items
  for a in items:
    let target = s.outDir & s.assets.prefix & a.target
    ensureDir(s.outDir & s.assets.prefix)
    try:
      writeFile(target, a.content)
    except:
      return err(BuildError(path: a.target, detail: "cannot write asset"))
    report.files.add target
    report.bytes += a.content.len

  let sheets = s.sheets
  for sh in sheets:
    let file = s.outDir & "/" & sheetFile(sh.path)
    ensureDir(parentDir(file))
    let html = render(sh.doc)
    try:
      writeFile(file, html)
    except:
      return err(BuildError(path: file, detail: "cannot write page"))
    report.files.add file
    report.bytes += html.len

  result = ok(report)