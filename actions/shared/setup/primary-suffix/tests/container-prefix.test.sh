#!/usr/bin/env bash
#
# Test that `container-prefix` is resolved in CI for every reusable workflow
# (`on: workflow_call`) in .github/workflows that runs a job in a vergil image
# (vergil-project/vergil-actions#1540, after #1134). The prefix comes from the
# caller's explicit `container-prefix` input when it is set, and otherwise from
# `vrg-container-prefix` (the repo's `[container].prefix`, `prod` when unset),
# resolved by ./actions/shared/setup/container-prefix. A caller can still
# switch each workflow file between the `prod-` and `dev-` images on its own.
#
# Framework-free and developer-runnable: `bash container-prefix.test.sh`. CI
# runs it from .github/workflows/smoke-setup-vergil.yml. It needs `yq`
# (mikefarah v4, preinstalled on GitHub's ubuntu runners) and touches no
# network.
#
# The rules, for each reusable workflow:
#   * no string in it names a `ghcr.io/vergil-project/prod-` image (comments
#     are not strings);
#   * every step that uses ./actions/shared/setup/container-prefix passes
#     `container-prefix: ${{ inputs.container-prefix }}` (the input, never a
#     literal prefix);
#   * a job's prefix is a "resolved prefix" only when it is the output of a
#     container-prefix step, either in that same job (`${{ steps.<id>.outputs.
#     prefix }}`) or in a job the consumer needs (`${{ needs.<job>.outputs.
#     <key> }}`, where that output is such a step output);
#   * every job `container:` (or `container.image`) is either
#     `ghcr.io/vergil-project/${{ needs.<job>.outputs.<key> }}-...` with a
#     resolved prefix, or `${{ matrix.image }}` whose matrix comes only from
#     `needs.<job>.outputs.<key>` values set by a step that runs
#     ./actions/ci/matrix or ./actions/package/image-prefix with a resolved
#     prefix, and the job needs the producer job;
#   * every job that calls a workflow of this repo that declares
#     `container-prefix` passes `${{ inputs.container-prefix }}` on;
#   * a workflow with any such job declares the input (string, optional,
#     default empty).
# The repo's own top-level workflows (cd.yml, ci.yml, ops.yml, the smoke
# workflows) are not reusable and are not checked. Fixture workflows check
# that each rule catches what it is for.
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
repo_root="$(cd "${here}/../../../../.." && pwd)"
workflows="${repo_root}/.github/workflows"

if ! command -v yq >/dev/null 2>&1; then
  printf 'container-prefix.test.sh needs yq on PATH\n' >&2
  exit 1
fi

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

# shellcheck disable=SC2016 # literal GitHub Actions expressions
{
  passed_on='${{ inputs.container-prefix }}'
  matrix_image='${{ matrix.image }}'
  # Held in variables: a literal `${{` inside [[ =~ ]] does not parse reliably.
  re_step='^\$\{\{ steps\.([A-Za-z0-9_-]+)\.outputs\.prefix \}\}$'
  re_need='^\$\{\{ needs\.([A-Za-z0-9_-]+)\.outputs\.([A-Za-z0-9_-]+) \}\}$'
  re_image='^ghcr\.io/vergil-project/\$\{\{ needs\.([A-Za-z0-9_-]+)\.outputs\.([A-Za-z0-9_-]+) \}\}-'
  re_step_output='^\$\{\{ steps\.([A-Za-z0-9_-]+)\.outputs\.[A-Za-z0-9_-]+ \}\}$'
}

# step_field <wf> <job> <step id> <yq expr> — one field of a job's step.
step_field() {
  yq -r ".jobs.\"$2\".steps[] | select(.id == \"$3\") | ($4) // \"\"" "$1"
}

# job_output <wf> <job> <key> — the raw value of a job output.
job_output() {
  yq -r ".jobs.\"$2\".outputs.\"$3\" // \"\"" "$1"
}

# has_need <wf> <job> <needed> — the job lists <needed> in its needs.
has_need() {
  local needs
  needs="$(yq -r ".jobs.\"$2\".needs // [] | (if tag == \"!!str\" then [.] else . end) | .[]" "$1")"
  grep -qxF "$3" <<<"$needs"
}

