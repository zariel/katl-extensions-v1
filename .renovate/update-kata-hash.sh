#!/usr/bin/env bash
# Renovate updates kata's version; this refreshes the tarball hash to match.
set -euo pipefail

file=extensions/kata/default.nix
version=$(sed -n 's/^  version = "\(.*\)";$/\1/p' "$file")
url="https://github.com/kata-containers/kata-containers/releases/download/${version}/kata-static-${version}-amd64.tar.zst"
hash=$(nix --extra-experimental-features nix-command store prefetch-file --json "$url" |
  sed -n 's/.*"hash":"\([^"]*\)".*/\1/p')
[ -n "$hash" ]
sed -i "s|hash = \"sha256-[^\"]*\";|hash = \"$hash\";|" "$file"
