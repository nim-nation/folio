#!/bin/sh
# The type check lives at the call site now: a non-Doc child (or attribute
# value) must NOT compile, because kids are `varargs[Doc]`. There is no
# plugin left to point at a template file; the compiler must say Doc.
set -eu
root=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
nimony=${NIMONY:-nimony}
tmp=$(mktemp -d "${TMPDIR:-/tmp}/folio-types.XXXXXX")
trap 'rm -rf "$tmp"' EXIT

cat > "$tmp/probe.nim" <<'EOF'
import folio
type User = object
  name: string
let u = User(name: "x")
discard el("p", [], u)
EOF

cat > "$tmp/probe2.nim" <<'EOF'
import folio
type User = object
  name: string
let u = User(name: "x")
discard el("p", [u], [])
EOF

cd "$root"
if "$nimony" c -p:"$root/src" --nimcache:"$tmp/nimcache" "$tmp/probe.nim" >"$tmp/out" 2>&1; then
  echo "folio-types: FAIL (a non-Doc child compiled)"
  exit 1
fi
if ! grep -Eq 'Doc|Type mismatch' "$tmp/out"; then
  echo "folio-types: FAIL (the error does not mention Doc or the mismatch)"
  head -5 "$tmp/out"
  exit 1
fi

if "$nimony" c -p:"$root/src" --nimcache:"$tmp/nimcache2" "$tmp/probe2.nim" >"$tmp/out2" 2>&1; then
  echo "folio-types: FAIL (a non-Attr attribute compiled)"
  exit 1
fi
if ! grep -Eq 'Attr|Type mismatch' "$tmp/out2"; then
  echo "folio-types: FAIL (the attribute error does not mention Attr or the mismatch)"
  head -5 "$tmp/out2"
  exit 1
fi
echo "folio-types: ok"