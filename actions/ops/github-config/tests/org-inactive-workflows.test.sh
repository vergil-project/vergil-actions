#!/usr/bin/env bash
#
# Test the org-inactive-workflows job of ops-github-config.yml (issue
# vergil-actions#1459, the org-wide copy of the inactive-workflows check).
#
# The per-repo inactive-workflows job cannot see a quiet repository's
# disabled workflows: GitHub disables every scheduled workflow after 60 days
# without activity, Ops included, so the audit that job runs is switched off
# by the condition it looks for. org-inactive-workflows therefore runs only in
# the org's own .github repository, lists every non-archived repository of the
# org and each one's workflows with an owner-scoped, read-only token, and
# reports the same yes/no as inactive-workflows through outputs.result:
# `failure` when any workflow in the org is disabled for inactivity,
# `success` when none is, and no output at all when it could not check. A
# workflow is named only in a public repository; a private one is never named,
# in the log or the output, since logs and the ops issue are public.
#
# Framework-free and developer-runnable: `bash org-inactive-workflows.test.sh`.
# CI runs it from .github/workflows/smoke-ops-report.yml and validation runs
# it with every action suite. It needs `yq` (mikefarah v4) and `jq`, and
# touches no network. The behavioural cases run the check step's script with
# a stub `gh` on PATH that applies the step's own --jq filters with jq.
#
# The structural rules, checked on the org-inactive-workflows job:
#   * the job runs only in the org's own .github repository: its `if:` is
#     exactly `github.repository == format('{0}/.github',
#     github.repository_owner)`;
#   * outputs.result is `${{ steps.check.outputs.result }}`;
#   * its token step is an actions/create-github-app-token step scoped to the
#     org (`owner: ${{ github.repository_owner }}`, no repositories input),
#     requesting exactly read-only actions and metadata;
#   * a verify step runs `vrg-whoami --mode` with GH_TOKEN from the token step;
#   * exactly one step, `id: check`, takes GH_TOKEN from that token step and
#     ORG from `${{ github.repository_owner }}`, lists the org's repositories
#     with the archived ones excluded, lists each repository's workflows for
#     disabled_inactivity, and writes result=success and result=failure to
#     GITHUB_OUTPUT;
#   * no step of the job makes a write call (a gh method flag, a gh field
#     flag, a gh write subcommand, update, apply or git push);
#   * no line of the check step prints a file it captured from gh, since that
#     output can name a private repository.
# The behavioural rules, with the check step's script extracted with yq and
# run against a stub gh:
#   * an all-clean org, with an archived repository's disabled workflow that
#     is never queried, is result=success;
#   * a disabled workflow in a public repository is result=failure, with a
#     warning naming its repository and path;
#   * a disabled workflow in a private repository is result=failure, with a
#     warning that does not contain the repository name or the path;
#   * a gh failure on the repository list, an empty repository list, or a
#     gh failure on one repository's workflow list fails the script with no
#     result, even after an earlier disabled workflow was found, and gh's
#     stderr never reaches the script's output.
# Fixture workflows, each broken one way, check that each structural rule
# catches its violation.
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
repo_root="$(cd "${here}/../../../.." && pwd)"
ops="${repo_root}/.github/workflows/ops-github-config.yml"

for tool in yq jq; do
  if ! command -v "$tool" >/dev/null 2>&1; then
    printf 'org-inactive-workflows.test.sh needs %s on PATH\n' "$tool" >&2
    exit 1
  fi
done
if [ ! -f "$ops" ]; then
  printf 'org-inactive-workflows.test.sh: missing %s\n' "$ops" >&2
  exit 1
fi

# shellcheck disable=SC2016 # literal GitHub Actions expressions
owner_expr='${{ github.repository_owner }}'
# shellcheck disable=SC2016 # a literal GitHub Actions expression
result_expr='${{ steps.check.outputs.result }}'
job_if="github.repository == format('{0}/.github', github.repository_owner)"
expected_token_permissions='permission-actions=read
permission-metadata=read'

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

pass=0
fail=0
RUN_RC=0
RUN_DIR=""
FIX_DIR=""

fail_case() {
  printf 'not ok - %s: %s\n' "$1" "$2" >&2
  fail=$((fail + 1))
}

pass_case() {
  printf 'ok - %s\n' "$1"
  pass=$((pass + 1))
}

