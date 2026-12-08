#!/bin/sh
# Release build for the build job: site example (serve variant; the static
# variant with -d:folioStatic is exercised by ci/check_examples.sh) + tags.
set -eu
root=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
nimony=${NIMONY:-nimony}
out=${BUILD_OUT:-bin}
mkdir -p "$out"
cd "$root"
"$nimony" c -d:release -o:"$out/site" examples/site/site.nim
"$nimony" c -d:release -o:"$out/tags" examples/tags/tags.nim
