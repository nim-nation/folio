#!/bin/sh
# The one-file example, both modes: static writes dist/, serve compiles
# without running (the server is exercised live, not in CI).
set -eu
root=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
nimony=${NIMONY:-nimony}
cd "$root"
loam="$root/../loam/src"
mkdir -p "$root/nimcache"

"$nimony" c -d:folioStatic -p:src -p:"$loam" -o:"$root/nimcache/check-site-static" examples/site/site.nim
"$nimony" c -p:src -p:"$loam" -o:"$root/nimcache/check-site-serve" examples/site/site.nim
# the static mode is also a run: dist/ is gitignored
"$root/nimcache/check-site-static" >/dev/null
test -f dist/index.html && test -f dist/precios/index.html && test -f dist/nosotros/index.html
set -- dist/assets/site-*.css
test -f "$1"
echo "examples: ok"