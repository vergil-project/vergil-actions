#!/usr/bin/env bash
#
# Test the docs navigation check in the docs workflows (issue #1453).
#
# ci-docs.yml's build job runs `vrg-docs-nav-check --site-dir` on the site its
# Build docs step writes to $RUNNER_TEMP/site, right after the build and only
# where the detect step found docs. cd-docs.yml's deploy job runs a strict
# build to the same directory and the same check before Deploy docs, so a site
# that fails the check is never published once the org enforces it. Neither
# step is report-only: the mode comes from the released tooling and the org's
# lists, and an internal error (exit 2) always fails the job.
#
# Framework-free and developer-runnable: `bash nav-check.test.sh`.
# CI runs it from .github/workflows/smoke-cd-docs.yml. It needs `yq` (mikefarah
# v4, preinstalled on GitHub's ubuntu runners) and touches no network.
#
# The rules:
#   * ci-docs.yml, job build: the step "Check docs navigation" comes immediately
#     after "Build docs"; Build docs builds with -d "$RUNNER_TEMP/site"; the
#     check step runs only when steps.detect.outputs.present == 'true'; it runs
#     `vrg-docs-nav-check --site-dir "$RUNNER_TEMP/site"`.
#   * cd-docs.yml, job deploy: "Stage documentation sources" < "Resolve mkdocs
#     command" < "Build docs for the navigation check" < "Check docs navigation"
#     < "Deploy docs"; the build is strict and writes to $RUNNER_TEMP/site; the
#     check runs the same command on that directory.
#   * In both workflows neither the build-for-check step nor the check step has
#     continue-on-error, --report-only or `|| true` in its run.
# Fixture workflows check that each rule catches its violation.
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
repo_root="$(cd "${here}/../../../../.." && pwd)"
workflows="${repo_root}/.github/workflows"

if ! command -v yq >/dev/null 2>&1; then
  printf 'nav-check.test.sh needs yq on PATH\n' >&2
  exit 1
fi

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

CHECK_NAME='Check docs navigation'
CHECK_RUN="vrg-docs-nav-check --site-dir \"\$RUNNER_TEMP/site\""
SITE_ARG="-d \"\$RUNNER_TEMP/site\""
DETECT_IF="steps.detect.outputs.present == 'true'"
CD_STAGE='Stage documentation sources'
CD_RESOLVE='Resolve mkdocs command'
CD_BUILD='Build docs for the navigation check'
CD_DEPLOY='Deploy docs'

# job_present <wf> <job> — prints a violation and returns 1 when the job is
# absent or the file cannot be read.
job_present() {
  if [ "$(yq -r ".jobs | has(\"$2\")" "$1")" = "true" ]; then
    return 0
  fi
  printf 'has no %s job (or the file cannot be read)\n' "$2"
  return 1
}

# step_index <wf> <job> <name> — 0-based position of the first step named
# <name>, or <missing>.
step_index() {
  yq -r "(.jobs.\"$2\".steps // []) | to_entries | map(select(.value.name == \"$3\")) | .[0].key // \"<missing>\"" "$1"
}

# step_expr <wf> <job> <name> <expr> — <expr> applied to the first step named
# <name>, or <missing>.
step_expr() {
  yq -r "(.jobs.\"$2\".steps // []) | map(select(.name == \"$3\")) | if length == 0 then \"<missing>\" else (.[0] | $4) end" "$1"
}

# need_step <wf> <job> <name> — prints a violation and returns 1 when the step
# is absent.
need_step() {
  if [ "$(step_index "$1" "$2" "$3")" = "<missing>" ]; then
    printf '%s has no %s step\n' "$2" "$3"
    return 1
  fi
  return 0
}

# check_run_violation <wf> <job> — the check step runs CHECK_RUN exactly.
check_run_violation() {
  local run
  run="$(step_expr "$1" "$2" "$CHECK_NAME" '.run // ""')"
  if [ "$run" != "$CHECK_RUN" ]; then
    printf '%s does not run %s (run: %s)\n' "$CHECK_NAME" "$CHECK_RUN" "$run"
  fi
  return 0
}

# unguarded_violations <wf> <job> <name> — the step carries no
# continue-on-error, no --report-only and no `|| true`.
unguarded_violations() {
  local wf="$1" job="$2" name="$3" has run
  # A missing step is reported by the presence rules, not here.
  if [ "$(step_index "$wf" "$job" "$name")" = "<missing>" ]; then
    return 0
  fi
  has="$(step_expr "$wf" "$job" "$name" 'has("continue-on-error")')"
  if [ "$has" = "true" ]; then
    printf '%s has continue-on-error\n' "$name"
  fi
  run="$(step_expr "$wf" "$job" "$name" '.run // ""')"
  case "$run" in
    *--report-only*) printf '%s passes --report-only\n' "$name" ;;
  esac
  case "$run" in
    *'|| true'*) printf '%s has || true in its run\n' "$name" ;;
  esac
  return 0
}

