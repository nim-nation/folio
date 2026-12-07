## The generator. `nimony c -r examples/site/build.nim`.
## No HTTP, no routes, no server: folio writes pages.

import std/[syncio, result, assertions]
import folio/assets
import folio/build
import ./site

let siteAssets = case assetsOf("examples/site/assets", @["site.css"])
  of Ok(a): a
  of Err(e): raiseAssert("assets: " & $e)
let report = writeSite("dist", site(siteAssets.url("site.css")), siteAssets)
case report
of Ok(r): echo "wrote ", r.files.len, " files, ", r.bytes, " bytes"
of Err(e): echo "build: ", $e