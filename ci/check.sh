#!/bin/sh
set -eu
root=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
cd "$root"
./ci/check_layering.sh
./ci/check_types.sh
./ci/check_attrs.sh
# Tests live in run-tests.sh, a separate CI job (test stage).
# Examples are exercised by run-tests.sh (test stage).
echo "folio-check: ok"