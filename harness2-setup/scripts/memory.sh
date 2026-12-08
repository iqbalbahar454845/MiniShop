#!/usr/bin/env bash
# Version control, rollback and persistence for the Harness² improvement library
# (the harnessing-level "persistent memory": adopted harnesses + EXPERIENCE.md lessons).
#
#   memory.sh init                         create the versioned store
#   memory.sh snapshot <library_dir> <msg> copy a library in and commit it (tagged snap-N)
#   memory.sh list                         show snapshot history
#   memory.sh rollback <rev> <library_dir> restore a library dir to snapshot <rev>
#   memory.sh bundle                       write a single-file git bundle (commit it to persist)
#   memory.sh restore                      rebuild the store from the bundle (new container)
#
# Store:  $H2_MEMORY_DIR  (default: <runtime>/memory, ignored by the outer repo)
# Bundle: $H2_MEMORY_BUNDLE (default: <runtime>/memory.bundle, tracked by the outer repo)
# No network access; only local git.
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
RUNTIME="${H2_RUNTIME_DIR:-$HERE/../runtime/vision-x}"
STORE="${H2_MEMORY_DIR:-$RUNTIME/memory}"
BUNDLE="${H2_MEMORY_BUNDLE:-$RUNTIME/memory.bundle}"
# Mirror src into dst exactly (deletions included), without needing rsync.
mirror() { mkdir -p "$2"; find "$2" -mindepth 1 -maxdepth 1 ! -name .keep -exec rm -rf {} +; cp -a "$1"/. "$2"/; rm -f "$2/.keep"; }
g() { git -C "$STORE" -c user.name="harness2-memory" -c user.email="memory@localhost" "$@"; }

cmd="${1:-}"; shift || true
case "$cmd" in
  init)
    mkdir -p "$STORE"
    if [ ! -d "$STORE/.git" ]; then
      git init -q -b main "$STORE"
      mkdir -p "$STORE/library"; touch "$STORE/library/.keep"
      g add -A && g commit -q -m "init empty memory store" && g tag snap-0
    fi
    echo "store: $STORE"; g log --oneline -1 ;;
  snapshot)
    src="${1:?library dir}"; msg="${2:-snapshot}"
    [ -d "$src" ] || { echo "no such dir: $src" >&2; exit 1; }
    mirror "$src" "$STORE/library"
    touch "$STORE/library/.keep"
    g add -A
    if g diff --cached --quiet; then echo "no change since $(g describe --tags --always)"; exit 0; fi
    n=$(( $(g tag -l 'snap-*' | wc -l) ))
    g commit -q -m "$msg" && g tag "snap-$n"
    echo "snap-$n $(g rev-parse --short HEAD) $msg"
    g show --stat --format= HEAD | tail -1 ;;
  list)
    g log --format='%h %ad %s%d' --date=iso ;;
  rollback)
    rev="${1:?revision or tag}"; dest="${2:?library dir}"
    g rev-parse -q --verify "$rev^{commit}" >/dev/null || { echo "unknown revision: $rev" >&2; exit 1; }
    tmp="$(mktemp -d)"; trap 'rm -rf "$tmp"' EXIT
    g archive "$rev" library | tar -x -C "$tmp"
    mkdir -p "$dest"
    mirror "$tmp/library" "$dest"
    echo "restored $dest to $rev ($(g rev-parse --short "$rev"))" ;;
  bundle)
    g bundle create "$BUNDLE" --all 2>&1 | tail -1
    git bundle verify "$BUNDLE" 2>&1 | tail -1
    ls -l "$BUNDLE" ;;
  restore)
    [ -f "$BUNDLE" ] || { echo "no bundle at $BUNDLE" >&2; exit 1; }
    [ -e "$STORE/.git" ] && { echo "store already exists: $STORE" >&2; exit 1; }
    git clone -q -b main "$BUNDLE" "$STORE"
    git -C "$STORE" fetch -q --tags "$BUNDLE" '+refs/tags/*:refs/tags/*'
    echo "restored store from bundle"; g log --oneline --decorate ;;
  *) sed -n 2,14p "$0"; exit 2 ;;
esac
