#!/usr/bin/env bash
#
# Resolve a reusable workflow's container image prefix (vergil-project/
# vergil-actions#1540). The reusable workflows' `container:` lines and the
# matrix actions take the prefix from here, not from a silent `prod` default.
#
# The explicit override (OVERRIDE, the caller's `container-prefix`) wins when
# it is set, and must be `prod` or `dev`. Otherwise `vrg-container-prefix`
# (vergil-tooling, already on PATH by the setup/vergil action) prints the
# repo's `[container].prefix`, or `prod` when the repo sets none. A failing
# command, empty output, or a value that is neither `prod` nor `dev` fails
# loudly, naming the command, and writes no output.
#
# The logic lives here (not inline in action.yml) so it is unit-testable
# (actions/shared/setup/container-prefix/tests/resolve.test.sh stubs
# vrg-container-prefix on PATH).
#
# Inputs (env): OVERRIDE (optional).
# Output ($GITHUB_OUTPUT): prefix.
set -euo pipefail

error() {
  echo "::error::shared/setup/container-prefix: $*" >&2
  exit 1
}

valid_prefix() {
  case "$1" in
    prod | dev) return 0 ;;
    *) return 1 ;;
  esac
}

if [ -n "${OVERRIDE:-}" ]; then
  if ! valid_prefix "$OVERRIDE"; then
    error "the caller's container-prefix '${OVERRIDE}' is not prod or dev"
  fi
  prefix="$OVERRIDE"
  echo "Container prefix: ${prefix} (the caller's explicit container-prefix)"
else
  stderr_file="$(mktemp)"
  rc=0
  printed="$(vrg-container-prefix 2>"$stderr_file")" || rc=$?
  err="$(cat "$stderr_file")"
  rm -f "$stderr_file"
  if [ "$rc" -ne 0 ]; then
    error "vrg-container-prefix failed (exit ${rc}); it prints the repo's container prefix and must succeed. stderr: ${err//$'\n'/ }"
  fi
  if [ -z "$printed" ]; then
    error "vrg-container-prefix printed nothing (exit 0); expected prod or dev"
  fi
  if ! valid_prefix "$printed"; then
    error "vrg-container-prefix printed '${printed}', not prod or dev"
  fi
  prefix="$printed"
  echo "Container prefix: ${prefix} (from vrg-container-prefix)"
fi

echo "prefix=${prefix}" >>"$GITHUB_OUTPUT"
