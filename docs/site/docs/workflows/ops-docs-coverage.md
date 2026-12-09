# ops-docs-coverage

The daily docs-site coverage check (epic
[vergil-project/.github#1668](https://github.com/vergil-project/.github/issues/1668),
spec §4.3, issue
[vergil-actions#1454](https://github.com/vergil-project/vergil-actions/issues/1454)).
A caller's `ops.yml` calls this workflow on a schedule, as a job named
`docs-coverage`. It runs `vrg-docs-nav-check --coverage <org>` as the org
automation App. The check lists the org's non-archived repositories, reads
each one's `docs/site/mkdocs.yml` on `develop`, and fails on any coverage
finding.

The job writes nothing. Its token is read-only, and its only effect is its
exit status, which the report job then reports to the org's operations queue.

## Inputs

| Input | Type | Required | Default | Description |
| ------- | ------ | ---------- | --------- | ------------- |
| `container-prefix` | string | no | `""` | Container image name prefix (`prod` or `dev`). Empty resolves it with `vrg-container-prefix` (the repo's `[container].prefix`, `prod` when unset); see [Container image prefix](index.md#container-image-prefix). |

## Secrets

| Secret | Required | Description |
| ------ | -------- | ----------- |
| `APP_CLIENT_ID` | yes | Client ID of the org's automation GitHub App (`<org>-automation`) |
| `APP_PRIVATE_KEY` | yes | Private key of the org's automation GitHub App |

Both live in the calling repository's `automation` environment, which the
jobs declare (see
[The `automation` environment](https://github.com/vergil-project/vergil-actions/blob/develop/.github/workflows/README.md#the-automation-environment)).

## Variables

| Variable | Required | Description |
| -------- | -------- | ----------- |
| `VRG_TRUSTED_AUTHORS` | yes | Org-level Actions variable holding the trusted-authors configuration, published with `vrg-trusted-authors publish` (see [VRG_TRUSTED_AUTHORS](../configuration.md#vrg_trusted_authors)). The job passes it to the check's environment as `VRG_TRUSTED_AUTHORS` |
| `VRG_AUTOMATION_APP` | yes | Org-level Actions variable holding the automation App's slug. The verify step checks that the token was minted by that App, and fails when the variable is empty |

## Jobs and check names

| Job | Check name | Description |
| ----- | ------------ | ------------- |
| `docs-coverage` | `<caller> / docs-coverage` | Runs `vrg-docs-nav-check --coverage` for the calling org as the automation App |
| `report` | `<caller> / report` | Reports the `docs-coverage` job's result to the ops issue, under the stable name `docs-coverage` |

The `report` job runs only after `docs-coverage` and always runs, so it
sees a failure or a cancel. It reports as `docs-coverage`, the stable name
the ops issue records, whatever the caller names its own job.

## Behavior

The `docs-coverage` job runs in `ghcr.io/vergil-project/<prefix>-base:latest`:

1. Mints an App token scoped to the whole org installation (the job's
   `owner` is the calling repository's owner, with no `repositories` input),
   read-only.
2. Checks out the calling repository and installs vergil-tooling.
3. Verifies the token. The verify step runs `vrg-whoami --mode` with the
   token and `VRG_AUTOMATION_APP`, and fails unless it prints `automation`.
   This happens before the check runs.
4. Runs `vrg-docs-nav-check --coverage "$ORG"` with the App token as
   `GH_TOKEN` and `VRG_TRUSTED_AUTHORS` from the org variable. The check runs
   in the job's `automation` environment, and nothing in the job continues
   past a failure.

The exit codes are a contract:

| Exit | Meaning | Job result |
| ---- | ------- | ---------- |
| `0` | No findings: the lists miss no repository or docs site of the org | Pass |
| `1` | At least one finding | Fail |
| `2` | An internal error: the check could not run or read the org | Fail |

Both `1` and `2` fail the job. The check never runs report-only: a finding
turns the run red, and the report job then reports it.

### Reporting

The `report` job reports the `docs-coverage` result through the
`ops-report` action. Its `results` input is `needs.docs-coverage.result`.
On a failure or a cancel, `ops-report` opens or comments on the org's ops
issue; on the first green run after one, it records that. The
`docs-coverage` job itself reports nothing, so the one place a failure
reaches the ops queue is the `report` job.

### Token permissions

| Requested App permission | Why |
| ------------------------ | --- |
| `contents: read` | Read each repository's `docs/site/mkdocs.yml` on `develop` |
| `metadata: read` | The org's repository list, which the check starts from. Always included, stated so the token's whole permission set is explicit |

### Concurrency and timeout

The `docs-coverage` job runs in the per-repository concurrency group
`${{ github.repository }}/docs-coverage`, with `cancel-in-progress: false`,
so a scheduled run and a dispatch never overlap. It is capped at 30 minutes.
The `report` job has no concurrency group, since GitHub keeps one pending
run per group and cancels the older, which would drop a report.

## Permissions

| Scope | Level | Reason |
| ----- | ----- | ------ |
| `contents` | `read` | Checkout. Every API call uses the App token, not `GITHUB_TOKEN` |

## Usage

The jobs in a repository's `ops.yml`. A caller in vergil-project passes
`secrets: inherit`, which carries the App keys from its `automation`
environment:

```yaml
jobs:
  docs-coverage:
    uses: vergil-project/vergil-actions/.github/workflows/ops-docs-coverage.yml@v2.1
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
