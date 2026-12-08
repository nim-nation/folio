#!/bin/sh
# The one-file example, both modes: static writes dist/, serve compiles
# without running (the server is exercised live, not in CI).
set -eu
root=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
nimony=${NIMONY:-nimony}
cd "$root"
loam="$root/../loam/src"
mkdir -p "$root/nimcache"
# a stale dist/ would make the assertions below pass on artefacts of an
# earlier run; start from a cold output directory (writeSite also prunes
# what it wrote last time, but the first build of a clean dir is the test)
rm -rf "$root/dist"

"$nimony" c -d:folioStatic -p:src -p:"$loam" -o:"$root/nimcache/check-site-static" examples/site/site.nim
"$nimony" c -p:src -p:"$loam" -o:"$root/nimcache/check-site-serve" examples/site/site.nim
"$nimony" c -p:src -o:"$root/nimcache/check-tags" examples/tags/tags.nim
# the static mode is also a run: dist/ is gitignored
"$root/nimcache/check-site-static" >/dev/null
"$root/nimcache/check-tags" | grep -q '<folio-card data-kind="demo">'
test -f dist/index.html && test -f dist/precios/index.html && test -f dist/nosotros/index.html
set -- dist/assets/site-*.css
test -f "$1"
test -f dist/.folio-manifest   # what the next build is allowed to prune
echo "examples: ok"