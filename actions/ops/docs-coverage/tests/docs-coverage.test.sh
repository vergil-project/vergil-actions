#!/usr/bin/env bash
#
# Test the layout of ops-docs-coverage.yml (vergil-project/vergil-actions#1454,
# epic vergil-project/.github#1668, spec 4.3, plan Task 8b).
#
# The daily docs-site coverage check runs `vrg-docs-nav-check --coverage ORG`
# as the org automation App. It lists the org's non-archived repositories and
# reads each one's docs/site/mkdocs.yml, so its token is owner-scoped and
# read-only. A wiring mistake that widened that token, let the check report
# only or continue past a failure, or passed a secret anywhere but the token
# step would not fail any run, so this test is the guard.
#
# Framework-free and developer-runnable: `bash docs-coverage.test.sh`. CI runs
# it from .github/workflows/smoke-setup-vergil.yml and validation runs it with
# every action suite. It needs `yq` (mikefarah v4, preinstalled on GitHub's
# ubuntu runners) and touches no network.
#
# The rules, checked on ops-docs-coverage.yml:
#   * its only trigger is workflow_call, which takes the container-prefix
#     input (string, default empty) and the secrets APP_CLIENT_ID and
#     APP_PRIVATE_KEY, each `required: true`; the workflow-level permissions
#     are exactly contents: read;
#   * its jobs are exactly container-prefix, docs-coverage and report; the
#     container-prefix job resolves the input with
#     ./actions/shared/setup/container-prefix, is in the automation
#     environment (the gate requires one, #1428), and
#     docs-coverage needs only it;
#   * the docs-coverage job is named docs-coverage, in the automation
#     environment, on ubuntu-24.04, with timeout-minutes 30, the concurrency
#     group `${{ github.repository }}/docs-coverage` (never cancelled), the
#     prefixed base container, no `if:` and no continue-on-error;
#   * one create-github-app-token step (id app-token) comes before the
#     checkout, is scoped to the calling org (owner, no repositories input)
#     and asks for exactly contents read and metadata read;
#   * secrets.APP_CLIENT_ID and secrets.APP_PRIVATE_KEY appear in the job only
#     as that step's app-id and private-key inputs;
#   * the job checks out with actions/checkout@v6 and sets up vergil-tooling
#     after it;
#   * a verify step, after the setup and before the check, runs
#     `vrg-whoami --mode` and fails unless it prints automation, with GH_TOKEN
#     and VRG_AUTOMATION_APP;
#   * exactly one step runs vrg-docs-nav-check, as `vrg-docs-nav-check
#     --coverage "$ORG"` after the verify step, with ORG from the repository
#     owner, GH_TOKEN from the token step and VRG_TRUSTED_AUTHORS from the org
#     variable; no value passes --report-only;
#   * the report job holds the workflow's one ops-report step and reports job
#     docs-coverage; the docs-coverage job reports nothing itself.
# Fixture copies of the workflow, each broken one way, check that each rule
# catches its violation.
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
repo_root="$(cd "${here}/../../../.." && pwd)"
real="${repo_root}/.github/workflows/ops-docs-coverage.yml"

if ! command -v yq >/dev/null 2>&1; then
  printf 'docs-coverage.test.sh needs yq on PATH\n' >&2
  exit 1
fi
if [ ! -f "$real" ]; then
  printf 'docs-coverage.test.sh: missing %s\n' "$real" >&2
  exit 1
fi

expected_permissions='permission-contents=read
permission-metadata=read'

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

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

