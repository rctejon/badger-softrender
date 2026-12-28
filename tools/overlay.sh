# Sourced by the other tools, in the guest. It lays this crate, its tests and badger_math out as packages of a new,
# temporary folder ($overlay). Rattle's own workspace builds them from there, so its checked `core` is reused and
# the toolchain's tree isn't changed.
# badger-math comes from the folder beside this repo. BADGER_ROOT=folder names another place, for a git worktree.
crate=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd) || exit 2
root=${BADGER_ROOT:-$crate/..}; rattle=${RATTLE_DIR:-/opt/badger/rattle/rattle}
overlay=$(mktemp -d) || exit 2; trap 'rm -rf "$overlay"' EXIT

lay() { # FROM NAME
  [ -f "$1/BUILD.bazel" ] || { echo "FAIL overlay: no crate in $1 (set BADGER_ROOT to the folder that holds badger-math)"; exit 2; }
  mkdir "$overlay/$2" && cp "$1/BUILD.bazel" "$overlay/$2" || exit 2
  local folder
  for folder in src specs proofs lemmas; do
    [ ! -d "$1/$folder" ] || cp -r "$1/$folder" "$overlay/$2" || exit 2
  done
}
lay "$root/badger-math" badger_math
lay "$crate" badger_softrender
lay "$crate/tests/scenes" softrender_scenes
lay "$crate/tests/checks" softrender_checks

build() { (cd "$rattle" && bazel build --package_path="%workspace%:$overlay" --symlink_prefix=/ --noshow_progress "$@"); }
# Where the build left a program.
program() { (cd "$rattle" && echo "$(bazel info --ui_event_filters=-info --noshow_progress bazel-bin 2>/dev/null)/$1/$1"); }
