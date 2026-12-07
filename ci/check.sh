#!/bin/sh
set -eu
root=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
cd "$root"
./ci/check_layering.sh
./ci/check_types.sh
./ci/check_attrs.sh
./run-tests.sh
./ci/check_examples.sh
echo "folio-check: ok"