# cd-docs

Post-merge documentation deployment. The `docs` job runs a strict MkDocs build
to a temporary directory and the docs navigation check (`vrg-docs-nav-check`)
on that build before `Deploy docs` publishes anything, so a failing site is not
published once the org enforces the check. The `report` job then reports the
run to the org's operations queue as `docs-deploy-develop` (epic
[vergil-project/.github#1494](https://github.com/vergil-project/.github/issues/1494)).

## Inputs

| Input | Type | Required | Default | Description |
| ------- | ------ | ---------- | --------- | ------------- |
| `pre-deploy-command` | string | no | `""` | Shell command run before the docs are staged and deployed. It is evaluated with `eval`; when empty, the step is skipped |
| `mkdocs-config` | string | no | `docs/site/mkdocs.yml` | Path to the MkDocs configuration file |
| `container-prefix` | string | no | `""` | Container image name prefix (`prod` or `dev`), used for the `<prefix>-base` image of both jobs. Empty resolves it with `vrg-container-prefix` (the repo's `[container].prefix`, `prod` when unset); see [Container image prefix](index.md#container-image-prefix). |
| `report` | boolean | no | `true` | Report the run as `docs-deploy-develop` through the `report` job. `cd-docs-refresh.yml` passes `false`, since it reports its run under its own job name |

## Secrets

| Secret | Required | Description |
| ------ | -------- | ----------- |
| `APP_CLIENT_ID` | no | Client ID of the org's automation App |
| `APP_PRIVATE_KEY` | no | Private key of the org's automation App |

The secrets are declared optional, a release ahead of the reporting job, so
every caller could pass them first. The `docs` job mints its Contents-write App
token from them. A caller that passes neither fails the deploy job's token step,
with no fallback to `GITHUB_TOKEN`. The `report` job passes them to
[`ops/report`](../actions/ops-report.md).

The App keys live only in the caller's `automation` environment, whose branch
policy admits `develop` and `main` (epic
[vergil-project/.github#1384](https://github.com/vergil-project/.github/issues/1384)).
A caller in the same organization passes them with `secrets: inherit`:

```yaml
    secrets: inherit
```

A caller in another organization passes the two keys by name:

```yaml
    secrets:
      APP_CLIENT_ID: ${{ secrets.APP_CLIENT_ID }}
      APP_PRIVATE_KEY: ${{ secrets.APP_PRIVATE_KEY }}
```

## Variables

| Variable | Description |
| -------- | ----------- |
| `VRG_TRUSTED_AUTHORS` | Org-level Actions variable holding the trusted-authors configuration (see [VRG_TRUSTED_AUTHORS](../configuration.md#vrg_trusted_authors)). Passed to the `pre-deploy-command` step, the `Stage documentation sources` step, and the `report` job's `Report docs-deploy-develop` step |
| `VRG_AUTOMATION_APP` | Actions variable, passed to the `report` job's `Report docs-deploy-develop` step |

## Jobs and check names

| Job | Check name | Description |
| ----- | ------------ | ------------- |
| `deploy` (named `docs`) | `<caller> / docs` | Runs in the `automation` environment: stages the docs, runs the strict build and the navigation check, then `Deploy docs` |
| `report` | `<caller> / report` | Always, after `deploy`, when the [conditions below](#report-job) hold: reports the `deploy` result as `docs-deploy-develop` to the org's operations queue through [`ops/report`](../actions/ops-report.md) |

With the standard caller job key `docs`, the deploy check is `docs / docs`.

## Behavior

The `docs` job runs in the `automation` environment, on `ubuntu-24.04` in the
`<prefix>-base` container. It runs these steps in order:

1. **Generate app token.** Mints an App token from `APP_CLIENT_ID` and
   `APP_PRIVATE_KEY`, scoped to the calling repository only, with Contents
   write. A missing secret or a failed mint fails the job.
2. **Checkout code.** Checks out the repository with full history
   (`fetch-depth: 0`) using the App token. The checkout persists that token,
   which the `gh-pages` push in `Deploy docs` uses.
3. **Install vergil-tooling.** Runs `./actions/shared/setup/vergil`.
4. **Run pre-deploy command.** Runs `pre-deploy-command` with `eval`, when it is
   not empty. The step sets `GH_TOKEN` to the workflow's `github.token`, which
   suffices because the org `.github` epic home is public, and passes
   `VRG_TRUSTED_AUTHORS`.
5. **Stage documentation sources.** Runs
   [`shared/docs/stage`](../actions/shared-docs-stage.md) on `mkdocs-config`,
   with `VRG_TRUSTED_AUTHORS`.
6. **Resolve mkdocs command.** Reads `project.primary-language` from
   `vergil.toml` with `/usr/local/bin/python3`. For `python` the command is
   `uv run mkdocs`; otherwise it is `mkdocs`.
7. **Build docs for the navigation check.** Runs a strict build to a temporary
   directory: `$MKDOCS_CMD build --strict -f <mkdocs-config> -d "$RUNNER_TEMP/site"`.
   The site is written outside the checkout, and `Deploy docs` builds its own
   site.
8. **Check docs navigation.** Runs `vrg-docs-nav-check --site-dir "$RUNNER_TEMP/site"`
   on that site, before anything is published. The check's mode comes from the
   released tooling and the org's lists: a finding fails the job only where the
   org enforces the check, and an internal error (exit 2) always fails it. The
   step has no `--report-only` and no `continue-on-error`. Steps stop at a
   failure, so `Deploy docs` does not run after a failed check.
9. **Resolve the App's git identity.** Reads the App's user ID with
   `gh api "/users/<app-slug>[bot]"` and fails unless it is numeric. The
   deploy commit is then authored as `<app-slug>[bot]`, with the address
   `<id>+<app-slug>[bot]@users.noreply.github.com`.
10. **Deploy docs.** Runs [`cd/docs/deploy`](../actions/cd-docs-deploy.md) with
    `vrg-version show --major-minor` as the version command, `mkdocs-config`,
    and the App identity from step 9. The step sets `NO_MKDOCS_2_WARNING=1`.

The `cd-docs` concurrency group runs without cancelling, so a deploy queues
behind one already running.

### Report job

The `report` job runs `needs: deploy` with `always()`, and only when all of
these hold:

- the `report` input is `true`;
- the ref is not `refs/heads/main`;
- the head commit is not a release merge back into `develop`. That is a commit
  whose message starts with `Merge pull request #` and contains
  `from <owner>/release/`.

It runs in the `automation` environment with `contents: read`, checks out the
repository without persisted credentials, and runs
[`ops/report`](../actions/ops-report.md) with `job: docs-deploy-develop` and
`results` set to the `deploy` job's result. The action mints its own
issues-only App token only on `refs/heads/develop`, so the job's `GITHUB_TOKEN`
stays read-only. The `report` job has no concurrency group, because GitHub keeps
one pending run per group and cancels the older, which would drop a report.

### Interpreter source

The `docs` job sets `UV_PYTHON_PREFERENCE: only-system` in its job `env`. Every
uv command in the job, including the pre-deploy command and `uv run mkdocs`,
therefore uses the image's Python and not one uv downloads because a repository
sets `python-preference = "only-managed"`. If the image cannot satisfy the
repository's `requires-python`, uv fails. There is no fallback. Only the source
is pinned: the job resolves no Python version, so `UV_PYTHON` stays unset. The
pin was added in issue 1002. The `report` job does not set this variable.

### MkDocs 2.0 banner

The `Build docs for the navigation check` and `Deploy docs` steps set
`NO_MKDOCS_2_WARNING=1`. mkdocs-material 9.7.x prints a
[MkDocs 2.0 warning banner](https://squidfunk.github.io/mkdocs-material/blog/2026/02/18/mkdocs-2.0/)
on every build without it. A caller's `env` does not reach a reusable workflow,
so the workflow sets the variable itself. The variable only hides the banner.
Consumers still pin `mkdocs<2` in their own docs dependencies.

## Permissions

| Scope | Level | Reason |
| ----- | ----- | ------ |
| `contents` | `read` | Workflow level, and the `report` job. Checkout. The `docs` job pushes the built site to the `gh-pages` branch with the App token, not `GITHUB_TOKEN` |

The workflow requests only `contents: read`, so the caller grants that scope.

## Usage

```yaml
jobs:
  docs:
    uses: vergil-project/vergil-actions/.github/workflows/cd-docs.yml@v2.1
    permissions:
      contents: read
    secrets: inherit
```

A caller in another organization passes the two keys by name, as
[Secrets](#secrets) shows.
