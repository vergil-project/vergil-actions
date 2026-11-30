#!/usr/bin/env bash
# bare-apt.test.sh — tests for scripts/bin/check-bare-apt, the check that every
# apt-get call in CI runs with the fail-fast options and that a containerised
# release job runs no apt at all (vergil-project/vergil-actions#1488, epic
# vergil-project/.github#1934).
#
# Each case builds a scratch git repo with chosen files, runs the check on it
# and asserts the exit status and the text its errors name. Run from anywhere;
# needs yq (mikefarah v4).
#
# Usage: bash scripts/tests/bare-apt.test.sh
set -u

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CHECK="$SCRIPT_DIR/../bin/check-bare-apt"

TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT

pass=0
fail=0
# Extra arguments for run_case's check run (the test-only allow-list file).
EXTRA_ARGS=()

# The five fail-fast options, with the reference values cd-release.yml uses.
ALL_OPTS="-o Acquire::Retries=3 -o Acquire::Retries::Delay=false -o Acquire::http::Timeout=20 -o Acquire::https::Timeout=20 -o DPkg::Lock::Timeout=60"

# An apt_opts array holding the five options, and the two calls that expand
# it. The file this worktree starts from has no such array, so this copy is
# written to the same shape.
CD_APT="$(cat <<'EOF'
apt_opts=(
  -o Acquire::Retries=3
  -o Acquire::Retries::Delay=false
  -o Acquire::http::Timeout=20
  -o Acquire::https::Timeout=20
  -o DPkg::Lock::Timeout=60
)
sudo apt-get update "${apt_opts[@]}"
sudo apt-get install -y "${apt_opts[@]}" x
EOF
)"
CD_APT_NO_LOCK="$(sed '/DPkg::Lock/d' <<<"$CD_APT")"

# new_repo <name> — an empty scratch git repo. Prints its path.
new_repo() {
	local repo="$TMP/$1"
	mkdir -p "$repo"
	git -C "$repo" init --quiet
	# The built-in allow-list names this file, so every repo tracks it (an
	# allow-list entry naming no tracked file is stale).
	put "$repo" actions/shared/setup/system-packages/install.sh '#!/usr/bin/env bash
true'
	printf '%s\n' "$repo"
}

# put <repo> <path> <content> — write <content> to <path> and stage it.
put() {
	mkdir -p "$(dirname "$1/$2")"
	printf '%s\n' "$3" >"$1/$2"
	git -C "$1" add -- "$2"
}

# wf <repo> <path> <job> <container image or ""> <run text> — a staged
# workflow at <path> whose one job <job> runs <run text> in a run: block.
wf() {
	local img="" body
	if [[ -n "$4" ]]; then
		img="    container: $4
"
	fi
	local ind="          "
	body="$ind${5//$'\n'/$'\n'$ind}"
	put "$1" "$2" "name: test
on: push
jobs:
  $3:
    runs-on: ubuntu-24.04
${img}    steps:
      - name: step
        run: |
$body"
}

# result <name> <ok> <detail> — record one case.
result() {
	if [[ "$2" -eq 1 ]]; then
		pass=$((pass + 1))
		echo "PASS: $1"
	else
		fail=$((fail + 1))
		echo "FAIL: $1"
		printf '%s\n' "$3"
	fi
}

# run_case <name> <expected status> <repo> [text...] — run the check on <repo>
# and assert its exit status, then that each [text] appears in its output.
run_case() {
	local name="$1" expect="$2" repo="$3" out rc s ok=1
	shift 3
	out="$(bash "$CHECK" ${EXTRA_ARGS[@]+"${EXTRA_ARGS[@]}"} "$repo" 2>&1)"
	rc=$?
	[[ "$rc" -eq "$expect" ]] || ok=0
	for s in "$@"; do
		grep -qF -- "$s" <<<"$out" || ok=0
	done
	result "$name (exit $rc, expected $expect)" "$ok" "$out"
}

repo=$(new_repo bare-get)
wf "$repo" .github/workflows/ci.yml build "" "sudo apt-get install -y x"
run_case "bare_apt_get_fails" 1 "$repo" \
	".github/workflows/ci.yml:" "apt-get without Acquire::Retries"

repo=$(new_repo all-literal)
wf "$repo" .github/workflows/ci.yml build "" "sudo apt-get install -y $ALL_OPTS x"
run_case "all_options_literal_pass" 0 "$repo"

repo=$(new_repo array-all)
wf "$repo" .github/workflows/ci.yml build "" "$CD_APT"
run_case "array_with_all_options_passes" 0 "$repo"

