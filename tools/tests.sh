#!/bin/bash
# Guest: builds the tests against the crate and runs them. One PASS or FAIL line per check, with counts.
# Exit 0 only if all pass. Usage: [BADGER_ROOT=folder] tools/tests.sh
set -uo pipefail
. "$(dirname "$0")/overlay.sh"
build //softrender_checks:softrender_checks > "$overlay/log" 2>&1 || { cat "$overlay/log"; echo "FAIL tests: the build above failed"; exit 1; }
"$(program softrender_checks)"
