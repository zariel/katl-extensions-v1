# Legacy katl.system-extension.v1 bundles. KatlOS accepts these until a
# release advertises the extension ABI katl-extension-1 (Katl ADR-020); after
# that, build each extension as a recipe with `katlctl system-extension build`
# and retire this repository.
#
#   nix build .#chrony           # images, validated by katlctl --pack-only
#   nix run .#publish-chrony     # push the next free tag, or reuse a matching one
{
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    katl.url = "github:katl-dev/katl/v2026.12.1";
    katl.inputs.nixpkgs.follows = "nixpkgs";
  };

  outputs =
    { nixpkgs, katl, ... }:
    let
      system = "x86_64-linux";
      pkgs = nixpkgs.legacyPackages.${system};
      inherit (pkgs) lib;
      katlctl = katl.packages.${system}.katlctl;

      registry = "ghcr.io/zariel/katl-extensions-v1";
      runtimeInterface = "katl-runtime-1";
      # Fixed so that unchanged inputs give unchanged bundle bytes.
      createdAt = "2026-12-19T00:00:00Z";

      # A bare squashfs image whose release record matches its file name.
      # `populate` fills $root.
      mkImage =
        {
          name,
          class,
          populate,
          nativeBuildInputs ? [ ],
        }:
        let
          record =
            if class == "sysext" then
              {
                path = "usr/lib/extension-release.d";
                level = "SYSEXT_LEVEL=${runtimeInterface}";
              }
            else
              {
                path = "etc/extension-release.d";
                level = "CONFEXT_LEVEL=1";
              };
        in
        pkgs.runCommand "${name}.raw" { nativeBuildInputs = nativeBuildInputs ++ [ pkgs.squashfsTools ]; } ''
          root=$PWD/root
          mkdir -p $root/${record.path}
          ${populate}
          printf 'ID=katlos\n${record.level}\nARCHITECTURE=x86-64\n' \
            > $root/${record.path}/extension-release.${name}
          mksquashfs $root $out -noappend -all-root -no-xattrs -comp zstd -quiet -no-progress
        '';

      mkExtension =
        name:
        let
          ext = import ./extensions/${name} { inherit pkgs mkImage; };
          # katlctl names each payload after its file, so link the images
          # under the names their release records expect.
          payloads = pkgs.linkFarm "katl-${name}-payloads" (
            [ { name = "${name}.raw"; path = ext.sysext; } ]
            ++ lib.optionals (ext ? confext) [ { name = "${name}-conf.raw"; path = ext.confext; } ]
          );
          payloadArgs =
            [ "--sysext" "${payloads}/${name}.raw" ]
            ++ lib.optionals (ext ? confext) [ "--confext" "${payloads}/${name}-conf.raw" ];
          args = lib.escapeShellArgs (
            [
              "--name" name
              "--payload-version" ext.version
              "--architecture" "x86_64"
              "--runtime-interface" runtimeInterface
              "--created-at" createdAt
            ]
            ++ payloadArgs
          );

          # Validates the envelope and the images offline. The revision is
          # chosen at publish time, so the digest here is not the published one.
          bundle = pkgs.runCommand "katl-${name}-${ext.version}" { nativeBuildInputs = [ katlctl ]; } ''
            katlctl system-extension publish --pack-only --artifact-version ${ext.version}-katl.0 ${args}
            ln -s ${payloads} $out
          '';

          # A tag is immutable. The revision N in VERSION-katl.N counts the
          # distinct builds of one upstream version: an existing tag whose
          # payload layers match these images is reused, and otherwise the
          # next N is pushed. Payload layers are compared, not manifests,
          # because the manifest embeds the tag's own version.
          publish = pkgs.writeShellApplication {
            name = "publish-${name}";
            runtimeInputs = [
              katlctl
              pkgs.oras
              pkgs.jq
              pkgs.coreutils
              pkgs.gawk
              pkgs.gnugrep
            ];
            text = ''
              repository=${registry}/${name}
              version=${ext.version}
              want=$(sha256sum ${payloads}/*.raw | awk '{print "sha256:" $1}' | sort)

              max=0
              for tag in $(oras repo tags "$repository" 2>/dev/null | grep -E "^''${version//./\\.}-katl\.[0-9]+$" || true); do
                have=$(oras manifest fetch "$repository:$tag" | jq -r '.layers[].digest' | sort)
                if [ "$have" = "$want" ]; then
                  echo "unchanged: $repository:$tag@$(oras resolve "$repository:$tag")"
                  exit 0
                fi
                n=''${tag##*-katl.}
                if [ "$n" -gt "$max" ]; then max=$n; fi
              done

              tag="$version-katl.$((max + 1))"
              katlctl system-extension publish --ref "$repository:$tag" --artifact-version "$tag" ${args}
            '';
          };
        in
        {
          inherit bundle publish;
        };

      extensions = lib.genAttrs [ "chrony" "kata" ] mkExtension;
    in
    {
      packages.${system} = lib.mapAttrs (_: ext: ext.bundle) extensions;
      checks.${system} = lib.concatMapAttrs (name: ext: {
        ${name} = ext.bundle;
        "publish-${name}" = ext.publish;
      }) extensions;
      apps.${system} = lib.mapAttrs' (
        name: ext:
        lib.nameValuePair "publish-${name}" {
          type = "app";
          program = lib.getExe ext.publish;
        }
      ) extensions;
    };
}
