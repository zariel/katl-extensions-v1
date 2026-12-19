# Legacy KatlOS system extensions

User-owned, unofficial KatlOS system extensions, built as legacy
`katl.system-extension.v1` bundles. Current KatlOS releases accept only these
until one advertises the extension ABI `katl-extension-1` ([Katl
ADR-020](https://github.com/katl-dev/katl/blob/main/docs/internal/adrs/adr-020-external-extension-abi.md)).
The first such release still accepts v1 bundles with a warning, and the
second release series after it refuses new v1 selections. Before then, build
each extension as a recipe with `katlctl system-extension build` and retire
this repository.

| Extension | Bundle | Contents |
| --- | --- | --- |
| [chrony](extensions/chrony/README.md) | `ghcr.io/zariel/katl-extensions-v1/chrony` | Static chrony and `chronyd.service`, replacing timesyncd |
| [kata](extensions/kata/README.md) | `ghcr.io/zariel/katl-extensions-v1/kata` | Kata Containers as the containerd runtime handler `kata` |

## Tags

A tag is `VERSION-katl.N`: the upstream version and the Nth distinct build of
it. Tags never change their bytes. Publishing compares the images with the
payload layers of that version's existing tags, reuses a tag that matches,
and otherwise pushes the next N. A nixpkgs update that rebuilds chrony
therefore publishes a new revision without any change to this repository's
version numbers. Select a bundle by tag and digest; the publish output gives
both.

## Build and publish

```sh
nix build .#chrony        # images, validated by katlctl --pack-only
nix run .#publish-chrony  # needs a Docker credential for ghcr.io
```

CI builds and validates every pull request, and publishes every extension on
each push to `main`. Renovate updates nixpkgs weekly, Katl releases and
annotated upstream versions, refreshes their lock entries and hashes, and
merges once CI passes.

Each `extensions/NAME/default.nix` returns a `version`, a `sysext` image and
optionally a `confext` image, built with the flake's `mkImage`; add the name
to `extensions` in `flake.nix` and to the CI matrix.