# resolver_step <wf> <job> <step id> — the step resolves the prefix from the
# caller's input, and only that.
resolver_step() {
  [ "$(step_field "$1" "$2" "$3" .uses)" = ./actions/shared/setup/container-prefix ] &&
    [ "$(step_field "$1" "$2" "$3" '.with."container-prefix"')" = "$passed_on" ]
}

# prefix_problem <wf> <job> <expr> — prints nothing when <expr>, used by <job>,
# is a resolved prefix; otherwise prints why it is not.
prefix_problem() {
  local wf="$1" job="$2" expr="$3" sid nj nk out
  if [[ "$expr" =~ $re_step ]]; then
    sid="${BASH_REMATCH[1]}"
    if ! resolver_step "$wf" "$job" "$sid"; then
      printf 'step %s of this job is not a container-prefix step fed by the input' "$sid"
    fi
    return 0
  fi
  if [[ "$expr" =~ $re_need ]]; then
    nj="${BASH_REMATCH[1]}"
    nk="${BASH_REMATCH[2]}"
    if ! has_need "$wf" "$job" "$nj"; then
      printf 'the job does not need %s' "$nj"
      return 0
    fi
    out="$(job_output "$wf" "$nj" "$nk")"
    if [[ "$out" =~ $re_step ]]; then
      sid="${BASH_REMATCH[1]}"
      if ! resolver_step "$wf" "$nj" "$sid"; then
        printf '%s.outputs.%s is not the output of a container-prefix step fed by the input' "$nj" "$nk"
      fi
      return 0
    fi
    printf '%s.outputs.%s (%s) is not a container-prefix step output' "$nj" "$nk" "$out"
    return 0
  fi
  printf '%s is not a resolved prefix' "$expr"
}

