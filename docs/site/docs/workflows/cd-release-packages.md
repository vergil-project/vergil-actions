# cd-release: binary packages

When the caller's `vergil.toml` has a `[package]` section, `cd-release.yml`
also builds, signs and attaches the repo's `.deb`/`.rpm` packages:

| Job | Behavior |
| --- | -------- |
| `package-matrix` | Always runs. `vrg-package check-unpublished --version <version>` first refuses the release if any package it would publish (same name, full version, arch and format) was already published by an earlier release; a repo without `[package]` passes. Then `vrg-package matrix --github-output --manifest packages-manifest.json` resolves the build cells and writes the release manifest, and [`package/image-prefix`](../actions/package-image-prefix.md) applies the caller's [`container-prefix`](#container-prefix) to each cell's image. For each `builder = "python"` package it resolves the `vergil-python` runtime once, and records it as `runtime` on that package's build cells and in the manifest's `runtimes` map. With several `[[package]]` entries, cell ids are package-qualified (`<name>--<id>`). |
| `package-build / <cell>` | One job per build cell, on the cell's runner inside the cell's package toolchain image (`prod-pkg-ubuntu` or `prod-pkg-rhel`, or their `dev-pkg-` variants with [`container-prefix: dev`](#container-prefix)), set up with [`package/setup`](../actions/package-setup.md) as in `ci-package.yml`. It runs `vrg-package build --cell <cell> --runtime <runtime>` with the cell's recorded `runtime`, so every cell of a package builds on the same runtime. A cell without one (a non-python builder) passes an empty `--runtime`, never `null`. The packages are unsigned. |
| `package-sign` | Declares the `package-signing` environment. It runs in the `<prefix>-base` image (`container-prefix` selects it; empty resolves to the repo's `[container].prefix`, `prod` when unset), which already carries the rpm signing tools, so it installs nothing. Before signing anything it runs `vrg-package check-runtime --manifest packages-manifest.json --artifacts dist/packages`, which fails unless every `.deb` and `.rpm` of each `python` package depends on exactly the runtime the manifest records for that package (packages with no recorded runtime are not checked). It then signs every `.rpm` with the org signing subkey and verifies each signature, then attests the provenance of every package. |
| `release` | Runs only if `package-sign` succeeded. It attaches the signed packages and `packages-manifest.json` to the Release, then dispatches `package-released` to `<owner>/packages`. |

A re-published package version, a failed build cell, a mixed-runtime package
set or a failed signing step stops `release` before anything is published or
tagged. The runtime check
([vergil-tooling#3478](https://github.com/vergil-project/vergil-tooling/issues/3478))
catches cells that built on different runtimes, as vergil-tooling 2.1.258 did
(amd64 on `vergil-python3.15`, arm64 on `vergil-python3.14`). The `--runtime`
and `check-runtime` options need vergil-tooling 2.1.262 or later at the
caller's `[dependencies].vergil` pin; `v2.1` resolves to it. The re-publish check is
the CD backstop for a release that did not go through `vrg-release` preflight,
which runs the same check: a package version published twice breaks the shared
package index for every repo. Any `gh` error fails the check rather than
skipping it. The dispatch is deferred: if minting the App token or the
dispatch fails, the release still stands. The index's weekly reconcile picks
it up, and `vrg-release` reports the miss. Repos without `[package]` see only
the extra `package-matrix` job. The other package jobs are skipped, and they
never reference the `package-signing` environment.

A packaged repo needs:

- **A `package-signing` environment.** Its deployment-branch policy must admit
  only `main`. It holds the `PACKAGE_SIGNING_KEY` secret (the ASCII-armored
  export of the signing subkey) and `PACKAGE_SIGNING_PASSPHRASE`. If the key
  is missing or empty, `package-sign` fails.
- **`secrets: inherit` on the caller.** Within vergil-project the caller
  passes `secrets: inherit`, as `vrg-github-repo-init` generates it. It
  carries the `package-signing` secrets, which `cd-release.yml` does not
  declare, and the org App secrets `APP_CLIENT_ID` and `APP_PRIVATE_KEY`,
  which every release needs to push its tags and the index dispatch needs
  too. vrg-validate's secrets-inherit check allows `inherit` to
  `cd-release.yml`, so the line needs no `nosemgrep`. GitHub passes
  `inherit` only to a reusable workflow in the caller's own organization or
  enterprise, and a packaged repo outside vergil-project cannot sign its
  packages yet
  ([vergil-project/.github#1592](https://github.com/vergil-project/.github/issues/1592)).
  The App must be installed on
  `<owner>/packages` with permission to create repository dispatches
  (`contents: write`).
- **The same permissions the release job already needs.** The package jobs
  request only `contents: read`, `id-token: write` and `attestations: write`:

```yaml
jobs:
  release:
    if: github.ref == 'refs/heads/main'
    uses: vergil-project/vergil-actions/.github/workflows/cd-release.yml@v2.1
    permissions:
      contents: write
      id-token: write
      attestations: write
      actions: read
    with:
      language: python
    # `inherit` within vergil-project: it carries the App keys and the
    # package-signing secrets.
    secrets: inherit
```

## Container prefix

The `package-build` cells run on the images `vrg-package matrix` names,
`ghcr.io/vergil-project/prod-pkg-<distro>:<version>`. The workflow's
`container-prefix` input, which also picks the images of the `release` job (the primary container image) and the `package-sign` job (`<prefix>-base`), applies
to them too, by the same [`package/image-prefix`](../actions/package-image-prefix.md)
action `ci-package.yml` uses: with `dev`, the `package-matrix` job rewrites
the `prod-pkg-` start of each cell's image to `dev-pkg-`, so the release
builds its packages on the development package images. Nothing else in the
matrix changes, and with `prod` it is passed on unchanged. An empty value
(the default) resolves to the repo's `[container].prefix` through
`vrg-container-prefix`, `prod` when unset. Any other value, or a missing or malformed
`vrg-package matrix` output, fails `package-matrix`, and so the release
before anything is built. The job log lists the image each cell will use.

The input is set per workflow file, so a caller can run its package CI
(`ci-package.yml`) and its release on different images. `dev` is a
temporary setting: remove it once the production images serve again.

```yaml
jobs:
  release:
    uses: vergil-project/vergil-actions/.github/workflows/cd-release.yml@v2.1
    with:
      language: python
      container-prefix: dev  # optional; omit to use the repo's [container].prefix
    secrets: inherit
```
