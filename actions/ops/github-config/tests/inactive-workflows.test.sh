#!/usr/bin/env bash
#
# Test the inactive-workflows job of ops-github-config.yml (issue
# vergil-actions#1460, the one narrow exception to spec §2.3 of epic
# vergil-project/.github#1494).
#
# The nightly audit runs `vrg-github-repo-config audit` read-only, and only
# its inactive-workflow finding (`inactive_workflows.<path>` drift, added by
# vergil-project/vergil-tooling#5226) leaves the job as a result: `failure`
# when a workflow is disabled for inactivity, `success` otherwise. The
# report-inactive-workflows job files that result with ops-report. Every
# other drift and every other failure must stay out of the public queue: the
# output stays unset, nothing is filed, and only this run turns red. A check
# step that printed the audit's full stdout, or let another finding through,
# would leak drift into a public issue without any run failing, so this test
# is the guard.
#
# Framework-free and developer-runnable: `bash inactive-workflows.test.sh`.
# CI runs it from .github/workflows/smoke-ops-report.yml and validation runs
# it with every action suite. It needs `yq` (mikefarah v4, preinstalled on
# GitHub's ubuntu runners) and touches no network. The behavioural cases run
# the check step's script with a stub `vrg-github-repo-config` on PATH.
#
# The structural rules, checked on the inactive-workflows job:
#   * the job exists and its outputs.result is
#     `${{ steps.check.outputs.result }}`;
#   * its token step is an actions/create-github-app-token step with no
#     owner or repositories input, and requests exactly read-only
#     administration, contents, pull-requests, actions and metadata;
#   * exactly one step, `id: check`, runs `vrg-github-repo-config audit`, and
#     no step of the job runs `update` or `apply`;
#   * the check step takes VRG_AUTOMATION_APP from `${{ vars.VRG_AUTOMATION_APP }}`
#     and GH_TOKEN from an earlier token step;
#   * the check step's script never prints the audit's stdout file, and it
#     writes result=success and result=failure to GITHUB_OUTPUT.
# The behavioural rules, with the check step's script extracted with yq and
# run against a stub audit:
#   * a clean audit, or one with only other drift, is result=success, and the
#     other drift text reaches none of the script's output;
#   * a disabled workflow is result=failure, with a warning naming only its
#     path, and the other drift is not printed;
#   * an exit 2 that carries the `  <repo>: NOT FULLY AUDITED` line for this
#     repo is the incomplete audit of the read-only token: it is read like
#     exit 0 or 1, so a clean read with no finding is result=success, and the
#     line and other drift reach none of the script's output;
#   * an exit 2 with that line but also a workflow listing that was not
#     checked, or a finding, fails the script and writes no result; so does
#     an exit 2 whose line names another repo;
#   * an audit that could not run (exit 2 with no such line, which is an
#     operational failure), any other exit, a workflow listing that was not
#     checked, or a finding with exit 0 fails the script and writes no result.
# Fixture workflows, each broken one way, check that each structural rule
# catches its violation.
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
repo_root="$(cd "${here}/../../../.." && pwd)"
ops="${repo_root}/.github/workflows/ops-github-config.yml"

if ! command -v yq >/dev/null 2>&1; then
  printf 'inactive-workflows.test.sh needs yq on PATH\n' >&2
  exit 1
fi
if [ ! -f "$ops" ]; then
  printf 'inactive-workflows.test.sh: missing %s\n' "$ops" >&2
  exit 1
fi

# shellcheck disable=SC2016 # literal GitHub Actions expressions
result_expr='${{ steps.check.outputs.result }}'
# shellcheck disable=SC2016 # a literal GitHub Actions expression
automation_expr='${{ vars.VRG_AUTOMATION_APP }}'
expected_token_permissions='permission-actions=read
permission-administration=read
permission-contents=read
permission-metadata=read
permission-pull-requests=read'

finding="    inactive_workflows..github/workflows/epic-sweep.yml: expected='active', actual='disabled_inactivity'"
second_finding="    inactive_workflows..github/workflows/ops-epic-sweep.yml: expected='active', actual='disabled_inactivity'"
other_drift="    settings.marker-other-drift: expected='true', actual='false'"
not_fully_audited="  vergil-project/example: NOT FULLY AUDITED (no drift in the settings read; 14 not checked)"

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