# ci_violations <wf> — the rules for ci-docs.yml's build job.
ci_violations() {
  local wf="$1" build_idx check_idx cond run
  job_present "$wf" build || return 0
  if ! need_step "$wf" build 'Build docs'; then
    return 0
  fi
  if ! need_step "$wf" build "$CHECK_NAME"; then
    return 0
  fi
  build_idx="$(step_index "$wf" build 'Build docs')"
  check_idx="$(step_index "$wf" build "$CHECK_NAME")"
  if [ "$check_idx" -ne $((build_idx + 1)) ]; then
    printf '%s (step %s) is not immediately after Build docs (step %s)\n' \
      "$CHECK_NAME" "$check_idx" "$build_idx"
  fi
  run="$(step_expr "$wf" build 'Build docs' '.run // ""')"
  case "$run" in
    *"$SITE_ARG"*) ;;
    *) printf "Build docs does not build to \$RUNNER_TEMP/site (%s)\n" "$SITE_ARG" ;;
  esac
  cond="$(step_expr "$wf" build "$CHECK_NAME" '.if // ""')"
  if [ "$cond" != "$DETECT_IF" ]; then
    printf '%s is not guarded by %s (if: %s)\n' "$CHECK_NAME" "$DETECT_IF" "$cond"
  fi
  check_run_violation "$wf" build
  unguarded_violations "$wf" build 'Build docs'
  unguarded_violations "$wf" build "$CHECK_NAME"
  return 0
}

# cd_violations <wf> — the rules for cd-docs.yml's deploy job.
cd_violations() {
  local wf="$1" name pos prev_name='' prev_pos=-1 run
  local -a order=("$CD_STAGE" "$CD_RESOLVE" "$CD_BUILD" "$CHECK_NAME" "$CD_DEPLOY")
  job_present "$wf" deploy || return 0
  for name in "${order[@]}"; do
    if ! need_step "$wf" deploy "$name"; then
      continue
    fi
    pos="$(step_index "$wf" deploy "$name")"
    if [ "$pos" -le "$prev_pos" ]; then
      printf '%s (step %s) must come after %s (step %s)\n' "$name" "$pos" "$prev_name" "$prev_pos"
    fi
    prev_name="$name"
    prev_pos="$pos"
  done
  if need_step "$wf" deploy "$CD_BUILD"; then
    run="$(step_expr "$wf" deploy "$CD_BUILD" '.run // ""')"
    case "$run" in
      *--strict*) ;;
      *) printf '%s does not run a --strict build\n' "$CD_BUILD" ;;
    esac
    case "$run" in
      *"$SITE_ARG"*) ;;
      *) printf "%s does not build to \$RUNNER_TEMP/site (%s)\n" "$CD_BUILD" "$SITE_ARG" ;;
    esac
  fi
  if need_step "$wf" deploy "$CHECK_NAME"; then
    check_run_violation "$wf" deploy
  fi
  unguarded_violations "$wf" deploy "$CD_BUILD"
  unguarded_violations "$wf" deploy "$CHECK_NAME"
  return 0
}

