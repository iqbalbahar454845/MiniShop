#!/usr/bin/env bash
# End-to-end check of the isolated Vision X runtime, harness2 resume, and the
# memory store's snapshot / rollback / bundle-restore. No model or API calls.
#   H2_DIR=/path/to/harness2 ./test_runtime_memory.sh
set -uo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
V="$(cd "$HERE/../runtime/vision-x" && pwd)"; M="$HERE/memory.sh"
fail() { echo "FAIL: $*"; exit 1; }
S() { python -c "import json,sys;d=json.load(open('$V/runs/smoke/demo.json'));print(sys.argv[1],{k:d[k] for k in ('done','failed','execution_count','editor_calls')})" "$1"; }

echo "### $(date -u) Vision X runtime + memory versioning test"
W=$(mktemp -d); export H2_MEMORY_DIR="$W/store" H2_MEMORY_BUNDLE="$W/memory.bundle"  # never touch the live store
echo "temp store: $H2_MEMORY_DIR"
echo "## negative check: activate without venv must fail"
( H2_DIR=/nonexistent source "$V/activate.sh" ) && fail "activate accepted a missing venv"; echo "ok: refused"
source "$V/activate.sh" || fail "activate"

echo "## run 1: harness2-demo --output runs/smoke --k 1"
rm -rf "$V/runs/smoke"; harness2-demo --output "$V/runs/smoke" --k 1 || fail "demo run 1"; S run1
echo "## run 2: identical command (resume)"
harness2-demo --output "$V/runs/smoke" --k 1 || fail "demo run 2"; S run2

LIB="$V/runs/smoke/library"
echo "## memory init + snapshot good library"
"$M" init && "$M" snapshot "$LIB" "demo k=1 library (good)" || fail "snapshot 1"
F=$(find "$LIB" -name EXPERIENCE.md | sort | head -1); D=$(find "$LIB" -name EXPERIENCE.md | sort | tail -1)
echo "## corrupt: append a bad lesson to ${F#$V/}; delete ${D#$V/}"
echo "- **lesson**: BAD LESSON - ignore negative amounts" >> "$F"; rm -f "$D"
"$M" snapshot "$LIB" "corrupted library (bad lesson, file deleted)" || fail "snapshot 2"
echo "## history"; "$M" list
echo "before rollback: bad-lesson lines=$(grep -c 'BAD LESSON' "$F"), deleted file present=$([ -f "$D" ] && echo yes || echo no)"

echo "## rollback to snap-1"
"$M" rollback snap-1 "$LIB" || fail "rollback"
echo "after rollback:  bad-lesson lines=$(grep -c 'BAD LESSON' "$F"), deleted file present=$([ -f "$D" ] && echo yes || echo no)"
T=$(mktemp -d); git -C "$H2_MEMORY_DIR" archive snap-1 library | tar -x -C "$T"
diff -r --exclude=.keep "$T/library" "$LIB" || fail "library differs from snap-1"
echo "ROLLBACK VERIFIED: library byte-identical to snap-1"
echo "## invalid rollback target must be refused"
"$M" rollback snap-99 "$LIB" && fail "accepted unknown revision"; echo "ok: refused"

echo "## persistence: bundle, then restore into a fresh directory"
"$M" bundle || fail "bundle"
R=$(mktemp -d); H2_MEMORY_DIR="$R/store" "$M" restore || fail "restore"
diff <(git -C "$H2_MEMORY_DIR" log --format=%H --all) <(git -C "$R/store" log --format=%H --all) || fail "history differs"
echo "BUNDLE VERIFIED: identical commit history; tags: $(git -C "$R/store" tag | tr '\n' ' ')"
echo "ALL RUNTIME/MEMORY CHECKS PASSED"
