#!/bin/sh
# The core must compile without a framework. Two probes are built with
# depfiles: `folio` (doc + attrs) may reach neither a framework nor an
# adapter; `folio/site` (the manifest) may reach `folio/assets` but no
# framework. A reach into stratus, vessel, jot or glyph fails.
set -eu
root=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
nimony=${NIMONY:-nimony}
tmp=$(mktemp -d "${TMPDIR:-/tmp}/folio-dep.XXXXXX")
trap 'rm -rf "$tmp"' EXIT

cat > "$tmp/probe.nim" <<'EOF'
import folio
let d = el("p", [attr("class", "x")], text("hi"))
discard render(d)
EOF

cat > "$tmp/probe2.nim" <<'EOF'
import folio/site
import folio/assets
let s = newSite([], Assets(items: @[], prefix: "/assets/"), "dist")
discard s.sheets.len
EOF

cd "$root"
if ! "$nimony" c -p:"$root/src" --depfile:"$tmp/dep.nif" "$tmp/probe.nim" >/dev/null 2>&1; then
  echo "folio-layering: FAIL (probe did not compile)"
  exit 1
fi

if grep -Eq 'stratus|vessel|siphon|breeze|jot|glyph|httpserver|folio/(stratus|build|assets)' "$tmp/dep.nif"; then
  echo "folio-layering: FAIL (core depends on a framework or an adapter)"
  grep -Eo '[^"]*(stratus|vessel|siphon|breeze|jot|glyph|httpserver)[^"]*' "$tmp/dep.nif" | sort -u
  exit 1
fi

if ! "$nimony" c -p:"$root/src" --depfile:"$tmp/dep2.nif" "$tmp/probe2.nim" >/dev/null 2>&1; then
  echo "folio-layering: FAIL (site probe did not compile)"
  exit 1
fi

if grep -Eq 'stratus|vessel|siphon|breeze|jot|glyph|httpserver' "$tmp/dep2.nif"; then
  echo "folio-layering: FAIL (folio/site depends on a framework)"
  grep -Eo '[^"]*(stratus|vessel|siphon|breeze|jot|glyph|httpserver)[^"]*' "$tmp/dep2.nif" | sort -u
  exit 1
fi
echo "folio-layering: ok"