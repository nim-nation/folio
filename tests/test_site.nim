import std/[syncio, result, strutils]
import std/dirs, std/paths
import folio
import folio/build
import stratus/assets
import folio/site
import ./harness

proc readOr(path: string): string =
  try:
    result = readFile(path)
  except:
    result = ""

proc existsAt(path: string): bool =
  try:
    discard readFile(path)
    result = true
  except:
    result = false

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

# the prefix has one normal form: every spelling is the same URL
let prefixedForms = ["/assets/", "/assets", "assets", "assets/", "//assets//"]
for form in prefixedForms:
  let formAssets = case assetsOf("tests/assets", @["site.css"], form)
    of Ok(a): a
    of Err(e): raiseAssert("assets: " & $e)
  eqStr(formAssets.prefix, "/assets/", "prefix normalized: " & form)
  eqStr(formAssets.url("site.css"), siteAssets.url("site.css"),
        "prefix url: " & form)

let rootPrefix = case assetsOf("tests/assets", @["site.css"], "")
  of Ok(a): a
  of Err(e): raiseAssert("assets: " & $e)
eqStr(rootPrefix.prefix, "/", "empty prefix is the root")
eqStr(rootPrefix.url("site.css"), "/" & rootPrefix.items[0].target, "root url")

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

# a prefix without its trailing slash writes exactly where the URL points
let oddPrefix = case assetsOf("tests/assets", @["site.css"], "/assets")
  of Ok(a): a
  of Err(e): raiseAssert("assets: " & $e)
let oddOut = "nimcache/site-prefix"
let oddSite = newSite(@[
  Sheet(path: "/", doc: el("link", [href(oddPrefix.url("site.css"))]))],
  oddPrefix, oddOut)
case writeSite(oddSite)
of Err(e):
  raiseAssert("writeSite prefix: " & $e)
of Ok(r):
  eqInt(r.files.len, 2, "prefix build: one page, one asset")
  check(existsAt(oddOut & oddPrefix.url("site.css")),
        "asset at the normalized URL")
  check(not existsAt(oddOut & "/assets" & oddPrefix.items[0].target),
        "no asset at the un-normalized path")
  check(readOr(oddOut & "/index.html").contains(oddPrefix.url("site.css")),
        "the page links to the written path")

# a nested asset name is a nested output path and a multi-segment URL
let nested = case assetsOf("tests/assets", @["sub/icon.svg"])
  of Ok(a): a
  of Err(e): raiseAssert("assets: " & $e)
check(nested.url("sub/icon.svg").startsWith("/assets/sub/icon-"),
      "nested asset keeps its directory")
let nestedOut = "nimcache/site-nested"
case writeSite(newSite(@[Sheet(path: "/", doc: el("p", [], text("n")))],
                       nested, nestedOut))
of Err(e):
  raiseAssert("writeSite nested: " & $e)
of Ok(r):
  eqInt(r.files.len, 2, "nested build: one page, one asset")
  check(existsAt(nestedOut & nested.url("sub/icon.svg")),
        "nested asset written under its directory")

# a rebuild drops what it wrote before and no longer writes, and never
# touches a file it does not own
let pruneOut = "nimcache/site-prune"
try:
  removeDir(path(pruneOut))   # a cold output directory for the first build
except:
  discard
let v1 = Assets(items: @[Asset(name: "site.css", source: "a",
                               target: "site-aaaa.css", content: "one")],
                prefix: "/assets/")
let v2 = Assets(items: @[Asset(name: "site.css", source: "b",
                               target: "site-bbbb.css", content: "two")],
                prefix: "/assets/")
case writeSite(newSite(@[Sheet(path: "/", doc: el("p", [], text("1")))],
                       v1, pruneOut))
of Err(e):
  raiseAssert("writeSite prune v1: " & $e)
of Ok(r):
  eqInt(r.removed.len, 0, "first build removes nothing")
  check(existsAt(pruneOut & "/assets/site-aaaa.css"), "first asset written")
try:
  writeFile(pruneOut & "/keep.txt", "mine")
except:
  raiseAssert("cannot seed keep.txt")
case writeSite(newSite(@[Sheet(path: "/", doc: el("p", [], text("2")))],
                       v2, pruneOut))
of Err(e):
  raiseAssert("writeSite prune v2: " & $e)
of Ok(r):
  eqInt(r.removed.len, 1, "stale asset removed")
  check(not existsAt(pruneOut & "/assets/site-aaaa.css"), "old asset gone")
  check(existsAt(pruneOut & "/assets/site-bbbb.css"), "new asset written")
  check(existsAt(pruneOut & "/keep.txt"), "a foreign file survives")
  let manifest = readOr(pruneOut & "/.folio-manifest")
  check(manifest.contains("assets/site-bbbb.css"), "manifest lists the new asset")
  check(not manifest.contains("site-aaaa.css"), "manifest drops the old asset")

# an empty outDir would mean the filesystem root
let noOut = newSite(@[Sheet(path: "/", doc: el("p", [], text("x")))],
                    siteAssets, "")
case writeSite(noOut)
of Ok(r):
  check(false, "empty outDir is an error")
of Err(e):
  check(($e).contains("empty output directory"), "empty outDir is an error")

# "/x" and "/x/" are one page: the writer rejects the duplicate instead of
# letting the second sheet silently win (the server rejects it at seal()).
let dupSite = newSite(@[
  Sheet(path: "/x", doc: el("h1", [], text("A"))),
  Sheet(path: "/x/", doc: el("h1", [], text("B")))],
  siteAssets, "nimcache/site-dup")
eqStr(dupSite.sheets[0].path, "/x", "route as written")
eqStr(dupSite.sheets[1].path, "/x", "trailing slash normalized")
case writeSite(dupSite)
of Ok(r):
  check(false, "duplicate output path is an error")
of Err(e):
  check(($e).contains("duplicate output path"), "duplicate output path is an error")

harness.finish()