## folio/attrs — the attribute vocabulary.
##
## `href` filters the scheme, `style` filters CSS, everything else escapes as
## text. `attr("href", v)` is a bug: it escapes as text and lets `javascript:`
## through. `ci/check_attrs.sh` greps for it.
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
proc data*(name, v: string): Attr = attr("data-" & name, v)
proc aria*(name, v: string): Attr = attr("aria-" & name, v)