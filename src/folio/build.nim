## folio/build — write the same Docs the server would answer.
##
## A `Site` is routes + assets + outDir; `writeSite` writes all of it under
## `outDir` (route -> file via `sheetFile`). Asset bytes are `Asset.content`:
## the same bytes that were hashed, never re-read from disk.
##
## The writer owns what it wrote: a `.folio-manifest` in `outDir` lists the
## files of the last build, and the next build deletes the ones it no longer
## produces (a content-hashed asset whose bytes changed, a route that moved).
## A file the writer never claimed is never touched.

import std/[syncio, result, strutils]
import std/dirs, std/paths
import ./doc
import stratus/assets
import ./site

type
  BuildError* = object
    path*: string
    detail*: string

  BuildReport* = object
    files*: seq[string]    ## written this run, full paths
    removed*: seq[string]  ## deleted because the previous build wrote them
    bytes*: int

const ManifestName = ".folio-manifest"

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

func hasPath(paths: openArray[string]; p: string): bool =
  ## An output path already claimed by this build. Two sheets can normalize
  ## to the same file ("/x" and "/x/"), and two assets can share a target;
  ## that is an error here, not a silent overwrite.
  for q in paths:
    if q == p: return true
  result = false

func parentDir(file: string): string =
  var slash = -1
  for i, c in file:
    if c == '/': slash = i
  if slash <= 0:
    result = ""
  else:
    result = file[0 ..< slash]

func safeRel(p: string): bool =
  ## A manifest entry must stay inside outDir: relative, no "..".
  if p.len == 0: return false
  if p[0] == '/': return false
  var i = 0
  while i + 1 < p.len:
    if p[i] == '.' and p[i + 1] == '.':
      return false
    inc i
  result = true

proc readManifest(outDir: string): seq[string] =
  ## The files the previous build wrote, relative to outDir. A missing or
  ## unreadable manifest means "nothing to prune".
  result = @[]
  var text = ""
  try:
    text = readFile(outDir & "/" & ManifestName)
  except:
    return
  for line in text.splitLines():
    if line.len > 0 and safeRel(line):
      result.add line

proc writeManifest(outDir: string; owned: openArray[string]) =
  ## The list of files this build owns. Only these are ever pruned.
  var text = ""
  for p in owned:
    text.add p
    text.add '\n'
  try:
    writeFile(outDir & "/" & ManifestName, text)
  except:
    discard   # the site is written; the manifest is housekeeping

proc prune(outDir: string; keep: openArray[string]; report: var BuildReport) =
  ## Delete what the previous build wrote and this one did not, then drop the
  ## directories that became empty. A file that was never claimed survives.
  let previous = readManifest(outDir)
  for p in previous:
    if hasPath(keep, p):
      continue
    let full = outDir & "/" & p
    try:
      removeFile(path(full))
      report.removed.add full
    except:
      discard   # already gone
    var dir = parentDir(full)
    while dir.len > outDir.len:
      # Only empty directories: tryRemoveFinalDir never recurses, and a
      # non-empty one just fails and stops the climb.
      discard tryRemoveFinalDir(path(dir))
      dir = parentDir(dir)

proc ensureDir(dir: string) =
  if dir.len > 0:
    try:
      createDir(path(dir))
    except:
      discard

proc writeSite*(s: Site): Result[BuildReport, BuildError] =
  ## Writes every sheet and every declared asset under `s.outDir`, then
  ## prunes what the previous build wrote and this one did not.
  var report = BuildReport(files: @[], removed: @[], bytes: 0)

  if s.outDir.len == 0:
    return err(BuildError(path: s.outDir,
                          detail: "empty output directory (use \".\" to write here)"))

  try:
    createDir(path(s.outDir))
  except:
    return err(BuildError(path: s.outDir,
                          detail: "cannot create output directory"))

  var written: seq[string] = @[]   # full paths, for the duplicate check
  var owned: seq[string] = @[]     # the same paths, relative to outDir

  let items = s.assets.items
  for a in items:
    let publicPath = assetUrl(s.assets, a)      # "/assets/site-x.css"
    let target = s.outDir & publicPath
    if hasPath(written, target):
      return err(BuildError(path: target, detail: "duplicate output path"))
    ensureDir(parentDir(target))
    try:
      writeFile(target, a.content)
    except:
      return err(BuildError(path: target, detail: "cannot write asset"))
    written.add target
    owned.add publicPath[1 .. ^1]               # "assets/site-x.css"
    report.files.add target
    report.bytes += a.content.len

  let sheets = s.sheets
  for sh in sheets:
    let rel = sheetFile(normalizeRoute(sh.path))
    let file = s.outDir & "/" & rel
    if hasPath(written, file):
      return err(BuildError(path: file, detail: "duplicate output path"))
    ensureDir(parentDir(file))
    let html = render(sh.doc)
    try:
      writeFile(file, html)
    except:
      return err(BuildError(path: file, detail: "cannot write page"))
    written.add file
    owned.add rel
    report.files.add file
    report.bytes += html.len

  prune(s.outDir, owned, report)
  writeManifest(s.outDir, owned)
  result = ok(report)