repo=$(new_repo array-no-lock)
wf "$repo" .github/workflows/ci.yml build "" "$CD_APT_NO_LOCK"
run_case "array_missing_option_fails" 1 "$repo" \
	"apt-get without DPkg::Lock::Timeout"

repo=$(new_repo var-elsewhere)
put "$repo" .github/workflows/ci.yml "$(cat <<'EOF'
name: test
on: push
jobs:
  build:
    runs-on: ubuntu-24.04
    steps:
      - name: options
        run: apt_opts=(-o Acquire::Retries=3 -o Acquire::Retries::Delay=false -o Acquire::http::Timeout=20 -o Acquire::https::Timeout=20 -o DPkg::Lock::Timeout=60)
      - name: install
        run: sudo apt-get install -y "${other[@]}" x
EOF
)"
run_case "variable_defined_elsewhere_fails" 1 "$repo" \
	".github/workflows/ci.yml:" "apt-get without Acquire::Retries"

repo=$(new_repo container-job)
wf "$repo" .github/workflows/ci.yml build "ghcr.io/vergil-project/prod-base:latest" "sudo apt-get install -y x"
run_case "container_job_passes" 0 "$repo"

repo=$(new_repo composite)
put "$repo" actions/x/action.yml 'name: x
description: x
runs:
  using: composite
  steps:
    - shell: bash
      run: sudo apt-get install -y x'
run_case "composite_action_fails" 1 "$repo" \
	"actions/x/action.yml:7: apt-get without Acquire::Retries"

repo=$(new_repo action-script)
put "$repo" actions/x/run.sh '#!/usr/bin/env bash
sudo apt-get install -y x'
run_case "action_script_fails" 1 "$repo" "actions/x/run.sh:2: apt-get without"

repo=$(new_repo tests-dir)
put "$repo" actions/x/tests/x.test.sh '#!/usr/bin/env bash
sudo apt-get install -y x'
run_case "tests_dir_skipped" 0 "$repo"

repo=$(new_repo plain-apt)
put "$repo" actions/x/run.sh '#!/usr/bin/env bash
apt install x'
run_case "plain_apt_fails" 1 "$repo" "actions/x/run.sh:2: plain apt; use apt-get"

repo=$(new_repo release-any)
wf "$repo" .github/workflows/publish-index.yml build-index "ghcr.io/vergil-project/prod-base:latest" "sudo apt-get install -y $ALL_OPTS x"
run_case "release_job_any_apt_fails" 1 "$repo" \
	".github/workflows/publish-index.yml:" "apt in a containerised release job" "(job build-index"

repo=$(new_repo release-local)
put "$repo" .github/workflows/publish-index.yml 'name: test
on: push
jobs:
  build-index:
    runs-on: ubuntu-24.04
    container: ghcr.io/vergil-project/prod-base:latest
    steps:
      - uses: ./actions/x'
put "$repo" actions/x/action.yml "name: x
description: x
runs:
  using: composite
  steps:
    - shell: bash
      run: sudo apt-get install -y $ALL_OPTS x"
run_case "release_job_local_action_apt_fails" 1 "$repo" \
	"actions/x/action.yml:7: apt in a containerised release job" \
	"(job build-index of .github/workflows/publish-index.yml" "through actions/x)"

repo=$(new_repo release-nested)
put "$repo" .github/workflows/publish-index.yml 'name: test
on: push
jobs:
  build-index:
    runs-on: ubuntu-24.04
    container: ghcr.io/vergil-project/prod-base:latest
    steps:
      - uses: ./actions/x'
put "$repo" actions/x/action.yml 'name: x
description: x
runs:
  using: composite
  steps:
    - uses: ./actions/y'
put "$repo" actions/y/action.yml "$(cat <<'EOF'
name: y
description: y
runs:
  using: composite
  steps:
    - shell: bash
      run: bash "$GITHUB_ACTION_PATH/run.sh"
EOF
)"
put "$repo" actions/y/run.sh "#!/usr/bin/env bash
sudo apt-get install -y $ALL_OPTS x"
run_case "release_job_nested_action_script_fails" 1 "$repo" \
	"actions/y/run.sh:2: apt in a containerised release job" "(job build-index"

repo=$(new_repo release-allow)
put "$repo" .github/workflows/cd-release.yml 'name: test
on: push
jobs:
  package-sign:
    runs-on: ubuntu-24.04
    container: ghcr.io/vergil-project/prod-base:latest
    steps:
      - uses: ./actions/shared/setup/system-packages'
put "$repo" actions/shared/setup/system-packages/action.yml "$(cat <<'EOF'
name: system-packages
description: x
runs:
  using: composite
  steps:
    - shell: bash
      run: bash "$GITHUB_ACTION_PATH/install.sh"