# expect <case> <violations output> [<substring of the expected violation>]
# — clean when no substring is given, else caught.
expect() {
  if [ "$#" -eq 2 ]; then
    if [ -n "$2" ]; then
      fail_case "$1" "$2"
      return 0
    fi
    pass_case "$1"
    return 0
  fi
  case "$2" in
    *"$3"*) pass_case "$1" ;;
    *) fail_case "$1" "expected a violation containing '$3', got: ${2:-<none>}" ;;
  esac
}

# mutate <src> <dst> <yq expression> — writes <dst> with one edit applied.
mutate() {
  yq "$3" "$1" >"$2"
}

# ci_fixture <file> [gap] — a minimal ci-docs.yml build job that passes every
# rule. "gap" puts a step between Build docs and the check.
ci_fixture() {
  {
    cat <<'YAML'
jobs:
  build:
    steps:
      - name: Detect docs
        id: detect
        run: echo present=true
      - name: Build docs
        run: $MKDOCS_CMD build --strict -f "$MKDOCS_CONFIG" -d "$RUNNER_TEMP/site"
YAML
    if [ "${2:-}" = gap ]; then
      printf '      - name: Unrelated step\n        run: echo between\n'
    fi
    cat <<'YAML'
      - name: Check docs navigation
        if: steps.detect.outputs.present == 'true'
        run: vrg-docs-nav-check --site-dir "$RUNNER_TEMP/site"
YAML
  } >"$1"
}

# cd_fixture <file> — a minimal cd-docs.yml deploy job that passes every rule.
cd_fixture() {
  cat >"$1" <<'YAML'
jobs:
  deploy:
    steps:
      - name: Stage documentation sources
        uses: ./actions/shared/docs/stage
      - name: Resolve mkdocs command
        id: mkdocs-cmd
        run: echo cmd=mkdocs
      - name: Build docs for the navigation check
        run: $MKDOCS_CMD build --strict -f "$MKDOCS_CONFIG" -d "$RUNNER_TEMP/site"
      - name: Check docs navigation
        run: vrg-docs-nav-check --site-dir "$RUNNER_TEMP/site"
      - name: Deploy docs
        uses: ./actions/cd/docs/deploy
YAML
}

case_real_workflows() {
  expect "ci-docs.yml-navigation-check" "$(ci_violations "${workflows}/ci-docs.yml")"
  expect "cd-docs.yml-navigation-check" "$(cd_violations "${workflows}/cd-docs.yml")"
}

case_ci_fixtures() {
  ci_fixture "${tmp}/ci-clean.yml"
  expect "fixture-ci-clean-is-clean" "$(ci_violations "${tmp}/ci-clean.yml")"

  ci_fixture "${tmp}/ci-gap.yml" gap
  expect "fixture-ci-check-not-after-build-caught" "$(ci_violations "${tmp}/ci-gap.yml")" \
    "is not immediately after Build docs"

  mutate "${tmp}/ci-clean.yml" "${tmp}/ci-missing.yml" \
    'del(.jobs.build.steps[] | select(.name == "Check docs navigation"))'
  expect "fixture-ci-check-missing-caught" "$(ci_violations "${tmp}/ci-missing.yml")" \
    "build has no Check docs navigation step"

  mutate "${tmp}/ci-clean.yml" "${tmp}/ci-unguarded.yml" \
    'del(.jobs.build.steps[] | select(.name == "Check docs navigation") | .if)'
  expect "fixture-ci-check-unguarded-caught" "$(ci_violations "${tmp}/ci-unguarded.yml")" \
    "is not guarded by steps.detect.outputs.present == 'true'"

  mutate "${tmp}/ci-clean.yml" "${tmp}/ci-site.yml" \
    '(.jobs.build.steps[] | select(.name == "Build docs") | .run) |= sub("-d \"", "-x \"")'
  expect "fixture-ci-build-not-to-site-caught" "$(ci_violations "${tmp}/ci-site.yml")" \
    "Build docs does not build to"

  mutate "${tmp}/ci-clean.yml" "${tmp}/ci-coe.yml" \
    '(.jobs.build.steps[] | select(.name == "Check docs navigation") | .["continue-on-error"]) = true'
  expect "fixture-ci-continue-on-error-caught" "$(ci_violations "${tmp}/ci-coe.yml")" \
    "Check docs navigation has continue-on-error"

  mutate "${tmp}/ci-clean.yml" "${tmp}/ci-report.yml" \
    '(.jobs.build.steps[] | select(.name == "Check docs navigation") | .run) |= sub("--site-dir", "--report-only --site-dir")'
  expect "fixture-ci-report-only-caught" "$(ci_violations "${tmp}/ci-report.yml")" \
    "Check docs navigation passes --report-only"

  mutate "${tmp}/ci-clean.yml" "${tmp}/ci-or-true.yml" \
    '(.jobs.build.steps[] | select(.name == "Check docs navigation") | .run) |= . + " || true"'
  expect "fixture-ci-or-true-caught" "$(ci_violations "${tmp}/ci-or-true.yml")" \
    'Check docs navigation has || true in its run'
}