# violations <workflow file> — print one line per rule the workflow breaks,
# nothing when it keeps them all.
# shellcheck disable=SC2016 # literal GitHub Actions expressions in every comparison below
violations() {
  local wf="$1" job='.jobs."docs-coverage"' jobs value secret path expected
  local run token_count token_idx checkout_count checkout_idx setup_count setup_idx
  local verify_count verify_idx cov_count cov_idx permissions
  local ops_total ops_docs ops_report

  value="$(yq -r '(.on // {}) | keys | join(",")' "$wf")"
  if [ "$value" != "workflow_call" ]; then
    printf 'the triggers are not exactly workflow_call: %s\n' "${value:-<none>}"
  fi
  value="$(yq -r '(.on.workflow_call.inputs // {}) | keys | join(",")' "$wf")"
  if [ "$value" != "container-prefix" ]; then
    printf 'the workflow_call inputs are not exactly container-prefix: %s\n' "${value:-<none>}"
  fi
  value="$(yq -r '.on.workflow_call.inputs."container-prefix".type // "<unset>"' "$wf")"
  [ "$value" = "string" ] || printf 'the container-prefix input is not a string: %s\n' "$value"
  value="$(yq -r '.on.workflow_call.inputs."container-prefix".default // "<unset>" | to_string' "$wf")"
  [ "$value" = "" ] || printf 'the container-prefix default is not empty: %s\n' "$value"

  for secret in APP_CLIENT_ID APP_PRIVATE_KEY; do
    value="$(yq -r ".on.workflow_call.secrets.${secret}.required // \"<unset>\" | to_string" "$wf")"
    if [ "$value" != "true" ]; then
      printf 'workflow_call secret %s is not required: true: %s\n' "$secret" "$value"
    fi
  done
  value="$(yq -o=json -I=0 '.permissions // null' "$wf")"
  if [ "$value" != '{"contents":"read"}' ]; then
    printf 'the workflow permissions are not exactly contents: read: %s\n' "$value"
  fi

  jobs="$(yq -r '(.jobs // {}) | keys | sort | join(",")' "$wf")"
  if [ "$jobs" != "container-prefix,docs-coverage,report" ]; then
    printf 'the jobs are not exactly container-prefix,docs-coverage,report: %s\n' "${jobs:-<none>}"
    return 0
  fi

  value="$(yq -r '.jobs."container-prefix".environment // "<unset>" | to_string' "$wf")"
  [ "$value" = "automation" ] || printf 'the container-prefix job environment is not automation: %s\n' "$value"
  value="$(yq -r '[.jobs."container-prefix".steps[] | select(.uses == "./actions/shared/setup/container-prefix") | .with."container-prefix"] | join(",")' "$wf")"
  [ "$value" = '${{ inputs.container-prefix }}' ] ||
    printf 'the container-prefix job does not resolve the input: %s\n' "$value"
  value="$(yq -r "${job}.needs // [] | (if tag == \"!!str\" then [.] else . end) | join(\",\")" "$wf")"
  [ "$value" = "container-prefix" ] || printf 'the docs-coverage job needs are not exactly container-prefix: %s\n' "$value"

  value="$(yq -r "${job}.name // \"<unset>\"" "$wf")"
  [ "$value" = "docs-coverage" ] || printf 'the job name is not docs-coverage: %s\n' "$value"
  value="$(yq -r "${job}.environment // \"<unset>\" | to_string" "$wf")"
  [ "$value" = "automation" ] || printf 'the job environment is not automation: %s\n' "$value"
  value="$(yq -r "${job}.\"runs-on\" // \"<unset>\" | to_string" "$wf")"
  [ "$value" = "ubuntu-24.04" ] || printf 'the job runs-on is not ubuntu-24.04: %s\n' "$value"
  value="$(yq -r "${job}.\"timeout-minutes\" // \"<unset>\" | to_string" "$wf")"
  [ "$value" = "30" ] || printf 'the job timeout-minutes is not 30: %s\n' "$value"
  if [ "$(yq -o=json -I=0 "${job}.concurrency // null" "$wf")" != '{"group":"${{ github.repository }}/docs-coverage","cancel-in-progress":false}' ]; then
    printf 'the job concurrency is not ${{ github.repository }}/docs-coverage, never cancelled\n'
  fi
  if [ "$(yq -r "${job} | has(\"if\")" "$wf")" = "true" ]; then
    printf 'the job has an if:\n'
  fi
  value="$(yq -r "${job}.container // \"<unset>\"" "$wf")"
  [ "$value" = 'ghcr.io/vergil-project/${{ needs.container-prefix.outputs.container-prefix }}-base:latest' ] ||
    printf 'the job container is not the prefixed base image: %s\n' "$value"
  if [ "$(yq -r "[${job} | .. | select(tag == \"!!map\") | select(has(\"continue-on-error\"))] | length" "$wf")" != "0" ]; then
    printf 'the job sets continue-on-error\n'
  fi

  token_count="$(yq -r "[${job}.steps[] | select((.uses // \"\") | test(\"^actions/create-github-app-token@\"))] | length" "$wf")"
  token_idx="$(yq -r "[${job}.steps | to_entries | .[]
    | select((.value.uses // \"\") | test(\"^actions/create-github-app-token@\")) | .key] | .[0] // \"\"" "$wf")"
  checkout_count="$(yq -r "[${job}.steps[] | select((.uses // \"\") | test(\"^actions/checkout@\"))] | length" "$wf")"
  checkout_idx="$(yq -r "[${job}.steps | to_entries | .[]
    | select((.value.uses // \"\") | test(\"^actions/checkout@\")) | .key] | .[0] // \"\"" "$wf")"
  setup_count="$(yq -r "[${job}.steps[] | select((.uses // \"\") == \"./actions/shared/setup/vergil\")] | length" "$wf")"
  setup_idx="$(yq -r "[${job}.steps | to_entries | .[]
    | select((.value.uses // \"\") == \"./actions/shared/setup/vergil\") | .key] | .[0] // \"\"" "$wf")"

  if [ "$token_count" != "1" ]; then
    printf 'the job has %s create-github-app-token steps, not 1\n' "$token_count"
  fi
  if [ "$checkout_count" != "1" ]; then
    printf 'the job has %s actions/checkout steps, not 1\n' "$checkout_count"
  else
    value="$(yq -r "${job}.steps[${checkout_idx}].uses" "$wf")"
    [ "$value" = "actions/checkout@v6" ] || printf 'the checkout is not actions/checkout@v6: %s\n' "$value"
  fi
  if [ "$setup_count" != "1" ]; then
    printf 'the job has %s steps using ./actions/shared/setup/vergil, not 1\n' "$setup_count"
  elif [ "$checkout_count" = "1" ] && [ "$setup_idx" -lt "$checkout_idx" ]; then
    printf 'the vergil setup does not follow the checkout\n'
  fi

  if [ "$token_count" = "1" ]; then
    if [ "$checkout_count" = "1" ] && [ "$token_idx" -gt "$checkout_idx" ]; then
      printf 'the token is minted after the checkout\n'
    fi
    if [ "$(yq -r "${job}.steps[${token_idx}].with // {} | has(\"repositories\")" "$wf")" = "true" ]; then
      printf 'the token step sets repositories: the token is not scoped to the org\n'
    fi
    value="$(yq -r "${job}.steps[${token_idx}].with.owner // \"<unset>\"" "$wf")"
    [ "$value" = '${{ github.repository_owner }}' ] || printf 'the token step owner is not ${{ github.repository_owner }}: %s\n' "$value"
    permissions="$(yq -r "${job}.steps[${token_idx}].with // {} | to_entries | .[]
      | select(.key | test(\"^permission-\")) | .key + \"=\" + (.value | to_string)" "$wf" | sort)"
    if [ "$permissions" != "$expected_permissions" ]; then
      printf 'the token permissions are not exactly contents read and metadata read: %s\n' \
        "$(paste -sd, - <<<"$permissions")"
    fi
    value="$(yq -r "${job}.steps[${token_idx}].id // \"\"" "$wf")"
    [ "$value" = "app-token" ] || printf 'the token step id is not app-token\n'
  fi

  # Every string value that names secrets, wherever it is (comments are not
  # values). Only the docs-coverage job is checked here: the report job's
  # ops-report step passes the same secrets, as the reporting-jobs test checks.
  while IFS=$'\t' read -r path value; do
    [ -n "$path" ] || continue
    case "$path" in
      jobs.docs-coverage.*) ;;
      *) continue ;;
    esac
    case "$path" in
      "jobs.docs-coverage.steps.${token_idx:-x}.with.app-id")
        expected='${{ secrets.APP_CLIENT_ID }}'
        ;;
      "jobs.docs-coverage.steps.${token_idx:-x}.with.private-key")
        expected='${{ secrets.APP_PRIVATE_KEY }}'
        ;;
      *)
        printf 'secrets referenced outside the token step inputs: %s: %s\n' "$path" "$value"
        continue
        ;;
    esac
    if [ "$value" != "$expected" ]; then
      printf '%s is not %s: %s\n' "$path" "$expected" "$value"
    fi
  done < <(yq -r '.. | select(tag == "!!str" and test("(?i)(^|[^A-Za-z0-9_])secrets([^A-Za-z0-9_]|$)"))
    | [(path | join(".")), .] | @tsv' "$wf")

  # The verify step runs after the setup and before any token use by the check.
  verify_count="$(yq -r "[${job}.steps[] | select((.run // \"\") | test(\"vrg-whoami --mode\"))] | length" "$wf")"
  verify_idx="$(yq -r "[${job}.steps | to_entries | .[]
    | select((.value.run // \"\") | test(\"vrg-whoami --mode\")) | .key] | .[0] // \"\"" "$wf")"
  if [ "$verify_count" != "1" ]; then
    printf 'the job has %s steps running vrg-whoami --mode, not 1\n' "$verify_count"
  else
    if [ "$setup_count" = "1" ] && [ "$verify_idx" -le "$setup_idx" ]; then
      printf 'the verify step is not after the vergil setup\n'
    fi
    run="$(yq -r "${job}.steps[${verify_idx}].run" "$wf")"
    if [[ "$run" != *'!= "automation"'* ]] || [[ "$run" != *'exit 1'* ]]; then
      printf 'the verify step does not fail unless the mode is automation\n'
    fi
    for value in 'GH_TOKEN=${{ steps.app-token.outputs.token }}' \
      'VRG_AUTOMATION_APP=${{ vars.VRG_AUTOMATION_APP }}'; do
      if [ "$(N="${value%%=*}" yq -r "${job}.steps[${verify_idx}].env[strenv(N)] // \"<unset>\"" "$wf")" != "${value#*=}" ]; then
        printf 'the verify step %s is not %s\n' "${value%%=*}" "${value#*=}"
      fi
    done
  fi

  cov_count="$(yq -r "[${job}.steps[] | select((.run // \"\") | test(\"vrg-docs-nav-check\"))] | length" "$wf")"
  cov_idx="$(yq -r "[${job}.steps | to_entries | .[]
    | select((.value.run // \"\") | test(\"vrg-docs-nav-check\")) | .key] | .[0] // \"\"" "$wf")"
  if [ "$cov_count" != "1" ]; then
    printf 'the job has %s steps running vrg-docs-nav-check, not 1\n' "$cov_count"
  else
    if [ "$verify_count" = "1" ] && [ "$cov_idx" -le "$verify_idx" ]; then
      printf 'the coverage step is not after the verify step\n'
    fi
    run="$(yq -r "${job}.steps[${cov_idx}].run" "$wf")"
    [ "$run" = 'vrg-docs-nav-check --coverage "$ORG"' ] ||
      printf 'the coverage step does not run exactly vrg-docs-nav-check --coverage "$ORG": %s\n' "$run"
    for value in 'ORG=${{ github.repository_owner }}' \
      'GH_TOKEN=${{ steps.app-token.outputs.token }}' \
      'VRG_TRUSTED_AUTHORS=${{ vars.VRG_TRUSTED_AUTHORS }}'; do
      if [ "$(N="${value%%=*}" yq -r "${job}.steps[${cov_idx}].env[strenv(N)] // \"<unset>\"" "$wf")" != "${value#*=}" ]; then
        printf 'the coverage step %s is not %s\n' "${value%%=*}" "${value#*=}"
      fi
    done
  fi
  if [ "$(yq -r '[.. | select(tag == "!!str" and test("--report-only"))] | length' "$wf")" != "0" ]; then
    printf 'a value runs --report-only: a failing coverage check would report and exit 0\n'
  fi

  # The reporting job: the workflow's one ops-report step, in report, for
  # docs-coverage. The docs-coverage job reports nothing itself.
  ops_total="$(yq -r '[.. | select(tag == "!!str" and test("actions/ops/report"))] | length' "$wf")"
  if [ "$ops_total" != "1" ]; then
    printf 'the workflow has %s ops-report steps, not 1\n' "$ops_total"
  fi
  ops_docs="$(yq -r "[${job}.steps[]? | select((.uses // \"\") | test(\"actions/ops/report\"))] | length" "$wf")"
  if [ "$ops_docs" != "0" ]; then
    printf 'ops-report runs inside the docs-coverage job\n'
  fi
  ops_report="$(yq -r '[.jobs.report.steps[]? | select((.uses // "") | test("actions/ops/report"))] | length' "$wf")"
  if [ "$ops_report" != "1" ]; then
    printf 'the report job has %s ops-report steps, not 1\n' "$ops_report"
  else
    value="$(yq -r '.jobs.report.steps[] | select((.uses // "") | test("actions/ops/report")) | .with.job // "<unset>"' "$wf")"
    [ "$value" = "docs-coverage" ] || printf "the report job's ops-report step is not for job docs-coverage: %s\n" "$value"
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

# expect_caught <case> <yq edit> <substring of the expected violation> —
# apply the edit to a copy of the real workflow and expect the violation.
expect_caught() {
  local wf="${tmp}/$1.yml" out
  cp "$real" "$wf"
  if ! out="$(yq -i "$2" "$wf" 2>&1)"; then
    fail_case "$1" "the fixture edit does not apply to the workflow: ${out}"
    return 0
  fi
  out="$(violations "$wf")"
  case "$out" in
    *"$3"*) pass_case "$1" ;;
    *) fail_case "$1" "expected a violation containing '$3', got: ${out:-<none>}" ;;
  esac
}

case_real_workflow() {
  expect_clean "ops-docs-coverage-keeps-its-layout" "$real"
}

# shellcheck disable=SC2016 # yq edits holding literal GitHub Actions expressions
case_fixtures() {
  local token='(.jobs."docs-coverage".steps[] | select((.uses // "") | test("^actions/create-github-app-token@")))'
  local checkout='(.jobs."docs-coverage".steps[] | select((.uses // "") | test("^actions/checkout@")))'
  local setup='(.jobs."docs-coverage".steps[] | select((.uses // "") == "./actions/shared/setup/vergil"))'
  local verify='(.jobs."docs-coverage".steps[] | select((.run // "") | test("vrg-whoami --mode")))'
  local cov='(.jobs."docs-coverage".steps[] | select((.run // "") | test("vrg-docs-nav-check")))'

  expect_caught "fixture-extra-trigger-caught" \
    '.on.schedule = [{"cron": "0 6 * * *"}]' \
    "the triggers are not exactly workflow_call"
  expect_caught "fixture-optional-key-caught" \
    '.on.workflow_call.secrets.APP_PRIVATE_KEY.required = false' \
    "workflow_call secret APP_PRIVATE_KEY is not required: true"
  expect_caught "fixture-extra-input-caught" \
    '.on.workflow_call.inputs.window = {"type": "string", "required": false}' \
    "the workflow_call inputs are not exactly container-prefix"
  expect_caught "fixture-prefix-default-caught" \
    '.on.workflow_call.inputs."container-prefix".default = "dev"' \
    "the container-prefix default is not empty"
  expect_caught "fixture-workflow-write-permission-caught" \
    '.permissions.contents = "write"' \
    "the workflow permissions are not exactly contents: read"
  expect_caught "fixture-extra-job-caught" \
    '.jobs.extra = .jobs.report' \
    "the jobs are not exactly container-prefix,docs-coverage,report"
  expect_caught "fixture-job-renamed-caught" \
    '.jobs."docs-coverage".name = "coverage"' \
    "the job name is not docs-coverage"
  expect_caught "fixture-no-environment-caught" \
    'del(.jobs."docs-coverage".environment)' \
    "the job environment is not automation"
  expect_caught "fixture-runner-caught" \
    '.jobs."docs-coverage"."runs-on" = "ubuntu-22.04"' \
    "the job runs-on is not ubuntu-24.04"
  expect_caught "fixture-timeout-caught" \
    '.jobs."docs-coverage"."timeout-minutes" = 360' \
    "the job timeout-minutes is not 30"
  expect_caught "fixture-cancelled-concurrency-caught" \
    '.jobs."docs-coverage".concurrency."cancel-in-progress" = true' \
    "the job concurrency is not"
  expect_caught "fixture-job-if-caught" \
    '.jobs."docs-coverage".if = "github.event_name == '"'"'schedule'"'"'"' \
    "the job has an if:"
  expect_caught "fixture-container-caught" \
    '.jobs."docs-coverage".container = "ghcr.io/vergil-project/prod-base:latest"' \
    "the job container is not the prefixed base image"
  expect_caught "fixture-job-continue-on-error-caught" \
    '.jobs."docs-coverage"."continue-on-error" = true' \
    "the job sets continue-on-error"
  expect_caught "fixture-second-token-caught" \
    '.jobs."docs-coverage".steps += [.jobs."docs-coverage".steps[0]]' \
    "the job has 2 create-github-app-token steps, not 1"
  expect_caught "fixture-token-after-checkout-caught" \
    '.jobs."docs-coverage".steps |= ([.[1], .[0]] + .[2:])' \
    "the token is minted after the checkout"
  expect_caught "fixture-token-repositories-caught" \
    "${token}"'.with.repositories = "vergil-actions"' \
    "the token step sets repositories"
  expect_caught "fixture-token-owner-missing-caught" \
    "del(${token}.with.owner)" \
    "the token step owner is not"
  expect_caught "fixture-token-contents-write-caught" \
    "${token}"'.with."permission-contents" = "write"' \
    "the token permissions are not exactly contents read and metadata read"
  expect_caught "fixture-token-extra-permission-caught" \
    "${token}"'.with."permission-actions" = "read"' \
    "the token permissions are not exactly"
  expect_caught "fixture-token-id-caught" \
    "${token}"'.id = "token"' \
    "the token step id is not app-token"
  expect_caught "fixture-swapped-key-caught" \
    "${token}"'.with.app-id = "${{ secrets.APP_PRIVATE_KEY }}"' \
    'app-id is not ${{ secrets.APP_CLIENT_ID }}'
  expect_caught "fixture-key-on-check-caught" \
    "${cov}"'.env.KEY = "${{ secrets.APP_PRIVATE_KEY }}"' \
    "secrets referenced outside the token step inputs: jobs.docs-coverage.steps"
  expect_caught "fixture-dynamic-secrets-caught" \
    '.jobs."docs-coverage".env.ALL = "${{ toJSON(secrets) }}"' \
    "secrets referenced outside the token step inputs: jobs.docs-coverage.env.ALL"
  expect_caught "fixture-checkout-other-version-caught" \
    "${checkout}"'.uses = "actions/checkout@v5"' \
    "the checkout is not actions/checkout@v6"
  expect_caught "fixture-checkout-missing-caught" \
    "del(${checkout})" \
    "the job has 0 actions/checkout steps, not 1"
  expect_caught "fixture-setup-missing-caught" \
    "del(${setup})" \
    "the job has 0 steps using ./actions/shared/setup/vergil, not 1"
  expect_caught "fixture-setup-before-checkout-caught" \
    '.jobs."docs-coverage".steps |= ([.[0], .[2], .[1]] + .[3:])' \
    "the vergil setup does not follow the checkout"
  expect_caught "fixture-verify-missing-caught" \
    "del(${verify})" \
    "the job has 0 steps running vrg-whoami --mode, not 1"
  expect_caught "fixture-verify-no-exit-caught" \
    "${verify}"'.run = "vrg-whoami --mode"' \
    "the verify step does not fail unless the mode is automation"
  expect_caught "fixture-verify-token-caught" \
    "${verify}"'.env.GH_TOKEN = "${{ github.token }}"' \
    "the verify step GH_TOKEN is not"
  expect_caught "fixture-verify-no-automation-app-caught" \
    "del(${verify}.env.VRG_AUTOMATION_APP)" \
    "the verify step VRG_AUTOMATION_APP is not"
  expect_caught "fixture-coverage-missing-caught" \
    "del(${cov})" \
    "the job has 0 steps running vrg-docs-nav-check, not 1"
  expect_caught "fixture-coverage-report-only-caught" \
    "${cov}"'.run = "vrg-docs-nav-check --coverage \"$ORG\" --report-only"' \
    "a value runs --report-only"
  expect_caught "fixture-coverage-command-caught" \
    "${cov}"'.run = "vrg-docs-nav-check --coverage vergil-project"' \
    "the coverage step does not run exactly"
  expect_caught "fixture-coverage-continue-on-error-caught" \
    "${cov}"'."continue-on-error" = true' \
    "the job sets continue-on-error"
  expect_caught "fixture-coverage-org-caught" \
    "${cov}"'.env.ORG = "vergil-project"' \
    "the coverage step ORG is not"
  expect_caught "fixture-coverage-token-caught" \
    "${cov}"'.env.GH_TOKEN = "${{ github.token }}"' \
    "the coverage step GH_TOKEN is not"
  expect_caught "fixture-coverage-no-trusted-authors-caught" \
    "del(${cov}.env.VRG_TRUSTED_AUTHORS)" \
    "the coverage step VRG_TRUSTED_AUTHORS is not"
  expect_caught "fixture-in-job-report-caught" \
    '.jobs."docs-coverage".steps += [{"name": "Report", "uses": "./actions/ops/report", "with": {"job": "docs-coverage"}}]' \
    "ops-report runs inside the docs-coverage job"
  expect_caught "fixture-report-wrong-job-caught" \
    '.jobs.report.steps[1].with.job = "epic-sweep"' \
    "the report job's ops-report step is not for job docs-coverage: epic-sweep"
  expect_caught "fixture-report-missing-caught" \
    'del(.jobs.report.steps[1])' \
    "the report job has 0 ops-report steps, not 1"
}

case_real_workflow
case_fixtures

printf '\n%d passed, %d failed\n' "$pass" "$fail"
[ "$fail" -eq 0 ]
