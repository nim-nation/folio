#!/bin/sh
# The core must compile without a framework. Two probes are built with
# depfiles: `folio` (doc + attrs) may reach neither a framework nor an
# adapter; `folio/site` (the manifest) may reach exactly `stratus/assets`
# (std only, the declared-files value). The HTTP kernel, vessel, jot or
# glyph still fail.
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
import stratus/assets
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

if ! "$nimony" c -p:"$root/src" -p:"$root/deps/stratus/src" \
    --depfile:"$tmp/dep2.nif" "$tmp/probe2.nim" >/dev/null 2>&1; then
  echo "folio-layering: FAIL (site probe did not compile)"
  exit 1
fi

if grep -Eq 'vessel|siphon|breeze|jot|glyph|httpserver' "$tmp/dep2.nif"; then
  echo "folio-layering: FAIL (folio/site depends on a framework)"
  grep -Eo '[^"]*(vessel|siphon|breeze|jot|glyph|httpserver)[^"]*' "$tmp/dep2.nif" | sort -u
  exit 1
fi

# folio/site may reach exactly stratus/assets: the declared-files value, std
# only. The HTTP kernel (stratus/http, stratus/serve, the umbrella) stays out.
bad_stratus=$(grep -Eo '"[^"]*/stratus/[^"]*"' "$tmp/dep2.nif" |
  sed 's/^"//; s/"$//' | grep -v '/stratus/assets\.nim$' || true)
bad_umbrella=$(grep -Eo '"[^"]*/stratus\.nim"' "$tmp/dep2.nif" || true)
if [ -n "$bad_stratus" ] || [ -n "$bad_umbrella" ]; then
  echo "folio-layering: FAIL (folio/site reaches the stratus HTTP layer)"
  printf '%s\n%s\n' "$bad_stratus" "$bad_umbrella" | grep -v '^$' | sort -u
  exit 1
fi
echo "folio-layering: ok"