case_cd_fixtures() {
  cd_fixture "${tmp}/cd-clean.yml"
  expect "fixture-cd-clean-is-clean" "$(cd_violations "${tmp}/cd-clean.yml")"

  mutate "${tmp}/cd-clean.yml" "${tmp}/cd-missing.yml" \
    'del(.jobs.deploy.steps[] | select(.name == "Check docs navigation"))'
  expect "fixture-cd-check-missing-caught" "$(cd_violations "${tmp}/cd-missing.yml")" \
    "deploy has no Check docs navigation step"

  mutate "${tmp}/cd-clean.yml" "${tmp}/cd-after-deploy.yml" \
    '.jobs.deploy.steps = ([.jobs.deploy.steps[] | select(.name != "Check docs navigation")] + [.jobs.deploy.steps[] | select(.name == "Check docs navigation")])'
  expect "fixture-cd-check-after-deploy-caught" "$(cd_violations "${tmp}/cd-after-deploy.yml")" \
    "must come after Check docs navigation"

  mutate "${tmp}/cd-clean.yml" "${tmp}/cd-no-strict.yml" \
    '(.jobs.deploy.steps[] | select(.name == "Build docs for the navigation check") | .run) |= sub("--strict ", "")'
  expect "fixture-cd-build-not-strict-caught" "$(cd_violations "${tmp}/cd-no-strict.yml")" \
    "does not run a --strict build"

  mutate "${tmp}/cd-clean.yml" "${tmp}/cd-site.yml" \
    '(.jobs.deploy.steps[] | select(.name == "Build docs for the navigation check") | .run) |= sub("-d \"", "-x \"")'
  expect "fixture-cd-build-not-to-site-caught" "$(cd_violations "${tmp}/cd-site.yml")" \
    "does not build to"

  mutate "${tmp}/cd-clean.yml" "${tmp}/cd-coe.yml" \
    '(.jobs.deploy.steps[] | select(.name == "Check docs navigation") | .["continue-on-error"]) = true'
  expect "fixture-cd-continue-on-error-caught" "$(cd_violations "${tmp}/cd-coe.yml")" \
    "Check docs navigation has continue-on-error"

  mutate "${tmp}/cd-clean.yml" "${tmp}/cd-report.yml" \
    '(.jobs.deploy.steps[] | select(.name == "Check docs navigation") | .run) |= sub("--site-dir", "--report-only --site-dir")'
  expect "fixture-cd-report-only-caught" "$(cd_violations "${tmp}/cd-report.yml")" \
    "Check docs navigation passes --report-only"

  mutate "${tmp}/cd-clean.yml" "${tmp}/cd-or-true.yml" \
    '(.jobs.deploy.steps[] | select(.name == "Check docs navigation") | .run) |= . + " || true"'
  expect "fixture-cd-or-true-caught" "$(cd_violations "${tmp}/cd-or-true.yml")" \
    'Check docs navigation has || true in its run'
}

case_real_workflows
case_ci_fixtures
case_cd_fixtures

printf '\n%d passed, %d failed\n' "$pass" "$fail"
[ "$fail" -eq 0 ]
