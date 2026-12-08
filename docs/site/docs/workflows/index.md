# Reusable Workflows

v2.0.0 introduced reusable CI workflows that provide canonical job and check
names across all managed repositories. Each workflow bundles one or more
composite actions with the container, tooling, and permission setup needed
to run them. CD workflows handle post-merge delivery (releases, documentation).

## Why reusable workflows?

Composite actions run as steps within a caller-defined job. Reusable workflows
run as complete jobs, which means they control the job name that appears in
GitHub's checks UI. This guarantees consistent, canonical check names across
repositories — a requirement for pattern-based required status checks in
rulesets.

## CI workflows (pre-merge)

| Workflow | File | Purpose |
| ---------- | ------ | --------- |
| [CI Docs](ci-docs.md) | `ci-docs.yml` | Build-only MkDocs strict verification (no deploy) |
| [CI Security](ci-security.md) | `ci-security.yml` | Security scanning (Trivy, Semgrep) |
| [CI Quality](ci-quality.md) | `ci-quality.yml` | Common linting, custom validation, language-specific lint and typecheck |
| [CI Audit](ci-audit.md) | `ci-audit.yml` | Dependency audit |
| [CI Test](ci-test.md) | `ci-test.yml` | Unit tests |
| [CI Version Bump](ci-version-bump.md) | `ci-version-bump.yml` | Version divergence gate |
| [CI Package](ci-package.md) | `ci-package.yml` | Build and install-test `.deb`/`.rpm` packages (repos with `[package]` only) |

## CD workflows (post-merge)

| Workflow | File | Purpose |
| ---------- | ------ | --------- |
| [CD Release](cd-release.md) | `cd-release.yml` | Full release pipeline (tag, build, publish, version bump); repos with `[package]` also build, sign and attach `.deb`/`.rpm` packages ([binary packages](cd-release-packages.md)) |
| [CD Docs](cd-docs.md) | `cd-docs.yml` | MkDocs documentation deployment |
| [Publish package index](publish-index.md) | `publish-index.yml` | Signed apt/dnf package-repository site, deployed to Pages |
| [CD Docs Refresh](cd-docs-refresh.md) | `cd-docs-refresh.yml` | Regenerate the roadmap and activity pages and redeploy the docs site, on a schedule |

## Ops workflows (scheduled and event-driven)

