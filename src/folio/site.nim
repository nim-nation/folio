## folio/site — the manifest: routes, assets, output directory.
##
## One value, two consumers: `writeSite` writes it, `siteRouter` mounts it.
## Nothing in it is a literal written twice.
import ./doc
import stratus/assets

type
  Sheet* = object
    path*: string   ## the route, normalized: "/", "/precios"
    doc*: Doc

  Site* = object
    sheets*: seq[Sheet]
    assets*: Assets
    outDir*: string  ## "dist"

func normalizeRoute*(path: string): string =
  ## The one normal form of a route: leading slash, no trailing slash.
  ## "/" stays "/"; "" and "///" become "/". Both terminals normalize, so
  ## "/x" and "/x/" cannot be one page on disk and two routes on the wire.
  var a = 0
  var b = path.len
  while a < b and path[a] == '/': inc a
  while b > a and path[b - 1] == '/': dec b
  if a == b:
    return "/"
  result = "/"
  result.add path[a ..< b]

proc newSite*(sheets: openArray[Sheet]; assets: Assets; outDir = "dist"): Site =
  result = Site(assets: assets, outDir: outDir)
  for s in sheets:
    result.sheets.add Sheet(path: normalizeRoute(s.path), doc: s.doc)