# problems <workflow file> — prints one line per broken rule; none means the
# file honours its container-prefix (or is not a reusable workflow).
problems() {
  local wf="$1" dir job image include mjob ref key value step uses with
  local callee reason sid needs_input="" refs
  dir="$(dirname "$wf")"
  if [ "$(yq -r '.on.workflow_call != null' "$wf")" != true ]; then
    return 0
  fi
  while IFS= read -r value; do
    if [ -n "$value" ]; then
      printf 'names a prod image literally: %s\n' "$value"
    fi
  done < <(yq -r '.. | select(tag == "!!str") | select(contains("ghcr.io/vergil-project/prod-"))' "$wf")
  # Every resolver step is fed by the caller's input.
  # shellcheck disable=SC2016 # yq's `$j` is a yq variable, not a shell one
  while IFS=$'\t' read -r job sid with; do
    [ -n "$job" ] || continue
    needs_input=1
    if [ "$sid" = - ]; then
      printf '%s: container-prefix step has no id to read its prefix from\n' "$job"
    fi
    if [ "$with" != "$passed_on" ]; then
      printf '%s: step %s resolves the prefix from %s, not from the caller input\n' "$job" "$sid" "$with"
    fi
  done < <(yq -r '.jobs | to_entries[] | .key as $j | .value.steps[]? |
    select(.uses == "./actions/shared/setup/container-prefix") |
    [$j, (.id // "-"), (.with."container-prefix" // "-")] | @tsv' "$wf")
  while IFS=$'\t' read -r job image include; do
    [ -n "$job" ] || continue
    needs_input=1
    if [[ "$image" =~ $re_image ]]; then
      reason="$(prefix_problem "$wf" "$job" "\${{ needs.${BASH_REMATCH[1]}.outputs.${BASH_REMATCH[2]} }}")"
      if [ -n "$reason" ]; then
        printf '%s: container %s takes a prefix that is not resolved: %s\n' "$job" "$image" "$reason"
      fi
      continue
    fi
    if [ "$image" != "$matrix_image" ]; then
      printf '%s: container %s does not take its prefix from container-prefix\n' "$job" "$image"
      continue
    fi
    mapfile -t refs < <(printf '%s\n' "$include" | grep -oE 'needs\.[A-Za-z0-9_-]+\.outputs\.[A-Za-z0-9_-]+' || true)
    if [ "${#refs[@]}" -eq 0 ]; then
      printf '%s: matrix.image matrix %s is not a needs output\n' "$job" "$include"
      continue
    fi
    for ref in "${refs[@]}"; do
      ref="${ref#needs.}"
      mjob="${ref%%.outputs.*}"
      key="${ref#*.outputs.}"
      if ! has_need "$wf" "$job" "$mjob"; then
        printf '%s: takes its matrix from %s, which it does not need\n' "$job" "$mjob"
      fi
      value="$(job_output "$wf" "$mjob" "$key")"
      if ! [[ "$value" =~ $re_step_output ]]; then
        printf '%s: %s.outputs.%s (%s) is not a step output\n' "$job" "$mjob" "$key" "$value"
        continue
      fi
      step="${BASH_REMATCH[1]}"
      uses="$(step_field "$wf" "$mjob" "$step" .uses)"
      with="$(step_field "$wf" "$mjob" "$step" '.with."container-prefix"')"
      case "$uses" in
        ./actions/ci/matrix | ./actions/package/image-prefix) ;;
        *)
          printf '%s: %s step %s does not apply the prefix (uses %s)\n' "$job" "$mjob" "$step" "$uses"
          continue
          ;;
      esac
      reason="$(prefix_problem "$wf" "$mjob" "$with")"
      if [ -n "$reason" ]; then
        printf '%s: %s step %s gets container-prefix %s, not a resolved prefix: %s\n' "$job" "$mjob" "$step" "$with" "$reason"
      fi
    done
  done < <(yq -r '.jobs | to_entries[] | select(.value.container != null) |
    [.key,
     (if (.value.container | tag) == "!!map" then .value.container.image else .value.container end | tostring),
     (.value.strategy.matrix.include // "" | tostring)] | @tsv' "$wf")
  while IFS=$'\t' read -r job uses with; do
    [ -n "$job" ] || continue
    callee="$(printf '%s' "$uses" | sed -nE 's#^(\./|vergil-project/vergil-actions/)\.github/workflows/([^@/]+\.ya?ml)(@.*)?$#\2#p')"
    if [ -z "$callee" ] || [ ! -f "${dir}/${callee}" ]; then
      continue
    fi
    if [ "$(yq -r '.on.workflow_call.inputs."container-prefix" != null' "${dir}/${callee}")" != true ]; then
      continue
    fi
    needs_input=1
    if [ "$with" != "$passed_on" ]; then
      printf '%s: calls %s without passing container-prefix on (got %s)\n' "$job" "$callee" "$with"
    fi
  done < <(yq -r '.jobs | to_entries[] | select(.value.uses != null) |
    [.key, .value.uses, (.value.with."container-prefix" // "")] | @tsv' "$wf")
  if [ -n "$needs_input" ]; then
    local q='.on.workflow_call.inputs."container-prefix"'
    if [ "$(yq -r "${q}.type // \"\"" "$wf")" != string ] ||
      [ "$(yq -r "${q}.required // false" "$wf")" != false ] ||
      [ "$(yq -r "${q} | (has(\"default\") and .default == \"\")" "$wf")" != true ]; then
      printf 'runs a vergil image but does not declare container-prefix (string, optional, default empty)\n'
    fi
  fi
}

# The real workflows: every reusable one honours its input.
case_real_workflows() {
  local wf out checked=0
  for wf in "$workflows"/*.yml; do
    [ "$(yq -r '.on.workflow_call != null' "$wf")" = true ] || continue
    checked=$((checked + 1))
    out="$(problems "$wf")"
    if [ -n "$out" ]; then
      fail_case "$(basename "$wf")-honours-container-prefix" "$out"
    else
      pass_case "$(basename "$wf")-honours-container-prefix"
    fi
  done
  if [ "$checked" -eq 0 ]; then
    fail_case "reusable-workflows-found" "no reusable workflow in ${workflows}"
  fi
}

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

# fixture <name> <yaml> — writes a fixture workflow into $work.
fixture() {
  printf '%s\n' "$2" >"${work}/$1"
}

# expect_problem <case> <fixture> <want text> — the fixture breaks a rule.
expect_problem() {
  local out
  out="$(problems "${work}/$2")"
  case "$out" in
    *"$3"*) pass_case "$1" ;;
    *) fail_case "$1" "expected a problem containing '$3', got: ${out:-none}" ;;
  esac
}

# expect_clean <case> <fixture>
expect_clean() {
  local out
  out="$(problems "${work}/$2")"
  if [ -n "$out" ]; then
    fail_case "$1" "unexpected problems: ${out}"
  else
    pass_case "$1"
  fi
}

input_block='    inputs:
      container-prefix:
        type: string
        required: false
        default: ""
        description: Container image name prefix (prod or dev). Empty resolves it with vrg-container-prefix.'

# shellcheck disable=SC2016 # fixture workflows hold literal expressions
{
  fixture good.yml "on:
  workflow_call:
${input_block}
jobs:
  r:
    runs-on: ubuntu-latest
    outputs:
      container-prefix: \${{ steps.container-prefix.outputs.prefix }}
    steps:
      - uses: ./actions/shared/setup/vergil
      - id: container-prefix
        uses: ./actions/shared/setup/container-prefix
        with:
          container-prefix: \${{ inputs.container-prefix }}
  a:
    needs: r
    runs-on: ubuntu-latest
    container: ghcr.io/vergil-project/\${{ needs.r.outputs.container-prefix }}-base:latest
    steps: [{run: 'true'}]
  m:
    needs: r
    runs-on: ubuntu-latest
    outputs:
      build: \${{ steps.images.outputs.build }}
    steps:
      - id: images
        uses: ./actions/package/image-prefix
        with:
          container-prefix: \${{ needs.r.outputs.container-prefix }}
  b:
    needs: m
    runs-on: ubuntu-latest
    container: \${{ matrix.image }}
    strategy:
      matrix:
        include: \${{ fromJSON(needs.m.outputs.build) }}
    steps: [{run: 'true'}]
  c:
    uses: ./.github/workflows/good.yml
    with:
      container-prefix: \${{ inputs.container-prefix }}"

  fixture same-job.yml "on:
  workflow_call:
${input_block}
jobs:
  m:
    runs-on: ubuntu-latest
    outputs:
      build: \${{ steps.images.outputs.build }}
    steps:
      - uses: ./actions/shared/setup/vergil
      - id: prefix
        uses: ./actions/shared/setup/container-prefix
        with:
          container-prefix: \${{ inputs.container-prefix }}
      - id: images
        uses: ./actions/package/image-prefix
        with:
          container-prefix: \${{ steps.prefix.outputs.prefix }}
  b:
    needs: m
    runs-on: ubuntu-latest
    container: \${{ matrix.image }}
    strategy:
      matrix:
        include: \${{ fromJSON(needs.m.outputs.build) }}
    steps: [{run: 'true'}]"

  fixture literal.yml "on:
  workflow_call:
${input_block}
jobs:
  a:
    runs-on: ubuntu-latest
    container:
      image: ghcr.io/vergil-project/prod-base:latest
    steps: [{run: 'true'}]"

  fixture no-input.yml "on:
  workflow_call: {}
jobs:
  r:
    runs-on: ubuntu-latest
    outputs:
      container-prefix: \${{ steps.container-prefix.outputs.prefix }}
    steps:
      - id: container-prefix
        uses: ./actions/shared/setup/container-prefix
        with:
          container-prefix: \${{ inputs.container-prefix }}"

  fixture prod-default.yml "on:
  workflow_call:
    inputs:
      container-prefix:
        type: string
        required: false
        default: prod
jobs:
  r:
    runs-on: ubuntu-latest
    outputs:
      container-prefix: \${{ steps.container-prefix.outputs.prefix }}
    steps:
      - id: container-prefix
        uses: ./actions/shared/setup/container-prefix
        with:
          container-prefix: \${{ inputs.container-prefix }}"

  fixture raw-matrix.yml "on:
  workflow_call:
${input_block}
jobs:
  m:
    runs-on: ubuntu-latest
    outputs:
      build: \${{ steps.resolve.outputs.build }}
    steps:
      - id: resolve
        run: vrg-package matrix --github-output
  b:
    needs: m
    runs-on: ubuntu-latest
    container: \${{ matrix.image }}
    strategy:
      matrix:
        include: \${{ fromJSON(needs.m.outputs.build) }}
    steps: [{run: 'true'}]"

  fixture unpassed.yml "on:
  workflow_call:
${input_block}
jobs:
  r:
    runs-on: ubuntu-latest
    outputs:
      container-prefix: \${{ steps.container-prefix.outputs.prefix }}
    steps:
      - id: container-prefix
        uses: ./actions/shared/setup/container-prefix
        with:
          container-prefix: \${{ inputs.container-prefix }}
  m:
    needs: r
    runs-on: ubuntu-latest
    outputs:
      build: \${{ steps.images.outputs.build }}
    steps:
      - id: images
        uses: ./actions/package/image-prefix
        with:
          container-prefix: dev
  b:
    needs: m
    runs-on: ubuntu-latest
    container: \${{ matrix.image }}
    strategy:
      matrix:
        include: \${{ fromJSON(needs.m.outputs.build) }}
    steps: [{run: 'true'}]
  c:
    uses: vergil-project/vergil-actions/.github/workflows/good.yml@v2.1"

  fixture other-image.yml "on:
  workflow_call:
${input_block}
jobs:
  a:
    runs-on: ubuntu-latest
    container: ghcr.io/vergil-project/\${{ inputs.flavour }}-base:latest
    steps: [{run: 'true'}]"

  fixture no-need.yml "on:
  workflow_call:
${input_block}
jobs:
  r:
    runs-on: ubuntu-latest
    outputs:
      container-prefix: \${{ steps.container-prefix.outputs.prefix }}
    steps:
      - id: container-prefix
        uses: ./actions/shared/setup/container-prefix
        with:
          container-prefix: \${{ inputs.container-prefix }}
  a:
    runs-on: ubuntu-latest
    container: ghcr.io/vergil-project/\${{ needs.r.outputs.container-prefix }}-base:latest
    steps: [{run: 'true'}]"

  fixture raw-output.yml "on:
  workflow_call:
${input_block}
jobs:
  r:
    runs-on: ubuntu-latest
    outputs:
      container-prefix: \${{ inputs.container-prefix }}
    steps: [{run: 'true'}]
  a:
    needs: r
    runs-on: ubuntu-latest
    container: ghcr.io/vergil-project/\${{ needs.r.outputs.container-prefix }}-base:latest
    steps: [{run: 'true'}]"

  fixture literal-resolver.yml "on:
  workflow_call:
${input_block}
jobs:
  r:
    runs-on: ubuntu-latest
    outputs:
      container-prefix: \${{ steps.container-prefix.outputs.prefix }}
    steps:
      - id: container-prefix
        uses: ./actions/shared/setup/container-prefix
        with:
          container-prefix: prod"

  fixture not-reusable.yml "on:
  push: {}
jobs:
  a:
    runs-on: ubuntu-latest
    container: ghcr.io/vergil-project/prod-base:latest
    steps: [{run: 'true'}]"
}

case_real_workflows
expect_clean "fixture-every-form-honours-the-input" good.yml
expect_clean "fixture-accepts-a-same-job-resolver" same-job.yml
expect_problem "fixture-catches-a-literal-prod-image" literal.yml \
  "names a prod image literally: ghcr.io/vergil-project/prod-base:latest"
expect_problem "fixture-catches-a-literal-prod-container" literal.yml \
  "a: container ghcr.io/vergil-project/prod-base:latest does not take its prefix"
expect_problem "fixture-catches-a-missing-input" no-input.yml \
  "does not declare container-prefix"
expect_problem "fixture-catches-a-prod-default" prod-default.yml \
  "does not declare container-prefix (string, optional, default empty)"
expect_problem "fixture-catches-a-matrix-without-the-prefix" raw-matrix.yml \
  "b: m step resolve does not apply the prefix"
expect_problem "fixture-catches-a-fixed-prefix" unpassed.yml \
  "b: m step images gets container-prefix dev, not a resolved prefix"
expect_problem "fixture-catches-a-call-that-drops-the-prefix" unpassed.yml \
  "c: calls good.yml without passing container-prefix on"
expect_problem "fixture-catches-another-image-expression" other-image.yml \
  "does not take its prefix from container-prefix"
expect_problem "fixture-catches-an-image-without-the-need" no-need.yml \
  "the job does not need r"
expect_problem "fixture-catches-a-raw-input-output" raw-output.yml \
  "r.outputs.container-prefix (\${{ inputs.container-prefix }}) is not a container-prefix step output"
expect_problem "fixture-catches-a-literal-resolver-prefix" literal-resolver.yml \
  "r: step container-prefix resolves the prefix from prod, not from the caller input"
expect_clean "fixture-skips-a-non-reusable-workflow" not-reusable.yml

printf '\n%d passed, %d failed\n' "$pass" "$fail"
[ "$fail" -eq 0 ]
