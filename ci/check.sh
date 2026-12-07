#!/bin/sh
set -eu
root=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
cd "$root"
./ci/check_layering.sh
./ci/check_errors.sh
./ci/check_depends.sh
./run-tests.sh
echo "folio-check: ok"