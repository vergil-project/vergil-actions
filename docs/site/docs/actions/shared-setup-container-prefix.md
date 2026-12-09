# shared/setup/container-prefix

Resolves a reusable workflow's container image prefix, `prod` or `dev`. The
caller's explicit `container-prefix` wins when it is set. Otherwise the prefix
is what `vrg-container-prefix` prints for the repository: its
`[container].prefix`, or `prod` when the repository sets none.

The action never falls back to `prod` silently. A failing or empty
`vrg-container-prefix`, or a value that is neither `prod` nor `dev`, fails the
step.

The action assumes vergil-tooling is already installed by a prior
[setup action](shared-setup-vergil.md) step, which puts `vrg-container-prefix`
on `PATH`.

## Usage

```yaml
- name: Install vergil-tooling
  uses: vergil-project/vergil-actions/actions/shared/setup/vergil@v2.1

- name: Resolve the container prefix
  id: prefix
  uses: vergil-project/vergil-actions/actions/shared/setup/container-prefix@v2.1
  with:
    container-prefix: ${{ inputs.container-prefix }}
```

The step's `prefix` output is then passed on to the container lines and to the
matrix actions, for example `ghcr.io/vergil-project/${{ steps.prefix.outputs.prefix }}-base:latest`.

The action needs `vrg-container-prefix` on `PATH`, so run it after the setup
action.

## Inputs

| Input | Required | Default | Description |
| ----- | -------- | ------- | ----------- |
| `container-prefix` | No | `""` | The caller's explicit `container-prefix` (`prod` or `dev`). When set it is used as it is. When empty, the repository's prefix is read with `vrg-container-prefix`. |

## Outputs

| Output | Description |
| ------ | ----------- |
| `prefix` | The resolved container image prefix (`prod` or `dev`). |

## Checks

The step fails with an `::error::` annotation, and writes no output, when:

- `container-prefix` is set and is not `prod` or `dev`;
- `vrg-container-prefix` exits non-zero. The annotation names the command and
  includes its stderr;
- `vrg-container-prefix` prints nothing;
- `vrg-container-prefix` prints a value that is not `prod` or `dev`.
