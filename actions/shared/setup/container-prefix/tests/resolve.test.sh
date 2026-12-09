#!/usr/bin/env bash
#
# Behavioural test for resolve.sh (vergil-project/vergil-actions#1540): the
# caller's explicit container-prefix wins; otherwise vrg-container-prefix's
# printed prefix is used; a failing, empty or invalid answer, or an invalid
# override, fails loudly and writes no output.
#
# Framework-free and developer-runnable: `bash resolve.test.sh`. It needs only
# bash, mktemp and cat. Every case puts a stub `vrg-container-prefix` first on
# PATH, so no case reads a real repo's [container].prefix. The stub records
# each call, which is how the override cases show the command was not run.
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
resolve_sh="${here}/../resolve.sh"

pass=0
fail=0

fail_case() {
  printf 'not ok - %s: %s\n' "$1" "$2" >&2
  fail=$((fail + 1))
}

pass_case() {
  printf 'ok - %s\n' "$1"
  pass=$((pass + 1))
}

# Results of the last run_resolve.
rc=0
prefix_out=""
stderr=""
calls=0

# run_resolve <override> <stub stdout> <stub stderr> <stub exit code>
# Runs resolve.sh with OVERRIDE set to the first argument and a stub
# vrg-container-prefix that prints, errs and exits as the rest say.
run_resolve() {
  local dir out err
  dir="$(mktemp -d)"
  mkdir "${dir}/bin"
  printf '%s' "$2" >"${dir}/stdout"
  printf '%s' "$3" >"${dir}/stderr"
  printf '%s' "$4" >"${dir}/rc"
  cat >"${dir}/bin/vrg-container-prefix" <<'STUB'
#!/usr/bin/env bash
printf 'called\n' >>"$STUB_DIR/calls"
cat "$STUB_DIR/stdout"
cat "$STUB_DIR/stderr" >&2
exit "$(cat "$STUB_DIR/rc")"
STUB
  chmod +x "${dir}/bin/vrg-container-prefix"
  out="${dir}/github_output"
  err="${dir}/stderr.log"
  : >"$out"
  rc=0
  STUB_DIR="$dir" GITHUB_OUTPUT="$out" OVERRIDE="$1" \
    PATH="${dir}/bin:${PATH}" \
    bash "$resolve_sh" >/dev/null 2>"$err" || rc=$?
  prefix_out="$(sed -n 's/^prefix=//p' "$out")"
  stderr="$(cat "$err")"
  calls=0
  if [ -f "${dir}/calls" ]; then
    calls="$(wc -l <"${dir}/calls" | tr -d ' ')"
  fi
  rm -rf "$dir"
}

# assert_prefix <name> <want>: exit 0, the output is <want>, the stub ran
# (or not) as the case says via <want_calls>.
assert_prefix() {
  local name="$1" want="$2" want_calls="$3"
  if [ "$rc" -ne 0 ]; then
    fail_case "$name" "expected exit 0, got ${rc}; stderr: ${stderr}"
    return 1
  fi
  if [ "$prefix_out" != "$want" ]; then
    fail_case "$name" "expected prefix '${want}', got '${prefix_out}'"
    return 1
  fi
  if [ "$calls" -ne "$want_calls" ]; then
    fail_case "$name" "expected ${want_calls} call(s) to vrg-container-prefix, got ${calls}"
    return 1
  fi
}

# assert_error <name> <substring>: a non-zero exit, a ::error:: annotation
# containing <substring>, and no output written.
assert_error() {
  local name="$1" needle="$2"
  if [ "$rc" -eq 0 ]; then
    fail_case "$name" "expected a non-zero exit, got 0"
    return 1
  fi
  case "$stderr" in
    *"::error::shared/setup/container-prefix:"*"$needle"*) ;;
    *)
      fail_case "$name" "expected ::error:: naming the action and containing '${needle}', got '${stderr}'"
      return 1
      ;;
  esac
  if [ -n "$prefix_out" ]; then
    fail_case "$name" "a failed run wrote prefix=${prefix_out}"
    return 1
  fi
}

# ---------------------------------------------------------------------------
# The explicit override wins, and vrg-container-prefix is not run.
# ---------------------------------------------------------------------------
case_override_wins() {
  local name="override-wins-stub-not-called"
  run_resolve dev $'prod\n' '' 0
  assert_prefix "$name" dev 0 || return 0
  pass_case "$name"
}

case_override_prod() {
  local name="override-prod-stub-not-called"
  run_resolve prod $'dev\n' '' 0
  assert_prefix "$name" prod 0 || return 0
  pass_case "$name"
}

# ---------------------------------------------------------------------------
# No override: the command's answer is the prefix.
# ---------------------------------------------------------------------------
case_command_prints_prod() {
  local name="command-prints-prod"
  run_resolve "" $'prod\n' '' 0
  assert_prefix "$name" prod 1 || return 0
  pass_case "$name"
}

case_command_prints_dev() {
  local name="command-prints-dev"
  run_resolve "" $'dev\n' '' 0
  assert_prefix "$name" dev 1 || return 0
  pass_case "$name"
}

# ---------------------------------------------------------------------------
# Failures: loud, naming the command, with no output written.
# ---------------------------------------------------------------------------
case_command_fails() {
  local name="command-fails"
  run_resolve "" '' $'no [container] config found\n' 3
  assert_error "$name" "vrg-container-prefix failed (exit 3)" || return 0
  case "$stderr" in
    *"no [container] config found"*) ;;
    *)
      fail_case "$name" "the command's stderr is not in the error: ${stderr}"
      return 0
      ;;
  esac
  pass_case "$name"
}

case_command_prints_empty() {
  local name="command-prints-empty"
  run_resolve "" $'\n' '' 0
  assert_error "$name" "vrg-container-prefix printed nothing" || return 0
  pass_case "$name"
}

case_command_prints_invalid() {
  local name="command-prints-invalid"
  run_resolve "" $'staging\n' '' 0
  assert_error "$name" "vrg-container-prefix printed 'staging', not prod or dev" || return 0
  pass_case "$name"
}

case_override_invalid() {
  local name="override-invalid"
  run_resolve staging '' '' 0
  assert_error "$name" "the caller's container-prefix 'staging' is not prod or dev" || return 0
  if [ "$calls" -ne 0 ]; then
    fail_case "$name" "an invalid override still ran vrg-container-prefix"
    return 0
  fi
  pass_case "$name"
}

case_override_uppercase() {
  local name="override-not-lowercase"
  run_resolve PROD '' '' 0
  assert_error "$name" "the caller's container-prefix 'PROD' is not prod or dev" || return 0
  pass_case "$name"
}

case_command_fails
case_command_prints_empty
case_command_prints_invalid
case_override_wins
case_override_prod
case_command_prints_prod
case_command_prints_dev
case_override_invalid
case_override_uppercase

printf '\n%d passed, %d failed\n' "$pass" "$fail"
[ "$fail" -eq 0 ]
