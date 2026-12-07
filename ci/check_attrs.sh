#!/bin/sh
# attr("href", v) escapes as TEXT and lets javascript: through. The URL/CSS
# attributes must go through the vocabulary in folio/attrs (href(), src(),
# style(), ...), which is where the escaping context is chosen now.
# attrs.nim itself is the one allowed place to spell attr("href", url(v)).
set -eu
root=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
cd "$root"
hits=$(grep -rnE 'attr\("(href|src|action|formaction|cite|poster|style)"' src examples 2>/dev/null | grep -v 'src/folio/attrs\.nim:' || true)
if [ -n "$hits" ]; then
  echo "folio-attrs: FAIL (use href()/src()/style() — attr() escapes as text)"
  echo "$hits"
  exit 1
fi
echo "folio-attrs: ok"