# violations <workflow file> — print one line per structural rule the
# org-inactive-workflows job breaks, nothing when it keeps them all.
violations() {
  local wf="$1" job='.jobs."org-inactive-workflows"' token_idx token_id idx count
  local run runs permissions token verify
  if [ "$(yq -r "${job} | type" "$wf")" != "!!map" ]; then
    printf 'no org-inactive-workflows job\n'
    return 0
  fi
  if [ "$(yq -r "${job}.if // \"<unset>\"" "$wf")" != "$job_if" ]; then
    printf 'the job does not run only in the org .github repository: if is %s\n' \
      "$(yq -r "${job}.if // \"<unset>\"" "$wf")"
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
  if [ "$(yq -r "${job}.steps[${token_idx}].with.owner // \"<unset>\"" "$wf")" != "$owner_expr" ]; then
    printf 'the token step is not scoped to owner %s\n' "$owner_expr"
  fi
  if [ "$(yq -r "${job}.steps[${token_idx}].with | has(\"repositories\")" "$wf")" = "true" ]; then
    printf 'the token step names a repositories input\n'
  fi
  permissions="$(yq -r "${job}.steps[${token_idx}].with | to_entries | .[]
    | select(.key | test(\"^permission-\")) | .key + \"=\" + .value" "$wf" | LC_ALL=C sort)"
  if [ "$permissions" != "$expected_token_permissions" ]; then
    printf 'the token step does not request exactly read-only actions and metadata: %s\n' \
      "$(tr '\n' ' ' <<<"$permissions")"
  fi
  verify="$(yq -r "[${job}.steps[] | select((.run // \"\") | test(\"vrg-whoami --mode\")) | .env.GH_TOKEN] | .[0] // \"<unset>\"" "$wf")"
  if [ "$verify" != "\${{ steps.${token_id}.outputs.token }}" ]; then
    printf 'no verify step runs vrg-whoami --mode with GH_TOKEN from the token step\n'
  fi
  count="$(yq -r "[${job}.steps[] | select(.id == \"check\")] | length" "$wf")"
  if [ "$count" != "1" ]; then
    printf 'the job has %s steps with id check, not 1\n' "$count"
    return 0
  fi
  idx="$(yq -r "${job}.steps | to_entries | .[] | select(.value.id == \"check\") | .key" "$wf")"
  run="$(yq -r "${job}.steps[${idx}].run // \"\"" "$wf")"
  if ! grep -qF "orgs/\${ORG}/repos" <<<"$run"; then
    printf 'the check step does not list the repositories of the org\n'
  fi
  if ! grep -qF 'select(.archived|not)' <<<"$run"; then
    printf 'the check step does not exclude archived repositories\n'
  fi
  if ! grep -qF "repos/\${full_name}/actions/workflows" <<<"$run"; then
    printf 'the check step does not list each repository'\''s workflows\n'
  fi
  if ! grep -qF 'select(.state == "disabled_inactivity")' <<<"$run"; then
    printf 'the check step does not select workflows disabled for inactivity\n'
  fi
  if ! grep -qF 'GITHUB_OUTPUT' <<<"$run" || ! grep -qF 'result=success' <<<"$run" \
    || ! grep -qF 'result=failure' <<<"$run"; then
    printf 'the check step does not write result=success and result=failure to GITHUB_OUTPUT\n'
  fi
  # Captured gh output can name a private repository: no line of the script
  # may print one of its files.
  while IFS= read -r line; do
    if [[ "$line" =~ (^|[^A-Za-z0-9_])(cat|echo|printf|tee)[[:space:]].*\$\{?(repos|wfs|errf)\}?([^A-Za-z0-9_]|$) ]]; then
      printf 'the check step prints a captured gh file\n'
    fi
  done <<<"$run"
  if [ "$(yq -r "${job}.steps[${idx}].env.ORG // \"<unset>\"" "$wf")" != "$owner_expr" ]; then
    printf 'the check step does not take ORG from %s\n' "$owner_expr"
  fi
  token="$(yq -r "${job}.steps[${idx}].env.GH_TOKEN // \"<unset>\"" "$wf")"
  if [ "$token" != "\${{ steps.${token_id}.outputs.token }}" ]; then
    printf 'the check step does not take GH_TOKEN from the token step %s: %s\n' "$token_id" "$token"
  elif [ "$token_idx" -ge "$idx" ]; then
    printf 'GH_TOKEN names no earlier step %s\n' "$token_id"
  fi
  # No write call anywhere in the job: no gh method or field flag, no gh
  # write subcommand, no update or apply, no git push.
  # Backslash-continued lines are joined first, so a flag on a continuation
  # line still sits on its gh command's line.
  runs="$(yq -r "${job}.steps[] | .run // \"\"" "$wf" | sed -e ':a' -e '/\\$/{N;s/\\\n/ /;ba' -e '}')"
  if grep -Eq -- 'gh api([[:space:]].*)?[[:space:]](-X|--method|-f|-F|--field|--raw-field)([[:space:]=]|$)' <<<"$runs"; then
    printf 'the job makes a write call: a gh method or field flag\n'
  fi
  if grep -Eq '(^|[;&|(])[[:space:]]*gh (workflow|run|repo|secret|variable|issue|pr|release|label|cache)( |$)' <<<"$runs"; then
    printf 'the job makes a write call: a gh write subcommand\n'
  fi
  if grep -Eq 'vrg-github-repo-config (update|apply)|git push' <<<"$runs"; then
    printf 'the job makes a write call: update, apply or git push\n'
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
# yq edit, which must apply and be caught.
mutated() {
  local file="${tmp}/$1.yml"
  cp "$ops" "$file"
  if ! yq -i "$2" "$file"; then
    fail_case "$1" "the fixture edit does not apply"
    return 0
  fi
  expect_caught "$1" "$file" "$3"
}

# mutated_text <case> <sed expression> <substring> — a copy of the real
# workflow with one text edit, which must change the file and be caught.
mutated_text() {
  local file="${tmp}/$1.yml"
  sed -e "$2" "$ops" >"$file"
  if cmp -s "$ops" "$file"; then
    fail_case "$1" "the fixture edit does not apply"
    return 0
  fi
  expect_caught "$1" "$file" "$3"
}

# extract_check <file> — write the check step's script, from the real
# workflow, to <file>.
extract_check() {
  yq -r '.jobs."org-inactive-workflows".steps[] | select(.id == "check") | .run' "$ops" >"$1"
}

# new_fixture <case> — a fixture directory with a stub gh on PATH, the
# fixture data for an all-clean org, and an empty calls log. The stub takes
# the endpoint from its third argument and the --jq filter from its fifth,
# and applies the filter to the data file for the endpoint with jq. A file
# fail-<key> makes it print stderr naming the endpoint and exit with the
# code in that file. The stub's data files are keyed by endpoint: orgs, or
# owner_name for a repository's workflow listing.
new_fixture() {
  FIX_DIR="${tmp}/run-$1"
  mkdir -p "${FIX_DIR}/bin"
  cat >"${FIX_DIR}/bin/gh" <<'STUB'
#!/usr/bin/env bash
set -euo pipefail
endpoint="$3"
filter="$5"
dir="${FIXTURE_DIR}"
echo "$endpoint" >>"${dir}/calls"
case "$endpoint" in
  orgs/*) key=orgs ;;
  repos/*/actions/workflows*)
    key="$(sed -E 's#^repos/([^/]+/[^/]+)/actions/workflows.*#\1#' <<<"$endpoint" | tr '/' '_')" ;;
  *) echo "stub: unexpected endpoint ${endpoint}" >&2; exit 98 ;;
esac
if [ -f "${dir}/fail-${key}" ]; then
  echo "gh: HTTP 404 https://api.github.com/${endpoint}" >&2
  exit "$(cat "${dir}/fail-${key}")"
fi
if [ ! -f "${dir}/data-${key}.json" ]; then
  echo "stub: no data for ${key}" >&2
  exit 98
fi
jq -r "$filter" "${dir}/data-${key}.json"
STUB
  chmod +x "${FIX_DIR}/bin/gh"
  cat >"${FIX_DIR}/data-orgs.json" <<'JSON'
[
  {"full_name": "vergil-project/example", "visibility": "public", "archived": false},
  {"full_name": "vergil-project/secret", "visibility": "private", "archived": false},
  {"full_name": "vergil-project/old", "visibility": "public", "archived": true}
]
JSON
  write_workflows vergil-project_example active .github/workflows/ops.yml
  write_workflows vergil-project_secret active .github/workflows/secret-thing.yml
  write_workflows vergil-project_old disabled_inactivity .github/workflows/old.yml
  : >"${FIX_DIR}/calls"
}

# write_workflows <key> <state> <path> — the data file for one repository's
# workflow listing, with one workflow.
write_workflows() {
  printf '{"workflows": [{"path": "%s", "state": "%s"}]}\n' "$3" "$2" \
    >"${FIX_DIR}/data-$1.json"
}

# run_check — run the check step's script against the fixture directory, with
# the stub gh first on PATH. Sets RUN_RC and RUN_DIR, which holds run.stdout,
# run.stderr and output (GITHUB_OUTPUT).
run_check() {
  local dir="$FIX_DIR" rc=0
  : >"${dir}/output"
  extract_check "${dir}/check.sh"
  FIXTURE_DIR="$dir" GH_TOKEN=test ORG=vergil-project GITHUB_OUTPUT="${dir}/output" \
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

# warning_is <case> <exact line> — the last run's stdout holds that line.
warning_is() {
  if grep -qxF -- "$2" "${RUN_DIR}/run.stdout"; then
    pass_case "$1"
  else
    fail_case "$1" "stdout: $(cat "${RUN_DIR}/run.stdout")"
  fi
}

case_real_workflow() {
  expect_clean "ops-github-config-org-inactive-workflows" "$ops"
}

# shellcheck disable=SC2016 # yq edits holding literal GitHub Actions expressions
case_fixtures() {
  local job='.jobs."org-inactive-workflows"'
  mutated "fixture-no-job-caught" 'del(.jobs."org-inactive-workflows")' \
    "no org-inactive-workflows job"
  mutated "fixture-no-if-caught" "del(${job}.if)" \
    "does not run only in the org .github repository"
  mutated "fixture-hardcoded-org-if-caught" \
    "${job}.if = \"github.repository == 'vergil-project/.github'\"" \
    "does not run only in the org .github repository"
  mutated "fixture-result-not-check-output-caught" \
    "${job}.outputs.result = \"\${{ steps.app-token.outputs.token }}\"" \
    "outputs.result is not \${{ steps.check.outputs.result }}"
  mutated "fixture-no-outputs-caught" "del(${job}.outputs)" \
    "outputs.result is not \${{ steps.check.outputs.result }}: <unset>"
  mutated "fixture-token-owner-missing-caught" \
    "del(${job}.steps[0].with.owner)" \
    "the token step is not scoped to owner"
  mutated "fixture-token-repositories-caught" \
    "${job}.steps[0].with.repositories = \"example\"" \
    "the token step names a repositories input"
  mutated "fixture-token-contents-write-caught" \
    "${job}.steps[0].with.permission-contents = \"write\"" \
    "the token step does not request exactly read-only actions and metadata"
  mutated "fixture-token-actions-write-caught" \
    "${job}.steps[0].with.permission-actions = \"write\"" \
    "the token step does not request exactly read-only actions and metadata"
  mutated "fixture-token-metadata-missing-caught" \
    "del(${job}.steps[0].with.permission-metadata)" \
    "the token step does not request exactly read-only actions and metadata"
  mutated "fixture-no-verify-step-caught" \
    "del(${job}.steps[] | select((.run // \"\") | test(\"vrg-whoami --mode\")))" \
    "no verify step runs vrg-whoami --mode"
  mutated "fixture-no-check-step-caught" \
    "del(${job}.steps[] | select(.id == \"check\"))" \
    "the job has 0 steps with id check, not 1"
  mutated_text "fixture-no-archived-filter-caught" \
    's/select(\.archived|not) | //' \
    "the check step does not exclude archived repositories"
  mutated_text "fixture-no-orgs-listing-caught" \
    's#orgs/${ORG}/repos?per_page=100#users/${ORG}/repos?per_page=100#' \
    "the check step does not list the repositories of the org"
  mutated_text "fixture-no-disabled-filter-caught" \
    's/select(\.state == "disabled_inactivity") | //' \
    "the check step does not select workflows disabled for inactivity"
  mutated "fixture-no-result-success-caught" \
    "(${job}.steps[] | select(.id == \"check\") | .run) |= sub(\"result=success\", \"result-success\")" \
    "does not write result=success and result=failure to GITHUB_OUTPUT"
  mutated "fixture-no-org-caught" \
    "del(${job}.steps[] | select(.id == \"check\") | .env.ORG)" \
    "does not take ORG from"
  mutated "fixture-github-token-caught" \
    "(${job}.steps[] | select(.id == \"check\") | .env.GH_TOKEN) = \"\${{ github.token }}\"" \
    "does not take GH_TOKEN from the token step app-token"
  mutated "fixture-check-before-token-caught" \
    "${job}.steps |= ([.[4]] + .[0:4])" \
    "GH_TOKEN names no earlier step app-token"
  mutated "fixture-stderr-printed-caught" \
    "(${job}.steps[] | select(.id == \"check\") | .run) |= . + \"\\ncat \\\"\$errf\\\"\\n\"" \
    "the check step prints a captured gh file"
  mutated "fixture-listing-printed-caught" \
    "(${job}.steps[] | select(.id == \"check\") | .run) |= . + \"\\necho \\\"\$(cat \$wfs)\\\"\\n\"" \
    "the check step prints a captured gh file"
  mutated "fixture-write-method-caught" \
    "${job}.steps += [{\"name\": \"Write\", \"run\": \"gh api -X POST repos/vergil-project/example/issues\"}]" \
    "the job makes a write call: a gh method or field flag"
  mutated "fixture-write-field-caught" \
    "${job}.steps += [{\"name\": \"Write\", \"run\": \"gh api repos/vergil-project/example/issues -f title=x\"}]" \
    "the job makes a write call: a gh method or field flag"
  mutated "fixture-workflow-enable-caught" \
    "${job}.steps += [{\"name\": \"Enable\", \"run\": \"gh workflow enable ops.yml\"}]" \
    "the job makes a write call: a gh write subcommand"
  mutated "fixture-update-caught" \
    "${job}.steps += [{\"name\": \"Update\", \"run\": \"vrg-github-repo-config update --repo example\"}]" \
    "the job makes a write call: update, apply or git push"
}

case_behaviour() {
  new_fixture clean
  run_check
  check_run "run-all-clean-is-success" pass success
  if grep -qxF 'repos/vergil-project/old/actions/workflows?per_page=100' "${FIX_DIR}/calls"; then
    fail_case "run-archived-repo-not-queried" "the archived repository was queried"
  else
    pass_case "run-archived-repo-not-queried"
  fi
  if grep -qF 'repos/vergil-project/secret/actions/workflows' "${FIX_DIR}/calls"; then
    pass_case "run-private-repo-is-queried"
  else
    fail_case "run-private-repo-is-queried" "the private repository was not queried"
  fi

  new_fixture public-disabled
  write_workflows vergil-project_example disabled_inactivity .github/workflows/ops.yml
  run_check
  check_run "run-public-disabled-is-failure" pass failure
  warning_is "run-public-disabled-warning-names-repo-and-path" \
    '::warning::vergil-project/example .github/workflows/ops.yml is disabled for inactivity; re-enable it with gh workflow enable'

  new_fixture private-disabled
  write_workflows vergil-project_secret disabled_inactivity .github/workflows/secret-thing.yml
  run_check
  check_run "run-private-disabled-is-failure" pass failure
  warning_is "run-private-disabled-warning-is-generic" \
    '::warning::a workflow in a private repository is disabled for inactivity'
  no_leak "run-private-disabled-no-repo-name" "vergil-project/secret"
  no_leak "run-private-disabled-no-repo-short-name" "secret"
  no_leak "run-private-disabled-no-path" "secret-thing.yml"

  new_fixture two-disabled
  write_workflows vergil-project_example disabled_inactivity .github/workflows/ops.yml
  write_workflows vergil-project_secret disabled_inactivity .github/workflows/secret-thing.yml
  run_check
  check_run "run-two-disabled-is-failure" pass failure
  if [ "$(grep -c '^::warning::' "${RUN_DIR}/run.stdout")" = "2" ]; then
    pass_case "run-two-disabled-warn-each"
  else
    fail_case "run-two-disabled-warn-each" "stdout: $(cat "${RUN_DIR}/run.stdout")"
  fi

  new_fixture list-fails
  printf '1' >"${FIX_DIR}/fail-orgs"
  run_check
  check_run "run-repo-list-failure-fails-with-no-result" fail none
  no_leak "run-repo-list-failure-no-gh-stderr" "api.github.com"

  new_fixture empty-list
  printf '[]\n' >"${FIX_DIR}/data-orgs.json"
  run_check
  check_run "run-empty-repo-list-fails-with-no-result" fail none

  new_fixture private-listing-fails
  printf '1' >"${FIX_DIR}/fail-vergil-project_secret"
  run_check
  check_run "run-private-workflow-listing-failure-fails-with-no-result" fail none
  no_leak "run-private-workflow-listing-failure-no-repo-name" "vergil-project/secret"
  no_leak "run-private-workflow-listing-failure-no-gh-stderr" "api.github.com"

  new_fixture public-listing-fails
  printf '1' >"${FIX_DIR}/fail-vergil-project_example"
  run_check
  check_run "run-public-workflow-listing-failure-fails-with-no-result" fail none

  new_fixture disabled-then-listing-fails
  write_workflows vergil-project_example disabled_inactivity .github/workflows/ops.yml
  printf '1' >"${FIX_DIR}/fail-vergil-project_secret"
  run_check
  check_run "run-disabled-then-listing-failure-writes-no-result" fail none
}

case_real_workflow
case_fixtures
case_behaviour

printf '\n%d passed, %d failed\n' "$pass" "$fail"
[ "$fail" -eq 0 ]
