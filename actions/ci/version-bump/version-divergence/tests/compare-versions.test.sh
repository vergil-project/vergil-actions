#!/usr/bin/env bash
#
# Test the version-divergence action's "Compare versions" step (issue #1485).
#
# The step's run script is extracted from action.yml with yq and executed under
# `bash --noprofile --norc -eo pipefail`, as GitHub's default bash shell runs
# it. A stub vrg-version-divergence on PATH records its arguments and exits 1
# when the two versions are equal.
#
# Rules checked:
#   * a failing head or main version command fails the step with its status,
#     names the version it could not read and never runs the comparison;
#   * a head or main version that is empty, multi-line or otherwise garbled
#     fails the step with an ::error:: naming it, and never runs the comparison;
#   * well-formed versions (including PEP 440 and semver-style suffixes) are
#     both passed to vrg-version-divergence;
#   * head_version and main_version are written to GITHUB_OUTPUT, and an equal
#     pair still writes diverged=false and exits 1.
#
# Framework-free and developer-runnable: `bash compare-versions.test.sh`.
# It needs `yq` (mikefarah v4) and touches no network.
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
action="${here}/../action.yml"

if ! command -v yq >/dev/null 2>&1; then
  printf 'compare-versions.test.sh needs yq on PATH\n' >&2
  exit 1
fi
if [ ! -f "$action" ]; then
  printf 'compare-versions.test.sh: missing %s\n' "$action" >&2
  exit 1
fi

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

script="$tmp/compare.sh"
yq -r '.runs.steps[] | select(.id == "compare") | .run' "$action" >"$script"
if [ ! -s "$script" ]; then
  printf 'compare-versions.test.sh: no compare step in %s\n' "$action" >&2
  exit 1
fi

# A stub vrg-version-divergence: records "<argc>" then its arguments one per
# line in $VRD_CALLS, and exits 1 when the two versions are equal.
stubbin="$tmp/bin"
mkdir -p "$stubbin"
cat >"$stubbin/vrg-version-divergence" <<'STUB'
#!/usr/bin/env bash
{
  printf '%s\n' "$#"
  for arg in "$@"; do printf '%s\n' "$arg"; done
} >"$VRD_CALLS"
[ "$1" != "$2" ]
STUB
chmod +x "$stubbin/vrg-version-divergence"

pass=0
fail=0
case_no=0

# Results of the most recent run_case.
LAST_RC=0
LAST_OUT=""
LAST_DIR=""

pass_case() {
  printf 'ok - %s\n' "$1"
  pass=$((pass + 1))
}

fail_case() {
  printf 'not ok - %s: %s\n' "$1" "$2" >&2
  fail=$((fail + 1))
}

# run_case <head cmd> <main cmd> — runs the compare step in a fresh case
# directory and sets LAST_RC, LAST_OUT and LAST_DIR.
run_case() {
  case_no=$((case_no + 1))
  LAST_DIR="$tmp/case-$case_no"
  mkdir -p "$LAST_DIR"
  : >"$LAST_DIR/output"
  LAST_RC=0
  LAST_OUT="$(
    HEAD_VERSION_CMD="$1" \
      MAIN_VERSION_CMD="$2" \
      GITHUB_OUTPUT="$LAST_DIR/output" \
      VRD_CALLS="$LAST_DIR/calls" \
      PATH="$stubbin:$PATH" \
      bash --noprofile --norc -eo pipefail "$script" 2>&1
  )" || LAST_RC=$?
}

# expect_rc <name> <expected rc>
expect_rc() {
  if [ "$LAST_RC" -eq "$2" ]; then
    pass_case "$1"
  else
    fail_case "$1" "exit ${LAST_RC}, expected $2; output: ${LAST_OUT}"
  fi
}

# expect_error <name> <substring> — an ::error:: line contains the substring.
expect_error() {
  local error_lines
  error_lines="$(grep -F -- "::error::" <<<"$LAST_OUT" || true)"
  if [[ "$error_lines" == *"$2"* ]]; then
    pass_case "$1"
  else
    fail_case "$1" "no ::error:: containing '$2'; output: ${LAST_OUT}"
  fi
}

