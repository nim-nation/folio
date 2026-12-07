## folio/stratus — the only module that knows HTTP.
##
## A Doc is `IntoResponse`, so the terminal is the one the stack already has:
## `x.respond(doc)`. There is no second verb and no adapter in the handler.

import stratus/http
import ./doc
import ./build

proc htmlResponse*(d: Doc; status = 200): Response =
  ## A UTF-8 HTML body. The Doc has already escaped every value it carries.
  result = text(render(d), status)
  result.setHeader("Content-Type", "text/html; charset=utf-8")

proc intoResponse*(d: Doc): Response =
  result = htmlResponse(d)

proc sheetHandler(sheet: Sheet): Handler =
  ## A factory, not a loop closure: the parameter is a fresh location per
  ## call, so every route keeps its own Doc. Capturing the loop variable
  ## would leave every handler pointing at the last sheet.
  result = proc (x: Exchange) {.passive, closure.} =
    x.respond(sheet.doc)

proc mountSheets*(r: Router; sheets: seq[Sheet]): Router =
  ## One route per sheet, in the order the manifest declares them.
  result = r
  for s in sheets:
    result = result.get(s.path, sheetHandler(s))