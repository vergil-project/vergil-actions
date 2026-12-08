# ci-test

Unit test workflow.

## Inputs

| Input | Type | Required | Default | Description |
| ------- | ------ | ---------- | --------- | ------------- |
| `language` | string | yes | — | Primary language of the repository |
| `container-suffix` | string | no | `""` | Cross-check only. Each leg's image suffix comes from the resolver. A non-empty value must be one of the resolved suffixes (e.g. `python`, `cpp-clang`, `base`), or the `matrix` job fails. It never changes an image. |
| `container-prefix` | string | no | `""` | Image name prefix (`prod` or `dev`). Empty resolves it with `vrg-container-prefix` (the repo's `[container].prefix`, `prod` when unset); see [Container image prefix](index.md#container-image-prefix). |

## Version matrix

The matrix comes from
[`vrg-ci-resolve`](../actions/shared-setup-vergil.md) at run time: the workflow's `matrix` job
runs the shared setup action, which calls the resolver, and passes its
versions, image tags and image suffixes to
[`ci/matrix`](../actions/ci-matrix.md). Each leg pins uv to its version and to
the image's interpreter (Python, with
[`ci/toolchain/pin-python`](../actions/ci-toolchain-pin-python.md)), installs
Python's dev dependencies with
[`ci/toolchain/install-python`](../actions/ci-toolchain-install-python.md)
(skipped with a notice on a repository with neither `pyproject.toml` nor
`uv.lock`) and then asserts the running toolchain with
[`ci/toolchain/assert`](../actions/ci-toolchain-assert.md). Callers are
thin: they pass only `language:` and `container-suffix:`.

## Jobs and check names

| Job | Check name | Condition |
| ----- | ------------ | ----------- |
| `unit / <version>` | `<caller> / unit / <version>` | Matrix-expanded per version — informational, not a required check |
| `evidence` | `test / evidence` | Aggregate gate — `needs` every `unit` leg, runs `if: always()`, and asserts each leg succeeded; a failed/skipped leg makes it **fail red** rather than skip. **This stable, version-agnostic gate is the required check** (see [Required Checks](../ci-gates/required-checks.md)) |

## Evidence reports

Each `unit` leg stages the language's test reports for the
`ci-evidence-test` artifact: `coverage.xml` and `junit.xml`, for Python, Rust
and TypeScript alike. The names come from
[`ci/evidence/reports`](../actions/ci-evidence-reports.md). A leg whose tests
passed but wrote no report fails, unless the repository is not bootstrapped
yet and `vrg-validate` skipped the gate: the leg then prints a notice and
stages a skip record, `test-not-bootstrapped-<version>.json`, in place of its
reports, and the evidence lists no test tools, since none ran (see
[Not-bootstrapped repositories](../actions/ci-evidence-reports.md#not-bootstrapped-repositories)).
A language with no test report contract yet (Go, C++) gets a warning and
stages nothing, and the release-time evidence gate decides.

## Usage

```yaml
jobs:
  test:
    uses: vergil-project/vergil-actions/.github/workflows/ci-test.yml@v2.1
    with:
      language: python
      container-suffix: python
```

## System packages

Each `unit` job installs the system packages the repository declares under
`[container].system-packages` in its `vergil.toml`, via the
[`shared/setup/system-packages`](../actions/shared-setup-system-packages.md)
action. This runs on **test jobs only** — lint and typecheck jobs do not
exercise the code and are deliberately excluded, so the packages are installed
exactly where the tests need them and nowhere else.

The install is a no-op when a repository declares no system packages. When it
does declare them, the step installs with a bounded retry (to absorb transient
apt mirror flakes) and **fails closed** if a declared package has no install
candidate — the offending package and platform are named in the log and the
test job fails rather than running against a missing dependency. See the
[action reference](../actions/shared-setup-system-packages.md) for the full
behavior, and the
[`container-config` reference](https://vergil-project.github.io/vergil-tooling/latest/reference/container-config/)
on the vergil-tooling side for the `[container].system-packages` key itself.

## Build command

After the system-packages install, each `unit` job runs the command the
repository declares under `[container].build-command` in its `vergil.toml`, via
the [`shared/setup/build-command`](../actions/shared-setup-build-command.md)
action. Like the system-packages install, this runs on **test jobs only** — lint
and typecheck jobs do not exercise the code and are deliberately excluded — and
it runs after the packages are installed, before the tests.

The step is a no-op when a repository declares no build command. When it does
declare one, the step **fails closed with no retry**: an arbitrary build command
that fails is a real failure, not a transient one, so — in deliberate contrast
to the system-packages install's bounded retry — a non-zero exit fails the test
job immediately rather than being retried and masking a genuine break.

After the command runs, the action exports `NODE_PATH` (the npm global root,
from `npm root -g`) so subsequent test steps can resolve a node library the
build baked out-of-workspace (e.g. `npm install -g <lib>`).

> **`require`-only caveat.** `NODE_PATH` is honoured by CommonJS `require`
> resolution only; ESM `import` ignores it. A baked library consumed via
> `import` will not resolve through `NODE_PATH` — a documented Node limitation,
> not an action bug.

See the [action reference](../actions/shared-setup-build-command.md) for the
full behavior, and the
[`container-config` reference](https://vergil-project.github.io/vergil-tooling/latest/reference/container-config/)
on the vergil-tooling side for the `[container].build-command` key itself.

## Extension points

Each `unit` leg runs the language's real test suite through
`vrg-validate --check test`. The test commands live in vergil-tooling, not in
this workflow. The leg then stages its reports through
[`ci/evidence/reports`](../actions/ci-evidence-reports.md) (see
[Evidence reports](#evidence-reports)), whose table is the one place this
repository records a language's test report names. Giving a language without
a contract yet (Go, C++) test evidence means adding its entry to
that table alongside the vergil-tooling gate command that writes the reports;
the workflow itself needs no change.
