## folio/escape — the five dynamic contexts and their filters.
##
## The constructor chooses the context (`text`/`url`/`css`/`jsonScript` in
## doc.nim, the attribute vocabulary in attrs.nim), never at runtime: a value
## built for a URL attribute is filtered by escapeUrl forever, not "when it
## looks dangerous".
##
## The author's own markup is never passed through here. Literal text is
## emitted as written (`raw`); only values that come from the program are
## escaped.

import std/strutils

const
  HexDigits = "0123456789ABCDEF"

func hexByte(b: int): string =
  result = "%" & $HexDigits[(b shr 4) and 0xF] & $HexDigits[b and 0xF]

# ------------------------------------------------------------------- text --

func escapeText*(s: string): string =
  ## HTML text and attribute values: the five entities that matter.
  ## Quotes are included because the same function serves attribute values.
  result = ""
  for c in s:
    case c
    of '&': result.add "&amp;"
    of '<': result.add "&lt;"
    of '>': result.add "&gt;"
    of '"': result.add "&quot;"
    of '\'': result.add "&#39;"
    else: result.add c

# --------------------------------------------------------------------- url --

func schemeEnd(s: string): int =
  ## Index of the `:` that ends a scheme, or -1 when the value is relative
  ## (`/x`, `#x`, `?x`, `x`) or has no scheme before a path separator.
  for i, c in s:
    case c
    of ':': return i
    of '/', '?', '#': return -1
    of 'a'..'z', 'A'..'Z', '0'..'9', '+', '-', '.': discard
    else: return -1
  result = -1

func safeScheme(s: string): bool =
  ## The allowlist. `data:` is rejected wholesale: an image could still carry
  ## SVG script, and a landing page has no reason to inline one.
  let e = schemeEnd(s)
  if e < 0: return true
  var scheme = ""
  for i in 0 ..< e:
    scheme.add toLowerAscii(s[i])
  result = scheme == "http" or scheme == "https" or
           scheme == "mailto" or scheme == "tel"

func minimalPercent(s: string): string =
  ## Encode what breaks an attribute or a URL, keep the rest readable.
  result = ""
  for c in s:
    let b = ord(c)
    if b < 0x20 or c == ' ' or c == '"' or c == '<' or c == '>' or
       c == '`' or c == '\\':
      result.add hexByte(b)
    else:
      result.add c

func escapeUrl*(s: string): string =
  ## A complete URL. An unsafe scheme becomes `#`, which is a valid no-op
  ## link and makes the failure visible without breaking the page.
  if not safeScheme(s):
    result = "#"
  else:
    result = escapeText(minimalPercent(s))

# --------------------------------------------------------------------- css --

func escapeCss*(s: string): string =
  ## A single CSS value. Conservative on purpose: semicolons, colons, braces,
  ## quotes and angle brackets would let a value escape its declaration.
  ## Anything suspicious becomes `#` (invalid, harmless, visible in devtools).
  result = ""
  for c in s:
    case c
    of 'a'..'z', 'A'..'Z', '0'..'9', ' ', '.', ',', '#', '%', '-', '_',
       '(', ')', '/':
      result.add c
    else:
      return "#"
  let lower = toLowerAscii(result)
  if "expression" in lower or "javascript:" in lower:
    result = "#"

# -------------------------------------------------------------------- json --

func escapeJsonScript*(s: string): string =
  ## JSON text that will live inside `<script type="application/json">`.
  ## A literal `<` is the only byte that can close the element early.
  result = ""
  for c in s:
    if c == '<':
      result.add "\\u003c"
    else:
      result.add c