| Workflow | File | Purpose |
| ---------- | ------ | --------- |
| [Ops GitHub Config](ops-github-config.md) | `ops-github-config.yml` | Nightly `vrg-github-repo-config update` as the automation App, [branch sweep](../actions/ops-github-config-branch-sweep.md), `vrg-dependabot-audit` open-alert gate, and a read-only report of any workflow disabled for inactivity (see [inactive-workflows](ops-github-config.md#inactive-workflows)) |
| [Ops Agent Audit](ops-agent-audit.md) | `ops-agent-audit.yml` | Daily `vrg-agent-audit` as the automation App: every merge into `develop` and `main` since the audit markers, checked for its actors and merge-review coverage. A security signal, never reported |
| [Ops Docs Coverage](ops-docs-coverage.md) | `ops-docs-coverage.yml` | Daily `vrg-docs-nav-check --coverage` as the automation App: every non-archived repository's `docs/site/mkdocs.yml` checked for docs-site coverage. Reported as `docs-coverage` |
| [Ops Epic Rollup](ops-epic-rollup.md) | `ops-epic-rollup.yml` | Close a task's parent epic when its last task closes (called on `issues: closed`) |
| [Ops Epic Sweep](ops-epic-sweep.md) | `ops-epic-sweep.yml` | Daily org-wide reconciliation: close epics and tasks that missed their event-driven close, drain standing epics into archives, and attach orphan issues to an epic |
| [Ops Upstream Refresh](ops-upstream-refresh.md) | `ops-upstream-refresh.yml` | Scheduled `vrg-upstream-refresh`: run the repository's `[upstream-refresh].hook` with no secrets, then open one PR that merges itself as the automation App once CI passes, or close an earlier one when nothing changed |

## Dynamic version matrix and evidence gates

The matrixed CI workflows (`ci-audit`, `ci-quality`, `ci-test`) take their
version matrix from
[`vrg-ci-resolve`](../actions/shared-setup-vergil.md) at run time, via the shared setup action's
outputs. The resolver reads the consumer's `vergil.toml` and the published
language version window: a `library` builds the whole window, any other
repository type builds one version, and a `[ci].versions` pin must lie inside
the window. Each leg asserts that it runs the version it was resolved for
([`ci/toolchain/assert`](../actions/ci-toolchain-assert.md)). A
consumer's `ci.yml` is therefore a **thin caller** that passes only `language:`
and `container-suffix:`. The `versions:` and `container-tag:` inputs were
removed in [#899](https://github.com/vergil-project/vergil-actions/pull/899).

Single-container jobs (`ci-quality`'s `common` and `custom`,
`ci-version-bump`, and `cd-release`'s `release`) run on the resolver's
primary version:
`[ci].primary-version` if set, else the newest resolved version, on the
resolver's image suffix and tag for it (`clang-20` runs on
`prod-cpp-clang:20`; see
[shared/setup/primary-suffix](../actions/shared-setup-primary-suffix.md)).
The caller's `container-suffix` never picks an image: the matrix legs accept
any resolved suffix as a cross-check, and the single-container jobs require
the primary version's.

Each matrixed workflow emits a stable, version-agnostic aggregate gate named
`<kind> / evidence` — `audit / evidence`, `quality / evidence`, and
`test / evidence`. The evidence job `needs` every matrix leg and runs with
`if: always()`, asserting each leg's result is `success`, so a failed or skipped
leg makes the aggregate **fail red** rather than skip green. Branch protection
requires these stable evidence gates, not the per-version legs, so the
required-check set does not churn when the resolved version set changes (a
new language window, or a change to the `[ci].versions` pin). See
[Required Checks](../ci-gates/required-checks.md).

`quality / evidence` always bundles the `common` job's transcript
(`quality-common.log`, the full `vrg-validate --check common` output)
alongside any lint/typecheck reports. That transcript gives a language-less
repo (`container-suffix: base`), which has no lint/typecheck reports, a real
quality report. Release-time harvest rejects an `evidence.json`-only payload
as incomplete, and `cd-release` follows each evidence step with an explicit
enforcement guard, so an incomplete gate blocks the release in enforcing mode
(see [All Hard Gates](../ci-gates/all-hard-gates.md#example-the-ci-evidence-gate)).

`quality / evidence` also bundles the `custom` job's transcript
(`quality-custom.log`, the full `vrg-validate --check custom` output). The
`custom` job runs the repo's custom validator (`scripts/bin/validate-custom`
or `vrg-validate-custom`) in PR CI, or logs one "no custom validator" line and
passes when the repo has none. The evidence job needs it, so a failed or
skipped custom stage fails `quality / evidence` — no extra required check
(epic [vergil-project/.github#488](https://github.com/vergil-project/.github/issues/488)).

## Consuming a reusable workflow

Reference workflows using the full path to the workflow file with a rolling
minor tag pin:

```yaml
uses: vergil-project/vergil-actions/.github/workflows/ci-security.yml@v2.1
```

!!! note "Tag pinning"
    The same tag pinning guidance applies as for composite actions. Pin to
    `@v2.1` for automatic patch releases, or `@v2.1.0` for full
    reproducibility.

## Permissions

Reusable workflows inherit permissions from the calling workflow. Callers must
declare the permissions each workflow needs at the job level:

```yaml
jobs:
  security:
    uses: vergil-project/vergil-actions/.github/workflows/ci-security.yml@v2.1
    permissions:
      contents: read
      security-events: write
    with:
      language: python
```

A called workflow's own `permissions:` blocks are **requests against the
caller**: GitHub validates at workflow startup that the calling job's
effective permissions cover every requested scope, and rejects the run with
`startup_failure` if they do not. See each workflow's page for the scopes
it requests.

## Container image prefix

All reusable workflows run inside container images from the
`ghcr.io/vergil-project/` registry. The image name follows the pattern:

```text
ghcr.io/vergil-project/<prefix>-<suffix>:<tag>
```

The **prefix** is `prod` or `dev` and selects which image variant to use.
Every reusable workflow that runs a job in one of these images accepts a
`container-prefix` input, whose default is empty. An empty input is resolved
the same way in every workflow, and an explicit value overrides it for every
image that workflow uses, including the package toolchain images of `ci-package` and
`cd-release` (`<prefix>-pkg-*`). Each workflow file reads only its own
input, so a caller can switch its CI and its release separately.
(`publish-index` takes the input for its `build-index` job; its `deploy` and
`report` jobs stay on the bare runner.) The
Docker images are part of the development and deployment environment only —
there is no runtime dependency on them from the artifacts these workflows
produce.

### Resolution order

A workflow resolves its prefix in this order:

1. The caller's explicit `container-prefix` (`prod` or `dev`), when set. It
   is used as it is, with no lookup. Any other value fails the workflow.
2. Otherwise, `vrg-container-prefix`, which prints the repo's
   `[container].prefix` from its `vergil.toml`, or `prod` when the repo sets
   none. The workflow runs it through the shared
   `actions/shared/setup/container-prefix` action.
3. If `vrg-container-prefix` fails, or prints anything other than `prod` or
   `dev`, the workflow fails and names the command. It never falls back to
   `prod` silently.

In the reusable workflows that run jobs in these images, a host job performs
this resolution and publishes the result as an output, and the image
references read that output. The five `ops-*` workflows run that job in the
`automation` environment, as every `ops-*` workflow does.

### Overriding the prefix

To test against development Docker images, pass `container-prefix: dev`
to the reusable workflow calls in the consumer's `ci.yml`, `cd.yml`, or
`ops.yml`. Override a single workflow call to test one phase, or override
all calls in a file to run the full CI/CD pipeline against dev images.

**Single workflow override:**

```yaml
jobs:
  quality:
    uses: vergil-project/vergil-actions/.github/workflows/ci-quality.yml@v2.1
    with:
      language: python
      container-suffix: python
      container-prefix: dev
```

**Full CI file override** (add `container-prefix: dev` to every call):

```yaml
jobs:
  quality:
    uses: vergil-project/vergil-actions/.github/workflows/ci-quality.yml@v2.1
    with:
      language: python
      container-suffix: python
      container-prefix: dev

  security:
    uses: vergil-project/vergil-actions/.github/workflows/ci-security.yml@v2.1
    with:
      language: python
      container-prefix: dev

  test:
    uses: vergil-project/vergil-actions/.github/workflows/ci-test.yml@v2.1
    with:
      language: python
      container-suffix: python
      container-prefix: dev
```

Committing and pushing the overrides is expected when running a full
end-to-end integration test of the dev images through CI and CD. Remove
the overrides once the dev images have been validated and promoted to
prod.

For local validation using development containers, see the
[`vrg-container-run` documentation](https://vergil-project.github.io/vergil-tooling/latest/reference/cli-tools-overview/#vrg-container-run)
for instructions on specifying the container prefix.

## Reference freezing

The workflow source files reference composite actions via `@develop` during
development. At release time, the publish workflow freezes all `@develop`
references to the release tag (e.g., `@v2.1.0`), ensuring that a pinned
workflow version uses the matching action versions.
