#!/usr/bin/env bash
#
# Test the security gate in ci-security's evidence job (epic
# vergil-project/.github#1476, epic vergil-project/.github#2029 step 2). The
# gate requires trivy and semgrep to have succeeded, and nothing else. The
# codeql job and its input are gone: the workflow declares no run-codeql
# input, and the gate reads none and accepts no skipped scanner.
#
# Framework-free and developer-runnable: `bash security-gate.test.sh`. CI
# runs it from .github/workflows/smoke-setup-vergil.yml. It needs `yq`
# (mikefarah v4), `jq` and `python3`, all preinstalled on GitHub's ubuntu
# runners.
#
# The test evaluates the real `if:` expression of the evidence job. The
# evaluator below knows only the expression forms that condition uses
# (`always()`, `needs.<job>.result`, quoted strings, `true`/`false`, `==`,
# `!=`, `!`, `&&`, `||` and parentheses). Any other form, or a context name
# the case does not set (such as `inputs.run-codeql`), is an error, so a gate
# that reads an input the case does not give fails the check. The same checks
# then run against broken copies of the workflow (a gate that accepts a
# skipped scanner, a gate reading a further input, a codeql job left in
# place, and a run-codeql input declared), which must fail, so the test is
# shown to catch the drift it guards.
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
repo_root="$(cd "${here}/../../../.." && pwd)"
workflow="${repo_root}/.github/workflows/ci-security.yml"

for tool in yq jq python3; do
  if ! command -v "$tool" >/dev/null 2>&1; then
    printf 'security-gate.test.sh needs %s on PATH\n' "$tool" >&2
    exit 1
  fi
done
if [ ! -f "$workflow" ]; then
  printf 'security-gate.test.sh: missing %s\n' "$workflow" >&2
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

# evaluate <expression> <name=value>... — prints true or false, the
# expression's truth with each context name set to its value (true and false
# are booleans, anything else a string). Fails, with the reason on stderr,
# on a form the evaluator does not know or a context name not given.
evaluate() {
  python3 - "$@" <<'PY'
import re
import sys

expr = sys.argv[1].strip()
if expr.startswith("${{") and expr.endswith("}}"):
    expr = expr[3:-2]
ctx = {}
for arg in sys.argv[2:]:
    name, _, value = arg.partition("=")
    ctx[name] = {"true": True, "false": False}.get(value, value)

token_re = re.compile(
    r"\s*(?:(?P<op>&&|\|\||==|!=|!|\(|\))|'(?P<str>[^']*)'"
    r"|(?P<call>always\(\))|(?P<name>[A-Za-z_][A-Za-z0-9_.-]*))"
)
tokens = []
pos = 0
while pos < len(expr):
    if expr[pos:].strip() == "":
        break
    m = token_re.match(expr, pos)
    if not m:
        sys.exit(f"unknown expression form at: {expr[pos:]!r}")
    pos = m.end()
    if m.group("op"):
        tokens.append(("op", m.group("op")))
    elif m.group("str") is not None:
        tokens.append(("val", m.group("str")))
    elif m.group("call"):
        tokens.append(("val", True))
    else:
        name = m.group("name")
        if name in ("true", "false"):
            tokens.append(("val", name == "true"))
        elif name in ctx:
            tokens.append(("val", ctx[name]))
        else:
            sys.exit(f"context name {name!r} is not set by the case")
tokens.append(("end", None))
i = 0


def peek():
    return tokens[i]


def take(kind, value=None):
    global i
    tok = tokens[i]
    if tok[0] != kind or (value is not None and tok[1] != value):
        sys.exit(f"unexpected token {tok!r}")
    i += 1
    return tok


def parse_or():
    left = parse_and()
    while peek() == ("op", "||"):
        take("op")
        right = parse_and()
        left = left or right
    return left


def parse_and():
    left = parse_eq()
    while peek() == ("op", "&&"):
        take("op")
        right = parse_eq()
        left = left and right
    return left


def parse_eq():
    left = parse_unary()
    if peek() in (("op", "=="), ("op", "!=")):
        op = take("op")[1]
        right = parse_unary()
        return (left == right) if op == "==" else (left != right)
    return left


def parse_unary():
    if peek() == ("op", "!"):
        take("op")
        return not parse_unary()
    return parse_primary()


def parse_primary():
    if peek() == ("op", "("):
        take("op")
        value = parse_or()
        take("op", ")")
        return value
    return take("val")[1]


result = parse_or()
take("end")
print("true" if result else "false")
PY
}