EOF
)"
put "$repo" actions/shared/setup/system-packages/install.sh '#!/usr/bin/env bash
vrg-container-system-packages --install-script'
run_case "release_job_allow_listed_action_fails" 1 "$repo" \
	"actions/shared/setup/system-packages/install.sh:1: apt in a containerised release job" \
	"(job package-sign of .github/workflows/cd-release.yml"

repo=$(new_repo reverted)
wf "$repo" .github/workflows/publish-index.yml build-index "" "sudo apt-get install -y $ALL_OPTS x"
run_case "reverted_release_job_passes" 0 "$repo"

repo=$(new_repo reverted-no-lock)
wf "$repo" .github/workflows/publish-index.yml build-index "" "sudo apt-get install -y ${ALL_OPTS% -o DPkg::Lock::Timeout=60} x"
run_case "reverted_release_job_no_lock_fails" 1 "$repo" "apt-get without DPkg::Lock::Timeout"

repo=$(new_repo comment)
wf "$repo" .github/workflows/ci.yml build "" "# apt-get update"
run_case "comment_passes" 0 "$repo"

repo=$(new_repo echo-text)
wf "$repo" .github/workflows/ci.yml build "" 'echo "run apt-get later"'
run_case "echo_text_passes" 0 "$repo"

repo=$(new_repo continuation)
wf "$repo" .github/workflows/ci.yml build "" 'sudo apt-get install -y \
  -o Acquire::Retries=3 \
  -o Acquire::Retries::Delay=false \
  -o Acquire::http::Timeout=20 \
  -o Acquire::https::Timeout=20 \
  -o DPkg::Lock::Timeout=60 \
  x'
run_case "continuation_options_pass" 0 "$repo"

repo=$(new_repo and-and)
wf "$repo" .github/workflows/ci.yml build "" "true && apt-get update"
run_case "after_andand_fails" 1 "$repo" "apt-get without Acquire::Retries"

repo=$(new_repo env-prefix)
put "$repo" actions/x/run.sh '#!/usr/bin/env bash
env DEBIAN_FRONTEND=noninteractive apt-get update'
run_case "env_prefix_fails" 1 "$repo" "actions/x/run.sh:2: apt-get without Acquire::Retries"

repo=$(new_repo substitution)
put "$repo" actions/x/run.sh "$(cat <<'EOF'
#!/usr/bin/env bash
echo "$(apt-get update)"
EOF
)"
run_case "substitution_in_quotes_fails" 1 "$repo" "actions/x/run.sh:2: apt-get without Acquire::Retries"

repo=$(new_repo allow-listed)
put "$repo" actions/shared/setup/system-packages/install.sh '#!/usr/bin/env bash
sudo apt-get install -y x'
run_case "allow_listed_passes" 0 "$repo"

repo=$(new_repo stale)
put "$repo" actions/x/run.sh '#!/usr/bin/env bash
true'
printf '%s\n' "gone/run.sh|a path that is no longer tracked" >"$TMP/stale-allow.txt"
EXTRA_ARGS=(--allow-list-file "$TMP/stale-allow.txt")
run_case "stale_allow_entry_fails" 1 "$repo" "gone/run.sh: stale allow-list entry"
EXTRA_ARGS=()

repo=$(new_repo env-allow)
put "$repo" actions/shared/setup/system-packages/install.sh '#!/usr/bin/env bash
true'
out="$(ALLOWED_GENERATED_APT='gone/run.sh|a stale entry in the environment' bash "$CHECK" "$repo" 2>&1)"
rc=$?
ok=1
[[ "$rc" -eq 0 ]] || ok=0
result "env_does_not_replace_allow_list (exit $rc, expected 0)" "$ok" "$out"

repo=$(new_repo release-renamed)
put "$repo" .github/workflows/publish-index.yml 'name: test
on: push
jobs:
  index:
    runs-on: ubuntu-24.04
    container: ghcr.io/vergil-project/prod-base:latest
    steps:
      - run: sudo apt-get install -y '"$ALL_OPTS"' x'
run_case "release_job_renamed_fails" 1 "$repo" \
	".github/workflows/publish-index.yml: release job not found: build-index"

repo=$(new_repo empty)
out="$(bash "$CHECK" 2>&1)"
rc=$?
ok=0
[[ "$rc" -eq 2 && "$out" == usage:* ]] && ok=1
result "no argument prints usage and exits 2 (exit $rc)" "$ok" "$out"

echo "bare-apt: $pass passed, $fail failed"
[[ "$fail" -eq 0 ]]
