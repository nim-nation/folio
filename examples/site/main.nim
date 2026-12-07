## The server. Routes and nothing else: no data, no templates, no dist/.

import std/[syncio, logging, result, assertions]
import vessel
import stratus/http
import stratus/serve
import folio
import folio/stratus
import folio/assets
import loam/boot
import ./site

let env = loadOrExit(@["examples/site/.env"])
let siteAssets = case assetsOf("examples/site/assets", @["site.css"])
  of Ok(a): a
  of Err(e): raiseAssert("assets: " & $e)

proc main() {.passive, raises.} =
  let port = env.getPort("PORT", 8080'u16).valueOrExit()
  let app = stratus(newGraph())
    .mount("/", mountSheets(routes(), site(siteAssets.url("site.css"))))
  info("folio site on ", port)
  run(app, defaultConfig(port))
try:
  main()
except:
  echo "server failed"
