# Repository Configuration

This page documents the GitHub configuration prerequisites that each managed
repository needs before CI workflows and automation work correctly. For action-specific configuration (inputs, outputs, behavior), see the
[Action Reference](actions/index.md).

## Secrets

Each repository requires specific secrets depending on its workflow set.
`APP_CLIENT_ID` and `APP_PRIVATE_KEY` live in each repository's **`automation`
environment** (**Settings > Environments > automation**), and are set per
repository. There is no org-level or repository-level copy of either: a copy
at either level would reach a job on any branch, which the environment exists
to prevent (see [The automation environment](#the-automation-environment)).

| Secret | Where it is set | Required by | Purpose |
| ------ | --------------- | ----------- | ------- |
| `APP_CLIENT_ID` | The repository's `automation` environment | Every repository with an `ops.yml` or `epic-rollup.yml`, and every repository that releases through `cd-release.yml` | Client ID of the org's automation GitHub App (`<org>-automation`) |
| `APP_PRIVATE_KEY` | The repository's `automation` environment | Every repository with an `ops.yml` or `epic-rollup.yml`, and every repository that releases through `cd-release.yml` | Private key of the org's automation GitHub App |

!!! warning "Do not pipe secret values via stdin"
    Always use the `--body` flag when setting secrets with `gh secret set`.
    Piping the value via stdin (`printf '%s' 'VALUE' | gh secret set ...`)
    can corrupt the secret value during encryption, causing "Bad credentials"
    errors at runtime that are difficult to diagnose.

### APP_CLIENT_ID and APP_PRIVATE_KEY

These secrets hold the Client ID and private key of the org's **automation
GitHub App**. Workflows pass them to `actions/create-github-app-token` to mint
a short-lived installation token for work that `GITHUB_TOKEN` cannot do.

Each org has its own automation App, named `<org>-automation`. The App is
**owned by the org** (registered under the org's Developer settings, not a
personal account), and its installation covers **all repositories** in that
org:

| Org | App |
| --- | --- |
| `vergil-project` | `vergil-project-automation` |
| `logical-minds-foundry` | `logical-minds-foundry-automation` |
| `mnemosys-project` | `mnemosys-project-automation` |
| `mq-rest-admin-project` | `mq-rest-admin-project-automation` |

The App is an automation identity, not a per-contributor one. It is separate
from the per-developer agent Apps described in vergil-tooling's
[Identity Architecture](https://vergil-project.github.io/vergil-tooling/latest/guides/identity-architecture/).

**Why a GitHub App?** A reusable workflow's `GITHUB_TOKEN` can carry only the
permissions its caller grants, and the standard `ops.yml` grants just
`contents: read` and `issues: write`. It is also limited to the repository the
run belongs to. The
App token supplies the extra scopes (for example Dependabot alerts or branch
deletion) and the cross-repository reach (the org's `.github` epics, the
org's `packages` index) these workflows need.

**Who uses it.** Every repository with an `ops.yml` needs these secrets, not
only library repositories. So does every caller of `cd-docs.yml` or
`cd-docs-refresh.yml`: the docs deploy pushes `gh-pages` with the App token
on every run, on `main` as well as `develop`, and fails without the
secrets, and the reporting job mints the App token on `develop`. A caller of `publish-index.yml` needs them for
its reporting job on `develop`. These workflows declare the secrets
optional, but a run that does not pass them turns the deploy or the
reporting job red. Pass them as on the other App-key workflows:
`secrets: inherit` from a caller in vergil-project, by name from a caller in
another org (see [The automation environment](#the-automation-environment)
below):

| Workflow | Job or step | Token scope |
| -------- | ----------- | ----------- |
| [`ops-github-config.yml`](workflows/ops-github-config.md) | `branch-sweep`, `github-config`, `dependabot-audit` | Calling repository only |
| [`ops-github-config.yml`](workflows/ops-github-config.md#inactive-workflows) | `inactive-workflows` | Calling repository only, read-only: Administration read, Contents read, Pull requests read and Actions read |
| [`ops-github-config.yml`](workflows/ops-github-config.md#org-inactive-workflows) | `org-inactive-workflows` | Whole org (`<org>/.github` only), read-only: Actions read and Metadata read |
| [`ops-github-config.yml`](workflows/ops-github-config.md#trusted-authors-check) | `trusted-authors-check` (in `<org>/.github` only, skipped elsewhere) | Every repository the App is installed on in the org, read-only |
| [`ops-agent-audit.yml`](workflows/ops-agent-audit.md) | `agent-audit` | Calling repository only |
| [`ops-epic-rollup.yml`](workflows/ops-epic-rollup.md) | `epic-rollup` (from the caller's `epic-rollup.yml`) | Calling repository and the epic repository |
| [`ops-epic-sweep.yml`](workflows/ops-epic-sweep.md) | `epic-sweep` | Every repository the App is installed on in the org |
| [`ops-docs-coverage.yml`](workflows/ops-docs-coverage.md) | `docs-coverage` | Whole org (owner-scoped, no `repositories` input), read-only: Contents read and Metadata read |
| [`ops-upstream-refresh.yml`](workflows/ops-upstream-refresh.md) | `publish` (`vrg-upstream-refresh publish` mints the token itself) | Calling repository only |
| [`cd-docs.yml`](actions/cd-docs-deploy.md) | `docs` (pushes `gh-pages`, also when nested in `cd-docs-refresh.yml`) | Calling repository only, Contents write |
| [`cd-release.yml`](workflows/cd-release.md#secrets) | `release` (pushes the release tags) | Calling repository only, Contents write |
| [`cd-release.yml`](workflows/cd-release-packages.md) | Package-index dispatch | `<org>/packages` only |
| vergil-actions' own `cd.yml` | `release` | vergil-actions only |
| The [`ops/report`](actions/ops-report.md) action | The reporting jobs of `ops-github-config.yml` (`report-branch-sweep`, `report-inactive-workflows` and `report-org-inactive-workflows`), `ops-epic-sweep.yml`, `ops-epic-rollup.yml`, `ops-upstream-refresh.yml`, `cd-docs.yml`, `cd-docs-refresh.yml`, `publish-index.yml` and `ops-docs-coverage.yml` (each `report`) | Calling repository and `<org>/.github`, Issues write only |

**App permissions.** Every org's automation App is configured identically,
and this table is that configuration. Each org's App must hold exactly these
permissions:

| Permission | Access | Needed by |
| ---------- | ------ | --------- |
| Metadata | Read-only | Required by GitHub (always enabled) |
| Administration | Read & write | `github-config`, which runs `vrg-github-repo-config update`: it reads and converges repository settings, branch protection, rulesets (whose bypass actors GitHub returns only to a caller that can edit them), Actions permissions and whether vulnerability alerts are enabled; `inactive-workflows` (the read-only audit) |
| Contents | Read & write | `branch-sweep` (deletes branch refs); `upstream-refresh` (pushes the `automation/upstream-refresh/<run-id>` branch, and deletes an earlier run's branch when it closes that run's PR); `cd-release.yml` pushes the release tags and dispatches the package index to `<org>/packages`; `cd.yml` pushes the release tags; `github-config` pushes the sync branch, and GitHub returns a repository's merge settings only to a token with Contents read and write; `epic-sweep` reads each repository's `vergil.toml`; `docs-coverage` reads each repository's `docs/site/mkdocs.yml`; `agent-audit` moves the `vergil/agent-audit/*` marker refs; `inactive-workflows` (the read-only audit) |
| Pull requests | Read & write | `upstream-refresh` (opens the refresh PR with auto-merge, updates its branch from `develop`, merges it, and closes an earlier run's open one); `github-config` (opens the sync PR, closes an earlier one and turns on auto-merge); `branch-sweep`, `epic-sweep` and `agent-audit` read them; `inactive-workflows` (the read-only audit) |
| Issues | Read & write | `ops-epic-rollup.yml` and `ops-epic-sweep.yml` (close, reopen, relabel and link issues); the `ops/report` action (opens and comments on ops issues, creates the `ops-report` label, links issues under the operations epic); `agent-audit` reads PR timelines and task-issue comments |
| Workflows | Read & write | `cd.yml` (the release tag points at the freeze-internal-refs commit, which changes workflow files: see [local/freeze-internal-refs](actions/local-freeze-internal-refs.md#permissions)); `github-config`, the automatic fleet sync, whose PRs can change files under `.github/workflows/`; `upstream-refresh`, only for the wait's branch update, which merges `develop` into the PR branch and is refused without it whenever `develop` has changed a workflow file (the path fence keeps every refresh patch out of `.github/**`) |
| Actions | Read-only | `github-config`, which runs `vrg-github-repo-config update`: it reads the `automation` environment and its deployment branch policies, which [GitHub serves only with Actions read](https://docs.github.com/en/rest/authentication/permissions-required-for-github-apps#repository-permissions-for-actions) (creating or changing them needs Administration write); `inactive-workflows` (the read-only audit, which lists the repository's workflows) |
| Dependabot alerts | Read-only | `dependabot-audit` (`vrg-dependabot-audit` lists open alerts) |
| Variables | Read-only | `trusted-authors-check`, in the org's `.github` repository only (`vrg-trusted-authors check` lists every repository's Actions variables, for a repository-level copy of `VRG_TRUSTED_AUTHORS` or `VRG_AUTOMATION_APP`) |
| Variables (organization permission) | Read-only | `trusted-authors-check`, in the org's `.github` repository only (`vrg-trusted-authors check` reads the org variables `VRG_TRUSTED_AUTHORS` and `VRG_AUTOMATION_APP`) |

**Why the App holds no Repository security advisories permission.** The App
must not hold Repository security advisories at any access level. No
automation job uses it: the security-records pass that syncs advisory states
in the org's `.github` runs as the human or the user agent, through
`vrg-security-record sync`, and `vrg-epic-audit --close` in the `epic-sweep`
job makes no security-advisory call
([vergil-project/vergil-tooling#4313](https://github.com/vergil-project/vergil-tooling/issues/4313)).

**Why Administration and Workflows are write.** The automatic fleet sync (epic
[vergil-project/.github#1064](https://github.com/vergil-project/.github/issues/1064))
has the nightly `github-config` job converge each repository itself and open
one auto-merging pull request for any managed file that has drifted from its
master copy. The automation identity does only this mechanized work, never
anything an AI agent does (that epic's spec, §3). Converging settings and
rulesets needs Administration write, and a sync PR that touches a workflow
file needs Workflows write. These rights are safe to hold only because every
token is scoped, as [Token scoping](#token-scoping) describes.

**Creation steps:**

1. Go to the org's **Settings > Developer settings > GitHub Apps**, so the
   App is owned by the org.
2. Click **New GitHub App**.
3. Name it `<org>-automation` and set the homepage URL.
4. Under **Permissions > Repository permissions**, grant the permissions listed
   above, and under **Permissions > Organization permissions**, grant
   Variables: Read-only.
5. Disable webhooks (not needed).
6. Create the app and note the **Client ID** from the app's settings page.
7. Under **Private keys**, click **Generate a private key**. Save the downloaded
   `.pem` file.
8. Under **Install App**, install it on the org and choose **All
   repositories**.
9. In each repository that calls the workflows above, set `APP_CLIENT_ID`
   and `APP_PRIVATE_KEY` in its `automation` environment. The environment
   must already exist with its deployment branch policy: run
   `vrg-github-repo-config update --repo <org>/<repo>` first if it does not
   (see [The automation environment](#the-automation-environment)). Then:

    ```bash
    gh secret set APP_CLIENT_ID --repo <org>/<repo> --env automation --body "<client-id>"
    gh secret set APP_PRIVATE_KEY --repo <org>/<repo> --env automation --body "$(cat <path-to-private-key>.pem)"
    ```

    Never set them at org level (`--org`) or as repository secrets (`--repo`
    without `--env`).

10. Set the org-level Actions variable `VRG_AUTOMATION_APP` to the App's
    slug (`<org>-automation`), visible to all repositories. It names the
    automation App. The `github-config` job fails when it is empty, and
    otherwise passes it to vergil-tooling, which checks that the job's token
    was minted by that App before it does any automation work. It is
    written with `VRG_TRUSTED_AUTHORS`, from the `automation_app` of the
    org's `[orgs.<org>]` stanza in the host configuration, never set by hand
    (see [VRG_TRUSTED_AUTHORS](#vrg_trusted_authors) for the order):

    ```bash
    vrg-trusted-authors publish --org <org>
    ```

**Changing a permission later:**

1. On the App's settings page, open **Permissions & events**, change the
   permission and save.
2. Accept the change on the installation: **Org settings > GitHub Apps >
   \<app\> > Configure**, then review and accept the pending permission
   request. GitHub does not apply a new App permission to an installation
   until it is accepted, and until then minted tokens do **not** carry it.
   For Dependabot alerts, the `dependabot-audit` job exits 2 ("could not
   check") on every repository and the ops run fails.

**Key rotation:** Generate a new private key from the app's settings page,
update `APP_PRIVATE_KEY` in the `automation` environment of **every
repository** in that org (step 9's command, once per repository), then revoke
the old key. A repository still holding the old key fails to mint its token
once the old key is revoked. Each org has its own App and key, so rotate per
org.

### The automation environment

Each repository has a GitHub deployment environment named `automation`. Its
deployment branch policy admits only the custom branches `develop` and
`main` (releases run on `main`), with no required reviewers and no wait
timer, since the jobs that use it run unattended. A job running on any other
branch, an agent's feature branch included, cannot use the environment, so it
never sees the App's credentials.

**How it is created.** Do not create it by hand. `vrg-github-repo-config
update` creates the `automation` environment and its branch policy in every
managed repository, `audit` reports drift from it, and the nightly
`github-config` job keeps it converged. The environment must exist with its
policy **before** its secrets are set: a workflow job that names an
environment the repository does not have creates it with no branch policy.

**Who declares it.** Every job in vergil-actions that reads `APP_CLIENT_ID`
or `APP_PRIVATE_KEY` declares `environment: automation`, as must any
repository-local job that mints an automation App token. A calling job cannot
declare an environment, so the caller passes the keys on, and they reach the
called workflow's jobs that declare `environment: automation` by either of
two routes:

- **Within vergil-project**, the caller passes `secrets: inherit`.
  vrg-validate's secrets-inherit check allows it only to the vergil-actions
  workflows that read these keys.
- **Across organizations**, where `secrets: inherit` passes nothing, the
  caller passes `APP_CLIENT_ID` and `APP_PRIVATE_KEY` by name. A call job
  also passes them by name to its own repository's local reusable workflow.

**Checking it.** List a repository's environment secrets with
`gh secret list --repo <org>/<repo> --env automation`: it must list both
`APP_CLIENT_ID` and `APP_PRIVATE_KEY`. `gh secret list --repo <org>/<repo>`
and `gh secret list --org <org>` must list neither.

### Token scoping

GitHub gives a token minted from an App **every** permission the App's
installation holds, unless the token asks for less. Once the App holds
Administration write, an unscoped token would carry it into every job.
So every `actions/create-github-app-token` step in vergil-actions passes
explicit `permission-*` inputs, and each job requests only what it needs:

| Workflow | Job or step | Requested permissions |
| -------- | ----------- | --------------------- |
| `ops-github-config.yml` | `branch-sweep` | `contents: write`, `pull-requests: read` |
| `ops-github-config.yml` | `github-config` (from `develop` only) | `administration: write`, `contents: write`, `pull-requests: write`, `workflows: write`, `actions: read`, `metadata: read` (`update`; [Get a repository](https://docs.github.com/en/rest/repos/repos#get-a-repository) also returns the merge settings only with Contents read and write, and reading an environment and its deployment branch policies needs Actions read) |
| `ops-github-config.yml` | `trusted-authors-check` (in `<org>/.github` only, skipped elsewhere; the org's whole installation, not the calling repository) | `organization-actions-variables: read`, `actions-variables: read`, `metadata: read` |
| `ops-github-config.yml` | `dependabot-audit` | `vulnerability-alerts: read` |
| `ops-github-config.yml` | `inactive-workflows` (read-only; the audit only reads) | `administration: read`, `contents: read`, `pull-requests: read`, `actions: read`, `metadata: read` |
| `ops-github-config.yml` | `org-inactive-workflows` (read-only; it lists repositories and workflows and writes nothing) | `actions: read`, `metadata: read`, owner-scoped to the org (no `repositories` input) |
| `ops-agent-audit.yml` | `agent-audit` (from `develop` only) | `contents: write`, `pull-requests: read`, `issues: read`, `metadata: read` |
| `ops-epic-rollup.yml` | `epic-rollup` | `issues: write` |
| `ops-epic-sweep.yml` | `epic-sweep` | `issues: write`, `pull-requests: read`, `contents: read` |
| `ops-docs-coverage.yml` | `docs-coverage` (owner-scoped to the org, no `repositories` input) | `contents: read`, `metadata: read` |
| `ops-upstream-refresh.yml` | `publish` (minted in-process by `vrg-upstream-refresh`, from `develop` only) | `contents: write`, `pull-requests: write`, `workflows: write`, `metadata: read` |
| `cd-release.yml` | `release`, its "Mint release tag token" step (pushes the release tags) | `contents: write` |
| `cd-release.yml` | Package-index dispatch | `contents: write` |
| `cd.yml` (vergil-actions only) | `release` | `contents: write`, `workflows: write` |

Metadata: Read is always included. Only one job requests Administration
write: `github-config`, which runs `update`. It fails before minting its
token unless the run's ref is `refs/heads/develop`, and checks out
`develop`, so no other branch's code runs with that token. A
repository-local workflow that mints an automation App token follows the
same rule.

**Upstream refresh mints its own token.** `ops-upstream-refresh.yml` has no
`create-github-app-token` step. Its `publish` job passes the App's client
ID and private key to `vrg-upstream-refresh publish` on that one step, and
the tool mints installation tokens itself, limited to the calling
repository and the four permissions above. It renews the token every 30
minutes, revokes each token it replaces, and revokes the last one when it
exits, on success, on failure, and on the SIGINT or SIGTERM that a cancel
sends. The key is held only in `publish`, never in `prepare`, which runs the
repository's hook with a read-only `GITHUB_TOKEN` on a runner of its own
(the key boundary: see
[ops-upstream-refresh](workflows/ops-upstream-refresh.md#the-key-boundary)).
Like `github-config`, both jobs fail unless the run's ref is
`refs/heads/develop`. Only a hard kill skips the last revocation: the
runner lost, the kill at the end of the cancel grace period, or a cancel
signal that does not reach the publish step inside its container. The token
is then left to expire within its hour, in the memory of a runner that
never ran the hook.

A token can only narrow what the installation already holds: a step that
requests a permission the installation lacks, or has not accepted yet, fails
to mint and the job goes red.

Each job in `ops-github-config.yml` also runs in its own per-repository
concurrency group, `<owner>/<repo>/<job>`, which queues and never cancels: a
scheduled run and a dispatch of the same job never overlap. The
`github-config` job runs `gh auth setup-git` with the App token before the
tool runs, so the `git clone` and `git push` the tooling makes authenticate
as the App with that job's scoped token.

## Variables

### VRG_TRUSTED_AUTHORS

The org-level Actions variable `VRG_TRUSTED_AUTHORS`, visible to all
repositories, holds the trusted-authors configuration that vergil-tooling
judges GitHub content against: the `human` and `agents` logins and the
automation App of every Vergil org, as compact JSON. It is derived from the
human's host configuration and published by the human at org setup and
whenever that configuration changes, never edited by hand.

**Publishing it.** On the host, the human runs:

```bash
vrg-trusted-authors publish --org <org>
```

It writes two org Actions variables from the host configuration, both
visible to all repositories: `VRG_TRUSTED_AUTHORS` and `VRG_AUTOMATION_APP`,
the org's own automation App slug (see
[step 10 of the App setup](#app_client_id-and-app_private_key)). Without
`--org` it publishes for every org the configuration lists. It refuses an
org where a repository-level variable of either name would shadow the org
copy. `vrg-trusted-authors render --org <org>` prints the values the host
configuration implies, with no GitHub call, to preview them first. The
daily [`trusted-authors-check`](workflows/ops-github-config.md#trusted-authors-check)
reads the published values back. For the host configuration itself, see
vergil-tooling's
[account setup guide](https://vergil-project.github.io/vergil-tooling/latest/guides/account-setup/#trusted-authors).

**The order.** Every job that runs a vergil-tooling release carrying the
trust layer reads the variable, the release's own
[CI evidence gate](actions/cd-release-ci-evidence-gate.md) included.
`publish` ships in that same release, so:

1. Add the org's `[orgs.<org>]` stanza, beside `[trusted_authors]`, to the
   host configuration.
2. Install that vergil-tooling release on the host.
3. Run `vrg-trusted-authors publish --org <org>` right away.

A job that runs the release before the variable is published stops loudly
on the missing variable; re-run it once the variable is published.

Under GitHub Actions, with no configuration file on the runner,
vergil-tooling reads it from the environment and stops when it is missing
or invalid. The reusable workflows pass it, as
`VRG_TRUSTED_AUTHORS: ${{ vars.VRG_TRUSTED_AUTHORS }}`, into the `env` of each
step that runs a `vrg-*` command that calls GitHub, and into the step that
uses a composite action running one (a composite action cannot read
`vars`). Only those steps get it: no workflow-level or job-level `env`
sets it. `actions/shared/setup/vergil/tests/trusted-authors-env.test.sh`
checks this. A repository-level variable of the same name would override
the org copy in that repository's jobs, so none is set.

## Binary package environments

Repositories whose `vergil.toml` has a `[package]` section, and the
organization's `<org>/packages` index repository, keep their signing key in
GitHub **environments** (**Settings > Environments**), not in repository
secrets. Each environment's deployment-branch policy restricts it to a single
branch.

| Environment | Repository | Admits | Secrets | Used by |
| ----------- | ---------- | ------ | ------- | ------- |
| `package-signing` | Each `[package]` repository | `main` only | `PACKAGE_SIGNING_KEY`, `PACKAGE_SIGNING_PASSPHRASE` | The `package-sign` job in [`cd-release.yml`](workflows/cd-release-packages.md) |
| `index-signing` | `<org>/packages` | `develop` only | `PACKAGE_SIGNING_KEY`, `PACKAGE_SIGNING_PASSPHRASE` | The `build-index` job in [`publish-index.yml`](workflows/publish-index.md) |

`PACKAGE_SIGNING_KEY` holds the ASCII-armored export of the org signing
subkey. `index-signing` admits `develop` because `repository_dispatch` and
`schedule` runs always use the default branch.

Neither workflow declares the signing secrets. Within vergil-project the
caller passes `secrets: inherit`, which carries them. A `[package]`
repository outside vergil-project cannot sign its packages yet
([vergil-project/.github#1592](https://github.com/vergil-project/.github/issues/1592)).
See [Release publishing secrets](getting-started.md#release-publishing-secrets).

The GitHub App behind `APP_CLIENT_ID` / `APP_PRIVATE_KEY` must also be
installed on `<org>/packages` with **Contents: Read & write**, so that
`cd-release.yml` can dispatch `package-released` to it after a packaged
release.

## Container system packages

A repository can declare extra Ubuntu packages under `[container].system-packages`
in its `vergil.toml`. On CI, the [`ci-test`](workflows/ci-test.md) workflow
installs those packages on its **test jobs** (via the
[`shared/setup/system-packages`](actions/shared-setup-system-packages.md)
action), so tests run against the same system dependencies as the local dev
container. The key's schema and semantics are documented on the vergil-tooling
side: [`container-config` reference](https://vergil-project.github.io/vergil-tooling/latest/reference/container-config/).
Every image a test job runs in is built on Ubuntu 24.04, and the GitHub-hosted
runners are `ubuntu-24.04`; vergil-containers'
[OS usage](https://vergil-project.github.io/vergil-containers/latest/operations/os-usage/)
page lists the OS of every image and runner, and why it was chosen.

## Container build command

A repository can declare a build step under `[container].build-command` in its
`vergil.toml`. On CI, the [`ci-test`](workflows/ci-test.md) workflow runs that
command on its **test jobs** (via the
[`shared/setup/build-command`](actions/shared-setup-build-command.md) action,
after the system-packages install and before the tests), so tests run against
the same build output as the local dev container. The step **fails closed with
no retry** — a failing build command fails the test job immediately rather than
being retried. After it runs, the action exports `NODE_PATH` so a node library
the build baked out-of-workspace resolves; note that `NODE_PATH` is honoured by
CommonJS `require` only and ignored by ESM `import`. The key's schema and
semantics are documented on the vergil-tooling side:
[`container-config` reference](https://vergil-project.github.io/vergil-tooling/latest/reference/container-config/).

## Repository rulesets

Every managed repository uses six rulesets to enforce merge requirements (a
`docs-single-branch` repository, which has no `main`, has no `CI gates (main)`):

- **Branch protection** — PR requirements for `main` and `develop`
- **CI gates (develop)** — Required status checks for `develop`; the branch
  need not be up to date
- **CI gates (main)** — The same required status checks for `main`; the
  branch must be up to date
- **Tag protection** — Protect release tags (`v*.*.*`) and rolling minor tags
  (`v*.*`); only the repository Admin role and the org automation App may
  create, move or delete them
- **Rolling tag branch names** — Block branches named like a rolling tag (`v[0-9]*`)
- **Automation branches** — Only the org automation App and the repository
  Admin role may write `automation/**` branches

For detailed configuration including settings, check names per repository type,
and API commands, see [Repository Rulesets](ci-gates/repository-rulesets.md).

## Workflow permissions

GitHub Actions workflows use the `GITHUB_TOKEN` for most operations. This token
is automatically created per workflow run and scoped to the repository.

### Default GITHUB_TOKEN permissions

Each workflow declares its minimum required permissions at the top level:

```yaml
permissions:
  contents: read
```

| Permission | Typical workflows |
| ---------- | ----------------- |
| `contents: read` | CI (test, lint, validate) |
| `contents: write` | Documentation deployment, publish (tagging) |
| `security-events: write` | CodeQL, Semgrep, Trivy (SARIF upload) |
| `attestations: write` | Build provenance attestation (Python) |
| `id-token: write` | OIDC-based publishing (PyPI trusted publisher) |
| `pull-requests: write` | Publish workflow (version bump PR creation) |

### When external tokens are needed

The `GITHUB_TOKEN` is insufficient when a job needs scopes or repositories
beyond the caller's grant: a reusable workflow's `GITHUB_TOKEN` carries only
what the caller grants and reaches only its own repository. The org's
automation App token (`APP_CLIENT_ID` + `APP_PRIVATE_KEY`, from the
`automation` environment) is required for the nightly ops jobs (config
update (`vrg-github-repo-config update`), branch sweep, Dependabot alert
audit), the epic roll-up and sweep, the release tag pushes and the
package-index dispatch. See
[APP_CLIENT_ID and APP_PRIVATE_KEY](#app_client_id-and-app_private_key).

## Auto-merge

All managed repositories have **auto-merge enabled** in repository settings.
This allows PRs to merge automatically once all required status checks pass.

To enable: **Settings > General > Pull Requests > Allow auto-merge**.

## New repository onboarding checklist

Use this checklist when adding a new repository to the managed environment.

### 1. Repository settings

- [ ] Set default branch to `develop`
- [ ] Enable auto-merge (**Settings > General > Pull Requests**)
- [ ] Enable **Automatically delete head branches**

### 2. Rulesets

Do not create the rulesets by hand. `vrg-github-repo-config update` creates
every ruleset of the [standard configuration](ci-gates/repository-rulesets.md):
Branch protection, CI gates (develop), CI gates (main), Tag protection, Rolling
tag branch names and Automation branches. It also creates the
[`automation` environment](#the-automation-environment) and its deployment
branch policy. The nightly `github-config` job runs the same command and
keeps them converged from then on.

- [ ] Run `vrg-github-repo-config update --repo <org>/<repo>`

### 3. Secrets

- [ ] After step 2 has created the `automation` environment, set
  `APP_CLIENT_ID` and `APP_PRIVATE_KEY` in it, as
  [step 9 of the App setup](#app_client_id-and-app_private_key) shows
- [ ] Confirm that neither secret is set at org or repository level

```bash
gh secret list --repo <org>/<repo> --env automation
gh secret list --repo <org>/<repo>
gh secret list --org <org>
```

The first command must list both `APP_CLIENT_ID` and `APP_PRIVATE_KEY`; the
other two must list neither.

### 4. GitHub App installation

- [ ] Confirm the org's `<org>-automation` App installation has **All
  repositories** access, so it already covers the new repository
  (**Org settings > GitHub Apps > \<app\> > Configure**). There is no
  per-repository install step.
- [ ] Verify by checking **Settings > GitHub Apps** on the repository
- [ ] After the first nightly ops run, confirm the `dependabot-audit` job did
  not exit 2 ("could not check")

### 4a. Binary packages (`[package]` repositories only)

See [Binary package environments](#binary-package-environments).

- [ ] Create a `package-signing` environment whose deployment-branch policy
  admits only `main`
- [ ] Add `PACKAGE_SIGNING_KEY` and `PACKAGE_SIGNING_PASSPHRASE` to it
- [ ] Call `cd-release.yml` with `secrets: inherit`. A repository outside
  vergil-project cannot sign its packages yet: see
  [vergil-project/.github#1592](https://github.com/vergil-project/.github/issues/1592)
- [ ] Call `ci-package.yml` under a job keyed `package`. Do not add
  `package / evidence` to the **CI gates** rulesets by hand:
  `vrg-github-repo-config` requires it for a repository with a `[package]`
  section

For the `<org>/packages` index repository itself:

- [ ] Create an `index-signing` environment that admits only `develop`,
  holding `PACKAGE_SIGNING_KEY` and `PACKAGE_SIGNING_PASSPHRASE`
- [ ] Set **Settings > Pages > Source** to **GitHub Actions**
- [ ] Call `publish-index.yml` with `secrets: inherit`

### 5. Workflow files

- [ ] Add `ci.yml` with standard checks for the repository type
- [ ] Add `cd.yml` with docs and/or release jobs as needed

### 6. CI gates activation

- [ ] Push the CI workflow and verify all checks run
- [ ] Confirm the **CI gates (develop)** and **CI gates (main)** rulesets
  require them. Do not add a check by hand: `vrg-github-repo-config` derives
  the required-check set and the nightly `update` converges the rulesets
  ([procedure](ci-gates/repository-rulesets.md#adding-a-new-required-check))

### 7. Verification

- [ ] Open a test PR and confirm all required checks run
- [ ] Confirm auto-merge works after checks pass
