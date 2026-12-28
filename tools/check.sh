#!/bin/bash
# Guest: the source rules, the proof rules, and the real build, which compiles the crate and checks its proofs.
# One PASS or FAIL line each. Exit 0 only if all pass. Usage: [BADGER_ROOT=folder] tools/check.sh
set -uo pipefail
. "$(dirname "$0")/overlay.sh"
failed=0
line() { echo "$1 $2: $3"; [ "$1" = PASS ] || failed=1; }

# No way around the proofs, not even in a comment, and no float types. A decimal such as 0.5 may stand only in a line
# that is all comment.
words='unsafe|unconfined|unproved|axioms|proved *= *False|\bf(32|64)\b'
decimal='(.*[^A-Za-z0-9_.])?[0-9][0-9_]*(\.[0-9]|[eE][-+]?[0-9])'
source=$(grep -rnE '' "$crate/src" "$crate/BUILD.bazel") && [ -n "$source" ] || { echo "FAIL source rules: couldn't read the source"; exit 2; }
if grep -E "^[^:]*:[0-9]+:.*($words)" <<< "$source" ||
  grep -vE '^[^:]*:[0-9]+:[[:space:]]*//' <<< "$source" | grep -E "^[^:]*:[0-9]+:$decimal"; then
  line FAIL "source rules" "the lines above are forbidden"
else
  line PASS "source rules" "0 unsafe, unconfined, unproved or float in $(find "$crate/src" -type f | wc -l) source files"
fi

# In the AnTT files: no axioms, and no holes (`?`, `?name` or `{! .. !}`), outside comments. The build refuses these too.
# A `?` inside a name, as in `get_elem?`, is no hole.
rules='(^|[^[:alnum:]_])axiom([^[:alnum:]_]|$)|Prim\.Axiom|\{!|(^|[^[:alnum:]_])\?'
files=$(find "$crate/specs" "$crate/proofs" -name '*.antt' | sort) && [ -n "$files" ] || { echo "FAIL proof rules: found no AnTT files"; exit 2; }
bad=0
while read -r file; do
  if found=$(sed -E 's/(^|[[:space:]])--.*//' "$file" | grep -nE "$rules"); then echo "$file:"; echo "$found"; bad=1; fi
done <<< "$files"
if [ $bad = 0 ]; then line PASS "proof rules" "0 axioms or holes in $(wc -l <<< "$files") AnTT files"
else line FAIL "proof rules" "the lines above are forbidden"; fi

if build //badger_softrender:badger_softrender > "$overlay/log" 2>&1; then
  line PASS "proofs" "badger_softrender builds with 0 open goals"
else
  cat "$overlay/log"; line FAIL "proofs" "the build above failed"
fi
exit $failed
