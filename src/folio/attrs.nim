## folio/attrs — the attribute vocabulary.
##
## `href` filters the scheme, `style` filters CSS, everything else escapes as
## text. `attr("href", v)` is a bug: it escapes as text and lets `javascript:`
## through. `ci/check_attrs.sh` greps for it.
import std/strutils
import ./doc

# URL context — the exact set the old parser used for attribute escaping.
proc href*(v: string): Attr = attr("href", url(v))
proc src*(v: string): Attr = attr("src", url(v))
proc action*(v: string): Attr = attr("action", url(v))
proc formAction*(v: string): Attr = attr("formaction", url(v))
proc cite*(v: string): Attr = attr("cite", url(v))
proc poster*(v: string): Attr = attr("poster", url(v))

# CSS context.
proc style*(v: string): Attr = attr("style", css(v))

# Text context, spelled once because they are everywhere.
proc cls*(p: string): Attr = attr("class", p)

proc cls*(parts: openArray[string]): Attr =
  var joined = ""
  for i, p in parts:
    if i > 0: joined.add " "
    joined.add p
  result = attr("class", joined)

proc id*(v: string): Attr = attr("id", v)

func safeName(name: string): string =
  ## The net under the two helpers that build an attribute name from a
  ## parameter. `data("x onload=alert(1)", v)` would inject an attribute, so a
  ## name that is not `[a-z0-9_-]` collapses to "invalid": visible in
  ## devtools, harmless in a browser. Uppercase is folded, as HTML does.
  result = ""
  for c in name:
    case c
    of 'a'..'z', '0'..'9', '-', '_':
      result.add c
    of 'A'..'Z':
      result.add toLowerAscii(c)
    else:
      return "invalid"
  if result.len == 0:
    result = "invalid"

proc data*(name, v: string): Attr =
  ## `name` is a literal fragment ("current"), never data. Sanitized anyway:
  ## the name chooses markup, so it must not be able to become markup.
  attr("data-" & safeName(name), v)

proc aria*(name, v: string): Attr =
  ## Same rule as `data`: a literal fragment, sanitized as a net.
  attr("aria-" & safeName(name), v)