# expect <label> <want> <expression> <name=value>... — records whether the
# expression evaluates to <want>; an evaluation error is a failure.
# Returns non-zero on a failure so check_workflow can stop at the first one.
expect() {
  local label="$1" want="$2" expr="$3" got
  shift 3
  if ! got="$(evaluate "$expr" "$@" 2>&1)"; then
    echo "${label}: ${got}"
    return 1
  fi
  if [ "$got" != "$want" ]; then
    echo "${label}: evaluated ${got}, want ${want}"
    return 1
  fi
}

# check_workflow <workflow> — prints the first problem found and fails, or
# succeeds silently.
check_workflow() {
  local wf="$1" needs gate_if
  if [ "$(yq -r '.jobs | has("codeql")' "$wf")" != false ]; then
    echo "the workflow still has a codeql job"
    return 1
  fi

  if [ "$(yq -r '.on.workflow_call.inputs | has("run-codeql")' "$wf")" != false ]; then
    echo "the workflow still declares a run-codeql input"
    return 1
  fi

  needs="$(yq -o=json '.jobs.evidence.needs' "$wf" | jq -c .)"
  if [ "$needs" != '["trivy","semgrep"]' ]; then
    echo "the evidence job's needs is ${needs}, not [\"trivy\",\"semgrep\"]"
    return 1
  fi

  gate_if="$(yq -r '.jobs.evidence.if' "$wf")"
  if grep -qF 'run-codeql' <<<"$gate_if"; then
    echo "the evidence job's if reads run-codeql"
    return 1
  fi

  # The gate passes when both scanners succeeded.
  expect "gate, trivy and semgrep success" true "$gate_if" \
    needs.trivy.result=success needs.semgrep.result=success || return 1

  # A scanner that failed, was cancelled or was skipped fails the gate, so
  # the gate never accepts a skipped scanner.
  local r
  for r in failure cancelled skipped; do
    expect "gate, trivy ${r}" false "$gate_if" \
      needs.trivy.result="$r" needs.semgrep.result=success || return 1
    expect "gate, semgrep ${r}" false "$gate_if" \
      needs.trivy.result=success needs.semgrep.result="$r" || return 1
  done
}

# The real workflow must pass.
if msg="$(check_workflow "$workflow")"; then
  pass_case "ci-security-gate"
else
  fail_case "ci-security-gate" "$msg"
fi

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

# expect_broken <name> <workflow-copy> — the copy must fail the checks.
expect_broken() {
  if msg="$(check_workflow "$2")"; then
    fail_case "$1" "a broken workflow passed the checks"
  else
    pass_case "$1 (${msg})"
  fi
}

# A gate that accepts a skipped semgrep scanner.
skip_gate="\${{ always() && needs.trivy.result == 'success' &&"
skip_gate+=" (needs.semgrep.result == 'success' ||"
skip_gate+=" needs.semgrep.result == 'skipped') }}"
EXPR="$skip_gate" yq '.jobs.evidence.if = strenv(EXPR)' "$workflow" \
  >"${tmp}/skip-always.yml"
expect_broken "detects-a-gate-accepting-a-skipped-scanner" "${tmp}/skip-always.yml"

# A gate reading a further input, as the codeql branch once did.
further="\${{ always() && needs.trivy.result == 'success' &&"
further+=" needs.semgrep.result == 'success' && inputs.run-codeql }}"
EXPR="$further" yq '.jobs.evidence.if = strenv(EXPR)' "$workflow" \
  >"${tmp}/further-input.yml"
expect_broken "detects-a-gate-reading-a-further-input" "${tmp}/further-input.yml"

# A codeql job left in place beside the gate.
yq '.jobs.codeql = {"runs-on": "ubuntu-24.04", "steps": [{"run": "true"}]}' \
  "$workflow" >"${tmp}/codeql-job.yml"
expect_broken "detects-a-codeql-job-left-in-place" "${tmp}/codeql-job.yml"

# A run-codeql input declared beside the other inputs.
yq '.on.workflow_call.inputs."run-codeql" = {"type": "boolean", "default": true}' \
  "$workflow" >"${tmp}/codeql-input.yml"
expect_broken "detects-a-run-codeql-input-declared" "${tmp}/codeql-input.yml"

printf '\n%d passed, %d failed\n' "$pass" "$fail"
[ "$fail" -eq 0 ]