pass=0
fail=0
RUN_RC=0
RUN_DIR=""

fail_case() {
  printf 'not ok - %s: %s\n' "$1" "$2" >&2
  fail=$((fail + 1))
}

pass_case() {
  printf 'ok - %s\n' "$1"
  pass=$((pass + 1))
}

# violations <workflow file> — print one line per structural rule the
# inactive-workflows job breaks, nothing when it keeps them all.
violations() {
  local wf="$1" job='.jobs."inactive-workflows"' token_idx token_id idx count
  local run line permissions token
  if [ "$(yq -r "${job} | type" "$wf")" != "!!map" ]; then
    printf 'no inactive-workflows job\n'
    return 0
  fi
  if [ "$(yq -r "${job}.outputs.result // \"<unset>\"" "$wf")" != "$result_expr" ]; then
    printf 'outputs.result is not %s: %s\n' "$result_expr" \
      "$(yq -r "${job}.outputs.result // \"<unset>\"" "$wf")"
  fi
  token_idx="$(yq -r "[${job}.steps | to_entries | .[]
    | select((.value.uses // \"\") | test(\"^actions/create-github-app-token@\")) | .key] | .[0] // \"\"" "$wf")"
  if [ -z "$token_idx" ]; then
    printf 'no create-github-app-token step\n'
    return 0
  fi
  token_id="$(yq -r "${job}.steps[${token_idx}].id // \"\"" "$wf")"
  if [ "$(yq -r "${job}.steps[${token_idx}].with | (has(\"owner\") or has(\"repositories\"))" "$wf")" != "false" ]; then
    printf 'the token step names an owner or repositories input\n'
  fi
  permissions="$(yq -r "${job}.steps[${token_idx}].with | to_entries | .[]
    | select(.key | test(\"^permission-\")) | .key + \"=\" + .value" "$wf" | LC_ALL=C sort)"
  if [ "$permissions" != "$expected_token_permissions" ]; then
    printf 'the token step does not request exactly read-only administration, contents, pull-requests, actions and metadata: %s\n' \
      "$(tr '\n' ' ' <<<"$permissions")"
  fi
  count="$(yq -r "[${job}.steps[] | select(.id == \"check\")] | length" "$wf")"
  if [ "$count" != "1" ]; then
    printf 'the job has %s steps with id check, not 1\n' "$count"
    return 0
  fi
  idx="$(yq -r "${job}.steps | to_entries | .[] | select(.value.id == \"check\") | .key" "$wf")"
  run="$(yq -r "${job}.steps[${idx}].run // \"\"" "$wf")"
  if ! grep -q 'vrg-github-repo-config audit ' <<<"$run"; then
    printf 'the check step does not run vrg-github-repo-config audit\n'
  fi
  if [ "$(yq -r "[${job}.steps[] | select((.run // \"\") | test(\"vrg-github-repo-config (update|apply)\"))] | length" "$wf")" != "0" ]; then
    printf 'a step of the job runs vrg-github-repo-config update or apply\n'
  fi
  # The audit's stdout holds every drift finding: no line of the script may
  # pass it to cat, echo, printf or tee.
  while IFS= read -r line; do
    if [[ "$line" =~ (^|[^A-Za-z0-9_])(cat|echo|printf|tee)[[:space:]].*\$\{?out\}?([^A-Za-z0-9_]|$) ]]; then
      printf 'the check step prints the audit stdout file\n'
    fi
  done <<<"$run"
  if ! grep -qF 'GITHUB_OUTPUT' <<<"$run" || ! grep -qF 'result=success' <<<"$run" \
    || ! grep -qF 'result=failure' <<<"$run"; then
    printf 'the check step does not write result=success and result=failure to GITHUB_OUTPUT\n'
  fi
  if [ "$(yq -r "${job}.steps[${idx}].env.VRG_AUTOMATION_APP // \"<unset>\"" "$wf")" != "$automation_expr" ]; then
    printf 'the check step does not take VRG_AUTOMATION_APP from %s\n' "$automation_expr"
  fi
  token="$(yq -r "${job}.steps[${idx}].env.GH_TOKEN // \"<unset>\"" "$wf")"
  if [ "$token" != "\${{ steps.${token_id}.outputs.token }}" ]; then
    printf 'the check step does not take GH_TOKEN from the token step %s: %s\n' "$token_id" "$token"
  elif [ "$token_idx" -ge "$idx" ]; then
    printf 'GH_TOKEN names no earlier step %s\n' "$token_id"
  fi
}

# expect_clean <case> <workflow file>
expect_clean() {
  local out
  out="$(violations "$2")"
  if [ -n "$out" ]; then
    fail_case "$1" "$out"
    return 0
  fi
  pass_case "$1"
}

# expect_caught <case> <workflow file> <substring of the expected violation>
expect_caught() {
  local out
  out="$(violations "$2")"
  case "$out" in
    *"$3"*) pass_case "$1" ;;
    *) fail_case "$1" "expected a violation containing '$3', got: ${out:-<none>}" ;;
  esac
}

# mutated <case> <yq edit> <substring> — a copy of the real workflow with one
# change, which must be caught.
mutated() {
  local file="${tmp}/$1.yml"
  cp "$ops" "$file"
  if ! yq -i "$2" "$file"; then
    fail_case "$1" "the fixture edit does not apply"
    return 0
  fi
  expect_caught "$1" "$file" "$3"
}

# extract_check <file> — write the check step's script, from the real
# workflow, to <file>.
extract_check() {
  yq -r '.jobs."inactive-workflows".steps[] | select(.id == "check") | .run' "$ops" >"$1"
}

# run_check <case> <audit exit> <audit stdout> <audit stderr> — run the check
# step's script with a stub vrg-github-repo-config that prints the given
# stdout, prints the given stderr and exits with the given code. Sets RUN_RC
# and RUN_DIR, which holds run.stdout, run.stderr and output (GITHUB_OUTPUT).
run_check() {
  local dir="${tmp}/run-$1" rc=0
  mkdir -p "${dir}/bin"
  printf '%s\n' "$3" >"${dir}/audit.stdout"
  printf '%s\n' "$4" >"${dir}/audit.stderr"
  printf '%s\n' "$2" >"${dir}/audit.rc"
  cat >"${dir}/bin/vrg-github-repo-config" <<STUB
#!/usr/bin/env bash
cat '${dir}/audit.stdout'
cat '${dir}/audit.stderr' >&2
exit "\$(cat '${dir}/audit.rc')"
STUB
  chmod +x "${dir}/bin/vrg-github-repo-config"
  : >"${dir}/output"
  extract_check "${dir}/check.sh"
  GH_TOKEN=test VRG_AUTOMATION_APP=test VRG_TRUSTED_AUTHORS=test \
    REPO=vergil-project/example GITHUB_OUTPUT="${dir}/output" \
    PATH="${dir}/bin:${PATH}" \
    bash "${dir}/check.sh" >"${dir}/run.stdout" 2>"${dir}/run.stderr" || rc=$?
  RUN_RC=$rc
  RUN_DIR="$dir"
}

# check_run <case> <pass|fail> <success|failure|none> — the last run exits 0
# (pass) or not (fail), and GITHUB_OUTPUT holds exactly result=<value>, or
# nothing for none.
check_run() {
  local name="$1" want_exit="$2" want_result="$3" out problems=""
  out="$(cat "${RUN_DIR}/output")"
  if [ "$want_exit" = pass ] && [ "$RUN_RC" != 0 ]; then
    problems+="exit ${RUN_RC}, not 0; "
  fi
  if [ "$want_exit" = fail ] && [ "$RUN_RC" = 0 ]; then
    problems+="exit 0, not non-zero; "
  fi
  if [ "$want_result" = none ]; then
    if [ -n "$out" ]; then
      problems+="GITHUB_OUTPUT holds '${out}'; "
    fi
  elif [ "$out" != "result=${want_result}" ]; then
    problems+="GITHUB_OUTPUT holds '${out}', not result=${want_result}; "
  fi
  if [ -n "$problems" ]; then
    fail_case "$name" "$problems"
    return 0
  fi
  pass_case "$name"
}

# no_leak <case> <text> — the text reaches none of the last run's stdout,
# stderr or GITHUB_OUTPUT.
no_leak() {
  local name="$1" text="$2" f
  for f in run.stdout run.stderr output; do
    if grep -qF -- "$text" "${RUN_DIR}/${f}"; then
      fail_case "$name" "${f} holds '${text}'"
      return 0
    fi
  done
  pass_case "$name"
}

case_real_workflow() {
  expect_clean "ops-github-config-inactive-workflows" "$ops"
}

# shellcheck disable=SC2016 # yq edits holding literal GitHub Actions expressions
case_fixtures() {
  local job='.jobs."inactive-workflows"'
  mutated "fixture-no-job-caught" 'del(.jobs."inactive-workflows")' \
    "no inactive-workflows job"
  mutated "fixture-result-not-check-output-caught" \
    "${job}.outputs.result = \"\${{ steps.app-token.outputs.token }}\"" \
    "outputs.result is not \${{ steps.check.outputs.result }}"
  mutated "fixture-no-outputs-caught" "del(${job}.outputs)" \
    "outputs.result is not \${{ steps.check.outputs.result }}: <unset>"
  mutated "fixture-token-write-caught" \
    '(.jobs."inactive-workflows".steps[] | select((.uses // "") | test("^actions/create-github-app-token@"))).with.permission-administration = "write"' \
    "the token step does not request exactly read-only"
  mutated "fixture-token-contents-write-caught" \
    '(.jobs."inactive-workflows".steps[] | select((.uses // "") | test("^actions/create-github-app-token@"))).with.permission-contents = "write"' \
    "the token step does not request exactly read-only"
  mutated "fixture-token-extra-permission-caught" \
    '(.jobs."inactive-workflows".steps[] | select((.uses // "") | test("^actions/create-github-app-token@"))).with.permission-workflows = "read"' \
    "the token step does not request exactly read-only"
  mutated "fixture-token-owner-caught" \
    '(.jobs."inactive-workflows".steps[] | select((.uses // "") | test("^actions/create-github-app-token@"))).with.owner = "${{ github.repository_owner }}"' \
    "the token step names an owner or repositories input"
  mutated "fixture-token-repositories-caught" \
    '(.jobs."inactive-workflows".steps[] | select((.uses // "") | test("^actions/create-github-app-token@"))).with.repositories = "example"' \
    "the token step names an owner or repositories input"
  mutated "fixture-no-check-step-caught" \
    "del(${job}.steps[] | select(.id == \"check\"))" \
    "the job has 0 steps with id check, not 1"
  mutated "fixture-check-runs-update-caught" \
    "(${job}.steps[] | select(.id == \"check\") | .run) = \"vrg-github-repo-config update --repo \\\"\${REPO}\\\"\"" \
    "the check step does not run vrg-github-repo-config audit"
  mutated "fixture-other-step-runs-update-caught" \
    "${job}.steps += [{\"name\": \"Update\", \"run\": \"vrg-github-repo-config update --repo example\"}]" \
    "a step of the job runs vrg-github-repo-config update or apply"
  mutated "fixture-stdout-printed-caught" \
    "(${job}.steps[] | select(.id == \"check\") | .run) |= . + \"\\ncat \\\"\$out\\\"\\n\"" \
    "the check step prints the audit stdout file"
  mutated "fixture-stdout-echoed-caught" \
    "(${job}.steps[] | select(.id == \"check\") | .run) |= . + \"\\necho \\\"\$(cat \$out)\\\"\\n\"" \
    "the check step prints the audit stdout file"
  mutated "fixture-no-automation-app-caught" \
    "del(${job}.steps[] | select(.id == \"check\") | .env.VRG_AUTOMATION_APP)" \
    "does not take VRG_AUTOMATION_APP from"
  mutated "fixture-github-token-caught" \
    "(${job}.steps[] | select(.id == \"check\") | .env.GH_TOKEN) = \"\${{ github.token }}\"" \
    "does not take GH_TOKEN from the token step app-token"
  mutated "fixture-check-before-token-caught" \
    "${job}.steps |= ([.[4]] + .[0:4])" \
    "GH_TOKEN names no earlier step app-token"
  mutated "fixture-no-result-write-caught" \
    "(${job}.steps[] | select(.id == \"check\") | .run) = \"vrg-github-repo-config audit --repo \\\"\${REPO}\\\"\"" \
    "does not write result=success and result=failure to GITHUB_OUTPUT"
}

case_behaviour() {
  run_check clean 0 "vergil-project/example: no drift" ""
  check_run "run-clean-audit-is-success" pass success

  run_check other-drift 1 "${other_drift}" ""
  check_run "run-other-drift-is-success" pass success
  no_leak "run-other-drift-not-printed" "marker-other-drift"

  run_check finding 1 "${finding}"$'\n'"${other_drift}" ""
  check_run "run-disabled-workflow-is-failure" pass failure
  no_leak "run-finding-other-drift-not-printed" "marker-other-drift"
  no_leak "run-finding-line-not-printed" "disabled_inactivity"
  if grep -qxF '::warning::workflow .github/workflows/epic-sweep.yml is disabled for inactivity; re-enable it with gh workflow enable' \
    "${RUN_DIR}/run.stdout"; then
    pass_case "run-disabled-workflow-warning-names-path"
  else
    fail_case "run-disabled-workflow-warning-names-path" "stdout: $(cat "${RUN_DIR}/run.stdout")"
  fi

  run_check two-findings 1 "${finding}"$'\n'"${second_finding}" ""
  check_run "run-two-disabled-workflows-is-failure" pass failure
  if [ "$(grep -c '^::warning::workflow ' "${RUN_DIR}/run.stdout")" = "2" ]; then
    pass_case "run-two-disabled-workflows-warn-each"
  else
    fail_case "run-two-disabled-workflows-warn-each" "stdout: $(cat "${RUN_DIR}/run.stdout")"
  fi

  run_check could-not-run 2 "" "vrg-github-repo-config: the API could not be read"
  check_run "run-exit-2-fails-with-no-result" fail none

  run_check incomplete-audit 2 "${not_fully_audited}" ""
  check_run "run-incomplete-audit-exit-2-is-success" pass success
  no_leak "run-incomplete-audit-line-not-printed" "NOT FULLY AUDITED"

  run_check incomplete-audit-other-drift 2 "${not_fully_audited}"$'\n'"${other_drift}" ""
  check_run "run-incomplete-audit-other-drift-is-success" pass success
  no_leak "run-incomplete-audit-other-drift-not-printed" "marker-other-drift"

  run_check incomplete-audit-not-checked 2 "${not_fully_audited}"$'\n'"    inactive_workflows: not checked (needs actions=read)" ""
  check_run "run-incomplete-audit-not-checked-fails-with-no-result" fail none

  run_check incomplete-audit-finding 2 "${not_fully_audited}"$'\n'"${finding}" ""
  check_run "run-incomplete-audit-finding-fails-with-no-result" fail none

  run_check incomplete-audit-other-repo 2 "  vergil-project/other: NOT FULLY AUDITED (no drift in the settings read; 14 not checked)" ""
  check_run "run-incomplete-audit-other-repo-fails-with-no-result" fail none

  run_check incomplete-audit-other-exit 3 "${not_fully_audited}" ""
  check_run "run-other-exit-with-incomplete-line-fails-with-no-result" fail none

  run_check not-checked 1 "    inactive_workflows: not checked (needs actions=read)" ""
  check_run "run-not-checked-fails-with-no-result" fail none

  run_check finding-exit-0 0 "${finding}" ""
  check_run "run-finding-with-exit-0-fails-with-no-result" fail none
}

case_fixtures
case_real_workflow
case_behaviour

printf '\n%d passed, %d failed\n' "$pass" "$fail"
[ "$fail" -eq 0 ]
