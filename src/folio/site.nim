## folio/site — the manifest: routes, assets, output directory.
##
## One value, two consumers: `writeSite` writes it, `siteRouter` mounts it.
## Nothing in it is a literal written twice.
import ./doc
import ./assets

type
  Sheet* = object
    path*: string   ## the route: "/", "/precios"
    doc*: Doc

  Site* = object
    sheets*: seq[Sheet]
    assets*: Assets
    outDir*: string  ## "dist"

proc newSite*(sheets: openArray[Sheet]; assets: Assets; outDir = "dist"): Site =
  result = Site(assets: assets, outDir: outDir)
  for s in sheets: result.sheets.add s