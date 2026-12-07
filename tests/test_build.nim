import std/[syncio, result, strutils]
import folio
import folio/build
import folio/assets
import ./harness

proc readOr(path: string): string =
  try:
    result = readFile(path)
  except:
    result = ""

type Simple = object
  title: string

view simple(Simple, "tests/views/simple.html")

# route -> file is inferred, never listed twice
eqStr(sheetFile("/"), "index.html", "root sheet")
eqStr(sheetFile("/precios"), "precios/index.html", "nested sheet")
eqStr(sheetFile("/precios/"), "precios/index.html", "trailing slash")
eqStr(sheetFile("nosotros"), "nosotros/index.html", "missing slash")

# assets: declared, hashed, and copied
let siteAssets = case assetsOf("tests/assets", @["site.css"])
  of Ok(a): a
  of Err(e): raiseAssert("assets: " & $e)

check(siteAssets.url("site.css").startsWith("/assets/site-"), "hashed url")
check(siteAssets.url("site.css").endsWith(".css"), "keeps extension")
eqStr(siteAssets.url("nope.css"), "", "unknown asset")

let outDir = "nimcache/site-test"
let report = writeSite(outDir, @[
  Sheet(path: "/", doc: simple(Simple(title: "Hola"))),
  Sheet(path: "/precios", doc: simple(Simple(title: "Precios")))], siteAssets)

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
  check(css.contains("color"), "asset copied")

harness.finish()