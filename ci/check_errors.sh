#!/bin/sh
# Template errors must point at the .html, not at the call site. The plugin
# interns the template path in the NIF pool; this is the test of that promise.
set -eu
root=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
nimony=${NIMONY:-nimony}
tmp=$(mktemp -d "${TMPDIR:-/tmp}/folio-err.XXXXXX")
trap 'rm -rf "$tmp"' EXIT

cat > "$tmp/probe.nim" <<EOF
import folio

type Bad = object
  title: string

view bad(Bad, "$root/tests/views/bad.html")
EOF

cd "$root"
if "$nimony" c -p:"$root/src" --nimcache:"$tmp/nimcache" "$tmp/probe.nim" >"$tmp/out" 2>&1; then
  echo "folio-errors: FAIL (the bad template compiled)"
  exit 1
fi
if ! grep -q "tests/views/bad.html(1, 2)" "$tmp/out"; then
  echo "folio-errors: FAIL (the error does not point at the template)"
  head -5 "$tmp/out"
  exit 1
fi
echo "folio-errors: ok"