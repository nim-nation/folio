#!/bin/sh
# Editing a template must rebuild, without touching the .nim. That is what
# dependsOn() buys and what a macro reading a file would not get.
set -eu
root=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
nimony=${NIMONY:-nimony}
tmp=$(mktemp -d "${TMPDIR:-/tmp}/folio-dep.XXXXXX")
trap 'rm -rf "$tmp"' EXIT

cat > "$tmp/t.html" <<'EOF'
<section><h1>{{ v.title }}</h1></section>
EOF

cat > "$tmp/probe.nim" <<EOF
import std/syncio
import folio

type Simple = object
  title: string

view simple(Simple, "$tmp/t.html")
echo render(simple(Simple(title: "Hola")))
EOF

cd "$root"
"$nimony" c -r -p:"$root/src" --nimcache:"$tmp/nimcache" "$tmp/probe.nim" >"$tmp/out1" 2>&1

cat > "$tmp/t.html" <<'EOF'
<section><h1>{{ v.title }}</h1><p>extra</p></section>
EOF

"$nimony" c -r -p:"$root/src" --nimcache:"$tmp/nimcache" "$tmp/probe.nim" >"$tmp/out2" 2>&1

if ! grep -q "extra" "$tmp/out2"; then
  echo "folio-depends: FAIL (the edited template was not picked up)"
  cat "$tmp/out2"
  exit 1
fi
echo "folio-depends: ok"