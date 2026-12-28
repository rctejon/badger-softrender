#!/bin/bash
# Guest: breaks the crate in four ways, one edit each on a copy. Two copies have to fail in the proofs, with the goals
# that we expect. Two have to build, and then fail the tests in the way that we expect.
# Exit 0 only if all four are rejected so, and the unbroken crate passes. Usage: [BADGER_ROOT=folder] tools/negative-control.sh
#
# Each copy has its own crate name, so one real build does them all. The unbroken crate is in that build too: if it
# fails, a rejection says nothing.
set -uo pipefail
. "$(dirname "$0")/overlay.sh"
cat > "$overlay/controls.py" <<'P'
"""controls.py edit OVERLAY : writes the broken copies.   controls.py judge OVERLAY : reads the logs there."""
import re, shutil, sys
from pathlib import Path

# (what, file, text that must be there once, its replacement, what has to happen)
# {function: goals} are the only goals that may stay open. A test's name and pattern is the FAIL line that has to appear.
CONTROLS = [
    ("the box isn't cut to the picture", "src/tiles.rt",
     "    let from = if from < 0 { 0 } else { from };\n    let to = if to > last { last } else { to };\n", "",
     {"tiles-range": {"cast-result", "cast-result-2", "returns"}}),
    ("no near plane", "src/clip.rt",
     "pub const NEAR: i32 = 4096;", "pub const NEAR: i32 = i32::MIN;",
     {"screen-project": {"div_euclid-allowed"}}),
    ("no top-left rule", "src/face.rt",
     "    q.y < p.y || (q.y == p.y && q.x > p.x)\n", "    true\n",
     ("shared edges, tiles", r"200 pairs, .* [1-9]\d* doubles, 0 gaps")),
    # With the test turned round, nothing says that the new depth fits. So the copy keeps the old one.
    ("the depth test turned round", "src/tiles.rt",
     "            if sum < stored as i64 * s.area {\n                prove! { pos 0 ≤ℤ sum };\n"
     "                depths[i] = divided(sum, s.area, stored);\n",
     "            if sum > stored as i64 * s.area {\n                prove! { pos 0 ≤ℤ sum };\n"
     "                depths[i] = Depth { z: stored };\n",
     ("golden picture", r"40 boxes .*hash (?P<now>[0-9a-f-]+), expected (?!(?P=now)$)[0-9a-f-]+")),
]
CRATES = ("badger_softrender", "softrender_scenes", "softrender_checks")

def edit(overlay):
    for number, (what, file, old, new, _) in enumerate(CONTROLS, 1):
        for crate in CRATES:
            shutil.copytree(overlay / crate, overlay / f"{crate}_control{number}")
        path = overlay / f"badger_softrender_control{number}" / file
        text = path.read_text() if path.exists() else ""
        if text.count(old) != 1:
            sys.exit(f"CONTROL {number} FAIL {what}: {file} has the text to change {text.count(old)} times, not once")
        path.write_text(text.replace(old, new))
        for crate in CRATES:
            for path in (overlay / f"{crate}_control{number}").rglob("*"):
                if path.is_file():
                    path.write_text(re.sub("|".join(CRATES), rf"\g<0>_control{number}", path.read_text()))

def open_goals(log):
    """For each crate that failed, its open goals as {function: goals}, and any other errors."""
    crates, goals, function = {}, {}, None
    for line in log.splitlines():
        if failed := re.match(r"ERROR: .*?//(\w+):", line):
            goals, others = crates.setdefault(failed[1], ({}, []))
            function = None
        elif crates and (error := re.match(r"error: (.*)", line)):
            left = re.match(r"`(\S+)` has goals that", error[1])
            function = left[1] if left else None
            if left:
                goals.setdefault(function, set())
            else:
                others.append(error[1])
        elif function and (goal := re.match(r" +goal ([^\s,]+)", line)):
            goals[function].add(goal[1])
    return crates

def judge(overlay):
    crates, passed = open_goals((overlay / "log").read_text()), 0
    for number, (what, _, _, _, expected) in enumerate(CONTROLS, 1):
        broken = {crate: found for crate, found in crates.items() if crate.endswith(f"_control{number}")}
        if isinstance(expected, dict):
            goals, others = broken.get(f"badger_softrender_control{number}", ({}, []))
            good = goals == expected and not others and len(broken) == 1
            says = "; ".join(f"open in {f}: {', '.join(sorted(g))}" for f, g in goals.items()) or f"no open goal {others}"
        else:
            run = overlay / f"run{number}"
            lines = run.read_text().splitlines() if run.exists() else []
            name, pattern = expected
            line = next((l for l in lines if l.startswith(f"FAIL {name}: ")), None)
            good = not broken and line is not None and re.fullmatch(pattern, line.removeprefix(f"FAIL {name}: ")) is not None
            says = line or f"no failure of '{name}' ({len(lines)} lines of output, build errors in {sorted(broken)})"
        passed += good
        print(f"CONTROL {number} {'PASS rejected' if good else 'FAIL'}: {what}: {says}")
    print(f"{passed} of {len(CONTROLS)} rejected as expected")
    return passed == len(CONTROLS)

if sys.argv[1] == "edit":
    edit(Path(sys.argv[2]))
else:
    sys.exit(0 if judge(Path(sys.argv[2])) else 1)
P
python3 -I "$overlay/controls.py" edit "$overlay" || exit 2

s=badger_softrender_control c=softrender_checks_control
build --keep_going //softrender_checks:softrender_checks //${s}1:${s}1 //${s}2:${s}2 //${c}3:${c}3 //${c}4:${c}4 > "$overlay/log" 2>&1
for number in 3 4; do
  # An old program may still lie there from an earlier run, so it only counts if this build made it.
  if build //$c$number:$c$number > /dev/null 2>&1; then "$(program $c$number)" > "$overlay/run$number" 2>&1; fi
done
python3 -I "$overlay/controls.py" judge "$overlay"; code=$?
if build //softrender_checks:softrender_checks > "$overlay/unbroken" 2>&1 && "$(program softrender_checks)" > "$overlay/run" 2>&1; then
  echo "PASS unbroken: the crate itself builds and passes its tests"
else
  cat "$overlay/unbroken"; cat "$overlay/run" 2>/dev/null; echo "FAIL unbroken: the crate itself doesn't pass, so the controls say nothing"; code=1
fi
[ $code = 0 ] || [ -z "${VERBOSE:-}" ] || cat "$overlay/log"
exit $code