# expect_no_error <name> — no ::error:: line at all.
expect_no_error() {
  if grep -qF -- "::error::" <<<"$LAST_OUT"; then
    fail_case "$1" "unexpected ::error:: line: ${LAST_OUT}"
  else
    pass_case "$1"
  fi
}

# expect_not_compared <name> — vrg-version-divergence was never called.
expect_not_compared() {
  if [ -e "$LAST_DIR/calls" ]; then
    fail_case "$1" "vrg-version-divergence ran"
  else
    pass_case "$1"
  fi
}

# expect_compared <name> <head> <main> — called once with exactly these values.
expect_compared() {
  local want got
  want="$(printf '%s\n' 2 "$2" "$3")"
  got="$(cat "$LAST_DIR/calls" 2>/dev/null || true)"
  if [ "$got" = "$want" ]; then
    pass_case "$1"
  else
    fail_case "$1" "called with [$(tr '\n' ' ' <<<"$got")], expected [$2 $3]"
  fi
}

# expect_output <name> <line>... — GITHUB_OUTPUT holds exactly these lines.
expect_output() {
  local name="$1" got want
  shift
  got="$(cat "$LAST_DIR/output")"
  want="$(printf '%s\n' "$@")"
  if [ "$got" = "$want" ]; then
    pass_case "$name"
  else
    fail_case "$name" "GITHUB_OUTPUT was [$(tr '\n' ' ' <<<"$got")]"
  fi
}

run_case "printf '2.1.110\n'; exit 0" "printf '2.1.109\n'"
expect_rc "bumped versions: step passes" 0
expect_no_error "bumped versions: no ::error::"
expect_compared "bumped versions: both values passed" 2.1.110 2.1.109
expect_output "bumped versions: outputs written" \
  "head_version=2.1.110" "main_version=2.1.109" "diverged=true"

run_case "printf '2.1.109\n'" "printf '2.1.109\n'"
expect_rc "equal versions: exit 1" 1
expect_compared "equal versions: still compared" 2.1.109 2.1.109
expect_output "equal versions: diverged=false written" \
  "head_version=2.1.109" "main_version=2.1.109" "diverged=false"

run_case "printf 'boom\n' >&2; exit 7" "printf '1.2.3\n'"
expect_rc "head command failure: exits with its status" 7
expect_error "head command failure: names the head version" "Could not read the HEAD (PR branch) version"
expect_not_compared "head command failure: no comparison"

run_case "printf '1.2.4\n'" "printf 'fatal: no such file\n' >&2; exit 3"
expect_rc "main command failure: exits with its status" 3
expect_error "main command failure: names the main version" "Could not read the main branch version"
expect_not_compared "main command failure: no comparison"

run_case "printf '1.2.4\n'" "printf ''"
expect_rc "empty main version: fails" 1
expect_error "empty main version: names the main version" "main branch version is not a well-formed"
expect_not_compared "empty main version: no comparison"

run_case "printf '1.2.4\nwarning\n'" "printf '1.2.3\n'"
expect_rc "multi-line head version: fails" 1
expect_error "multi-line head version: names the head version" "HEAD (PR branch) version is not a well-formed"
expect_not_compared "multi-line head version: no comparison"

run_case "printf '1.2.4\n'" "printf 'version 1.2.3\n'"
expect_rc "garbled main version: fails" 1
expect_error "garbled main version: names the main version" "main branch version is not a well-formed"
expect_not_compared "garbled main version: no comparison"

run_case "printf '1.2.3rc1\n'" "printf '1.2.2\n'"
expect_rc "PEP 440 rc suffix: accepted" 0
expect_compared "PEP 440 rc suffix: passed through" 1.2.3rc1 1.2.2

run_case "printf '1.2.3.dev0\n'" "printf '1.2.2\n'"
expect_rc "PEP 440 dev suffix: accepted" 0
expect_compared "PEP 440 dev suffix: passed through" 1.2.3.dev0 1.2.2

run_case "printf '1.2.3-beta.1\n'" "printf '1.2.2\n'"
expect_rc "semver prerelease suffix: accepted" 0
expect_compared "semver prerelease suffix: passed through" 1.2.3-beta.1 1.2.2

printf '%d passed, %d failed\n' "$pass" "$fail"
if [ "$fail" -ne 0 ]; then
  exit 1
fi
