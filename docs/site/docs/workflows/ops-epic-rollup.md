# ops-epic-rollup

Event-driven epic rollup. When an issue closes, it runs
`vrg-epic-rollup`, which closes the issue's parent epic once every task in
that epic is closed.

The rollup is a no-op unless the closed issue is a managed task whose parent
is a finite epic (an `epic`-labelled issue that is not a standing `ad-hoc`
epic), so the caller can run it on every issue close. Epics usually live in a
different repository (the org's `.github`), which is why the workflow uses a
GitHub App token rather than `GITHUB_TOKEN`.

A burst of issue closes runs one rollup per parent epic at a time, not one per
close: see [Coalescing](#coalescing).

[`ops-epic-sweep`](ops-epic-sweep.md) is the scheduled safety net for any
close this workflow misses.

## Inputs

| Input | Type | Required | Default | Description |
| ------- | ------ | ---------- | --------- | ------------- |
| `container-prefix` | string | no | `""` | Container image name prefix (`prod` or `dev`). Empty resolves it with `vrg-container-prefix` (the repo's `[container].prefix`, `prod` when unset); see [Container image prefix](index.md#container-image-prefix). |
| `epic-repo` | string | no | `.github` | Repository in the caller's org that holds the epics. The App token is scoped to it so the rollup can close the parent epic there |

## Secrets

| Secret | Required | Description |
| ------ | -------- | ----------- |
| `APP_CLIENT_ID` | yes | Client ID of the org's GitHub App |
| `APP_PRIVATE_KEY` | yes | Private key of the org's GitHub App |

The App must be installed on the calling repository and on `epic-repo`, with
`issues: write`.

Both live in the calling repository's `automation` environment. The
`resolve-epic`, `epic-rollup` and `report` jobs declare
`environment: automation` and read them.

## Variables

| Variable | Required | Description |
| -------- | -------- | ----------- |
| `VRG_TRUSTED_AUTHORS` | yes | Org-level Actions variable holding the trusted-authors configuration, published with `vrg-trusted-authors publish` (see [VRG_TRUSTED_AUTHORS](../configuration.md#vrg_trusted_authors)). Passed to the `vrg-epic-parent` and `vrg-epic-rollup` steps and to the `report` job's `ops/report` step, which stop when it is missing or invalid |

## Jobs and check names

| Job | Check name | Description |
| ----- | ------------ | ------------- |
| `resolve-epic` | `<caller> / resolve-epic` | Finds the closed task's parent epic with `vrg-epic-parent`, for `epic-rollup`'s concurrency group |
| `epic-rollup` | `<caller> / epic-rollup` | Runs `vrg-epic-rollup` for the closed issue. Skipped when the task has no parent epic |
| `report` | `<caller> / report` | Always, after `resolve-epic` and `epic-rollup`: reports their results as `epic-rollup` to the org's operations queue through [`ops/report`](../actions/ops-report.md) |

## Behavior

The `resolve-epic` job runs in `ghcr.io/vergil-project/<prefix>-base:latest`:

1. Mints an App token scoped to the calling repository and `epic-repo`,
   requesting only `issues: read`.
2. Checks out the repository and installs vergil-tooling.
3. Runs `vrg-whoami --mode` with the App token and `VRG_AUTOMATION_APP`, and
   fails unless it prints `automation`.
4. Runs `vrg-epic-parent --json "<owner>/<repo>#<issue number>"` with the App
   token as `GH_TOKEN`, and writes the parent epic (`owner/repo#N`, empty when
   the task has none) as its `epic` output. The step fails when the command
   fails or prints no `epic` field, so a failed lookup never skips a rollup
   silently.

The `epic-rollup` job needs `resolve-epic` and runs only when its `epic` output
is set. It runs in the same container, and:

1. Marks itself started, as its first step.
2. Mints an App token scoped to the calling repository and `epic-repo`,
   requesting only `issues: write`.
3. Checks out the repository and installs vergil-tooling.
4. Runs `vrg-whoami --mode` with the App token and `VRG_AUTOMATION_APP`, and
   fails unless it prints `automation`: vergil-tooling verifies that the
   token was minted by the App the variable names before any write.
5. Runs `vrg-epic-rollup --task "<owner>/<repo>#<issue number>"` with the
   App token as `GH_TOKEN`.

The issue number comes from `github.event.issue.number`, so the caller must be
triggered by an `issues` event.

## Coalescing

`vrg-epic-rollup` rolls up the whole parent epic, not only the closed task: it
closes the epic once every task in it is closed. So one run per epic covers
every task closed before it starts.

The `epic-rollup` job runs in the concurrency group
`rollup-<owner>/<repo>#<epic number>`, with `cancel-in-progress: false`:

- A rollup already running for the epic runs to completion.
- GitHub keeps one pending run per group. When a second run of the same epic
  waits behind a pending one, GitHub cancels the older pending run before it
  starts. That run is superseded, not dropped: the newer run rolls up the
  whole epic, so every task closed before it is covered.

Groups are per calling repository, so the coalescing is per repository and
epic: two repositories' tasks never share a group, even when their epics have
the same number.

The `report` job has no concurrency group, so no report is ever cancelled. Its
`results` input tells a superseded run apart from a cancelled one: when the
`epic-rollup` job was cancelled and never started (its `started` output is not
`true`), both results are passed as `skipped`. The reporter then reports
nothing for that run, and the newer run reports the epic's rollup. Any other
result is reported as it is: a run that started and was then cancelled is a
cancellation.

Checking the group and this rule is the job of
`actions/ops/report/tests/reporting-jobs.test.sh`.

## Permissions

| Scope | Level | Reason |
| ----- | ----- | ------ |
| `contents` | `read` | Checkout. Issue writes use the App token, not `GITHUB_TOKEN` |

## Usage

A caller in vergil-project passes `secrets: inherit`:

```yaml
name: Epic Rollup

on:
  issues:
    types: [closed]

permissions:
  contents: read

jobs:
  epic-rollup:
    uses: vergil-project/vergil-actions/.github/workflows/ops-epic-rollup.yml@v2.1
    permissions:
      contents: read
    secrets: inherit
```

GitHub's `secrets: inherit` passes secrets only within one organization. A
caller in another org passes the two keys by name instead:

```yaml
    secrets:
      APP_CLIENT_ID: ${{ secrets.APP_CLIENT_ID }}
      APP_PRIVATE_KEY: ${{ secrets.APP_PRIVATE_KEY }}
```

## This repository's caller: epic-rollup

`.github/workflows/epic-rollup.yml` in this repository is the vergil-project
caller above: it runs on `issues: closed` and passes the App secrets to
`ops-epic-rollup.yml@v2.1`. It is not a reusable workflow. Each managed
repository carries the same thin caller, and all the logic (token, checkout,
install, run) stays in `ops-epic-rollup`.
