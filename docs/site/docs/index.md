# Vergil Actions

Shared GitHub Actions library providing reusable composite actions for CI/CD
across all managed repositories.

## Status

**Stable (v2.x)** — Actions and reusable workflows are consumed by pinning to
a rolling minor tag (e.g., `@v2.1`), which automatically receives patch
releases.

## Site map

- [Getting Started](getting-started.md): consuming actions from this repository
- [Repository Configuration](configuration.md): the GitHub configuration each managed repository needs
- [Action Reference](actions/index.md): every composite action, by phase
- [Reusable Workflows](workflows/index.md): the `workflow_call` templates and their check names
- [CI Gate Requirements](ci-gates/index.md): which checks are required and the security scanning requirements
  - [The All-Hard-Gates Principle](ci-gates/all-hard-gates.md)
  - [Required Checks](ci-gates/required-checks.md)
  - [Repository Rulesets](ci-gates/repository-rulesets.md)
  - [Security Scanning](ci-gates/security-scanning.md)
- [Development](development/index.md): workflow, environment setup, validation and contribution
  - [Environment and Tooling](development/environment-and-tooling.md)
  - [Validation](development/validation.md)
  - [Contributing](development/contributing.md)

## Action categories

| Phase | Actions | Purpose |
| ---------- | --------- | --------- |
| CI / Security | [codeql](actions/ci-security-codeql.md), [semgrep](actions/ci-security-semgrep.md) | SAST scanning |
| CI / Version Bump | [version-divergence](actions/ci-version-bump-version-divergence.md) | Pre-merge version validation |
| CI / Matrix | [matrix](actions/ci-matrix.md) | Per-version job matrix and container images |
| CI / Toolchain | [pin-python](actions/ci-toolchain-pin-python.md), [install-python](actions/ci-toolchain-install-python.md), [assert](actions/ci-toolchain-assert.md) | Pin uv to a leg's Python interpreter; install a Python leg's dev dependencies, skipped on a repo not bootstrapped yet; fail a leg whose running toolchain is not the resolved version |
| CI / Evidence | [emit](actions/ci-evidence-emit.md), [reports](actions/ci-evidence-reports.md) | Per-gate CI evidence artifact; per-language test and audit report contract, and staging of each leg's reports |
| CD / Release | [tag-and-release](actions/cd-release-tag-and-release.md) | Release tagging and GitHub Releases |
| CD / Release | [validate-inputs](actions/cd-release-validate-inputs.md), [ci-evidence-gate](actions/cd-release-ci-evidence-gate.md), [registry-publish](actions/cd-release-registry-publish.md), [ci-evidence-attach](actions/cd-release-ci-evidence-attach.md) | `cd-release` input checks, pre-publish evidence gate, build and registry publish, post-publish evidence attach |
| CD / Docs | [deploy](actions/cd-docs-deploy.md) | MkDocs Material + mike versioned deployment |
| Ops / GitHub Config | [branch-sweep](actions/ops-github-config-branch-sweep.md) | Delete branches whose PR is merged or closed |
| Shared / Security | [trivy](actions/shared-security-trivy.md) | Vulnerability scanning and SBOM generation |
| Shared / Docs | [stage](actions/shared-docs-stage.md) | Stage changelog and release-notes pages for the docs build |
| Shared / Setup | [vergil](actions/shared-setup-vergil.md), [system-packages](actions/shared-setup-system-packages.md), [build-command](actions/shared-setup-build-command.md) | vergil-tooling install and CI version set; test-job system packages and build command |
| Package | [setup](actions/package-setup.md) | Package toolchain image check and vergil-tooling install for package build and install-test containers |
| Local | [freeze-internal-refs](actions/local-freeze-internal-refs.md) | Pin this repository's internal action refs to the release tag (used only by its own `cd.yml`) |

## Reusable workflows

Reusable workflows provide canonical job and check names across all managed
repositories. See [Reusable Workflows](workflows/index.md) for details.

### CI (pre-merge)

| Workflow | Purpose |
| ---------- | --------- |
| [ci-docs](workflows/ci-docs.md) | Strict MkDocs build of the documentation site |
| [ci-security](workflows/ci-security.md) | Security scanning (CodeQL, Trivy, Semgrep) |
| [ci-quality](workflows/ci-quality.md) | Common linting, custom validation, language-specific lint and typecheck |
| [ci-audit](workflows/ci-audit.md) | Dependency audit |
| [ci-test](workflows/ci-test.md) | Unit tests |
| [ci-version-bump](workflows/ci-version-bump.md) | Version divergence gate |
| [ci-package](workflows/ci-package.md) | Build and install-test `.deb`/`.rpm` packages (repos with `[package]` only) |

### CD (post-merge)

| Workflow | Purpose |
| ---------- | --------- |
| [cd-release](workflows/cd-release-packages.md) | Full release pipeline (tag, build, publish, version bump), plus signed `.deb`/`.rpm` packages for repos with `[package]` |
| [cd-docs](https://github.com/vergil-project/vergil-actions/blob/develop/.github/workflows/cd-docs.yml) | MkDocs documentation deployment |
| [cd-docs-refresh](workflows/cd-docs-refresh.md) | Regenerate a docs site's generated pages (roadmap, activity) and redeploy it; the caller runs it on a schedule and on demand |
| [publish-index](workflows/publish-index.md) | Signed apt/dnf package-repository site for an `<org>/packages` repo, deployed to GitHub Pages |

## Design principles

- **Composite actions only** — No custom JavaScript or Docker actions. Every
  action is a composite `action.yml` with shell steps.
- **Reusable workflows** — CI and CD workflows are provided as reusable
  `workflow_call` templates that produce canonical check names across all
  consuming repositories.
- **Self-referencing CI** — This repository's own CI uses `./actions/...` and
  `./.github/workflows/...` local paths, so changes are tested by the same PR
  that modifies them.
- **Centralized standards** — Workflow patterns and validation rules are defined
  once here and consumed by all repositories.

## Canonical standards

This repository follows the
[vergil-tooling](https://github.com/vergil-project/vergil-tooling)
repository for commit messages, branching, versioning, and code management
practices.
