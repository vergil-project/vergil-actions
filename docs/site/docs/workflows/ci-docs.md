# ci-docs

Build-only documentation verification workflow. Runs the same staging as the
CD `docs` deploy, then `mkdocs build --strict` and the docs navigation check —
without `mike`, a push, or any credentials — so documentation that fails to
build or fails the navigation check is caught at PR time instead of post-merge
in the CD `docs` deploy.

## Inputs

| Input | Type | Required | Default | Description |
| ------- | ------ | ---------- | --------- | ------------- |
| `mkdocs-config` | string | no | `docs/site/mkdocs.yml` | Path to the mkdocs configuration file |
| `container-prefix` | string | no | `""` | Container image name prefix (`prod` or `dev`). Empty resolves it with `vrg-container-prefix` (the repo's `[container].prefix`, `prod` when unset); see [Container image prefix](index.md#container-image-prefix). |

## Variables

| Variable | Required | Description |
| -------- | -------- | ----------- |
| `VRG_TRUSTED_AUTHORS` | yes | Org-level Actions variable holding the trusted-authors configuration, published with `vrg-trusted-authors publish` (see [VRG_TRUSTED_AUTHORS](../configuration.md#vrg_trusted_authors)). Passed to the `build` job's [`shared/docs/stage`](../actions/shared-docs-stage.md) step, which stops when it is missing or invalid |

## Jobs and check names

| Job | Check name | Description |
| ----- | ------------ | ------------- |
| `build` | `<caller> / docs` | Stages docs sources, runs a strict mkdocs build to `$RUNNER_TEMP/site`, and runs the docs navigation check on that site |

With the standard caller job key `docs`, the check is `docs / docs`, which is
a required check for repositories that publish docs (see
[Required Checks](../ci-gates/required-checks.md)).

## Behavior

The `build` job:

1. Checks out the repository with full history (`fetch-depth: 0`) so the
   changelog and release-notes staging can read tags.
2. Detects whether the configured mkdocs config exists. When it is absent the
   remaining steps are skipped and the job passes — repos without docs are
   unaffected, mirroring how `cd-docs` is wired in only for repos that publish
   documentation.
3. Stages changelog and release-notes pages and patches the mkdocs nav using
   the shared `actions/shared/docs/stage` action — the same staging the CD
   `docs` deploy performs, so a green CI docs check reliably predicts a green
   CD docs deploy.
4. Runs `mkdocs build --strict -d "$RUNNER_TEMP/site"`, writing the site
   outside the checkout. The build is credential-free (no `mike`, no `--push`,
   no `id-token`); `--strict` turns nav and reference warnings into failures.
5. Runs `vrg-docs-nav-check --site-dir "$RUNNER_TEMP/site"` on the built site.
   The check's mode comes from the released tooling and the org's lists: a
   finding fails the job only where the org enforces the check, and an internal
   error (exit 2) always fails it. The step has no `--report-only` and no
   `continue-on-error`, so it gates the job wherever the check is enforced.
   The same check gates the CD `docs` deploy before anything is published.

For Python repositories the build runs as `uv run mkdocs`; otherwise it runs
`mkdocs` directly, matching the toolchain resolution in
`actions/cd/docs/deploy`.

### Interpreter source

The `build` job sets `UV_PYTHON_PREFERENCE=only-system` in its job `env`, so
every uv command in the job, including `uv run mkdocs`, uses the image's
Python (`/usr/local/bin/python3` in `prod-base`). A repository may set uv's
`python-preference` (for example `only-managed`). Without the pin, uv would
download a managed Python for the docs build, or fail when the repository also
sets `python-downloads = "manual"`. uv's environment variables take precedence
over a repository's uv settings (epic vergil-project/.github#407, spec §6.5).

Only the source is pinned. The job resolves no Python version, so `UV_PYTHON`
is not set and uv picks the image's interpreter against the repository's
`requires-python`. If the image cannot satisfy it, the build fails loudly.
There is no fallback. Repositories that do not set these uv options build as
before. Added in issue #1002.

### MkDocs 2.0 banner

The "Build docs" step sets `NO_MKDOCS_2_WARNING=1`. Without it, mkdocs-material
9.7.x prints a
[MkDocs 2.0 warning banner](https://squidfunk.github.io/mkdocs-material/blog/2026/02/18/mkdocs-2.0/)
on every build. The workflow has to set the variable itself: a caller's `env`
does not reach a reusable workflow, so callers cannot set it. The variable only
hides the banner. Consumers still pin `mkdocs<2` in their own docs
dependencies. Added in v2.1.43 (#947, PR #948).

## Usage

```yaml
jobs:
  docs:
    uses: vergil-project/vergil-actions/.github/workflows/ci-docs.yml@v2.1
```

Add the job only in repositories that publish documentation
(`[publish] docs = true` in `vergil.toml`), the same condition under which
`cd-docs` is wired into `cd.yml`.
