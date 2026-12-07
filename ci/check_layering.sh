#!/bin/sh
# The core must compile without a framework. A probe that imports folio and
# folio/parse is built with a depfile; a reach into stratus or vessel fails.
set -eu
root=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
nimony=${NIMONY:-nimony}
tmp=$(mktemp -d "${TMPDIR:-/tmp}/folio-dep.XXXXXX")
trap 'rm -rf "$tmp"' EXIT

cat > "$tmp/probe.nim" <<'EOF'
import folio
import folio/parse
let d = raw("<p>x</p>")
discard render(d)
discard parseTemplate("x.html", "<p>y</p>")
EOF

cd "$root"
if ! "$nimony" c -p:"$root/src" --depfile:"$tmp/dep.nif" "$tmp/probe.nim" >/dev/null 2>&1; then
  echo "folio-layering: FAIL (probe did not compile)"
  exit 1
fi

if grep -Eq 'stratus|vessel|siphon|breeze|httpserver|folio/(stratus|build|assets)' "$tmp/dep.nif"; then
  echo "folio-layering: FAIL (core depends on a framework or an adapter)"
  grep -Eo '[^"]*(stratus|vessel|siphon|breeze|httpserver)[^"]*' "$tmp/dep.nif" | sort -u
  exit 1
fi
echo "folio-layering: ok"