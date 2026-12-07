import std/[syncio, result, strutils]
import folio
import folio/build
import folio/assets
import folio/site
import ./harness

proc readOr(path: string): string =
  try:
    result = readFile(path)
  except:
    result = ""

# route -> file is inferred, never listed twice
eqStr(sheetFile("/"), "index.html", "root sheet")
eqStr(sheetFile("/precios"), "precios/index.html", "nested sheet")
eqStr(sheetFile("/precios/"), "precios/index.html", "trailing slash")
eqStr(sheetFile("nosotros"), "nosotros/index.html", "missing slash")

# assets: declared, hashed, and their bytes kept in memory
let siteAssets = case assetsOf("tests/assets", @["site.css"])
  of Ok(a): a
  of Err(e): raiseAssert("assets: " & $e)

check(siteAssets.url("site.css").startsWith("/assets/site-"), "hashed url")
check(siteAssets.url("site.css").endsWith(".css"), "keeps extension")
eqStr(siteAssets.url("nope.css"), "", "unknown asset")
eqInt(siteAssets.count(), 1, "asset count")
eqStr(siteAssets.items[0].content, readOr("tests/assets/site.css"),
      "asset content is the hashed bytes")

# the manifest is one value
let one = newSite(@[Sheet(path: "/", doc: el("h1", [], text("Hola")))],
                  siteAssets, "nimcache/site-test")
eqInt(one.sheets.len, 1, "newSite sheets")
eqStr(one.outDir, "nimcache/site-test", "newSite outDir")
eqStr(one.assets.prefix, "/assets/", "newSite assets prefix")
eqStr(one.sheets[0].path, "/", "newSite sheet path")

let outDir = "nimcache/site-test"
let manifest = newSite(@[
  Sheet(path: "/", doc: el("h1", [], text("Hola"))),
  Sheet(path: "/precios", doc: el("h1", [], text("Precios")))],
  siteAssets, outDir)
let report = writeSite(manifest)

case report
of Err(e):
  raiseAssert("writeSite: " & $e)
of Ok(r):
  eqInt(r.files.len, 3, "two pages and one asset")
  let home = readOr(outDir & "/index.html")
  check(home.contains("<h1>Hola</h1>"), "home written")
  let pricing = readOr(outDir & "/precios/index.html")
  check(pricing.contains("<h1>Precios</h1>"), "nested page written")
  let css = readOr(outDir & siteAssets.url("site.css"))
  eqStr(css, siteAssets.items[0].content, "asset written verbatim")

harness.finish()