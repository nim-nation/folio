## folio — a page is a value; folio writes it.
##
## The core knows std only: no HTTP, no JSON, no files, no parser, no plugin.
## A view is a plain typed proc: `proc home(v: Home): Doc`.
import ./folio/doc
import ./folio/attrs
import ./folio/elements

export doc
export attrs
export elements
