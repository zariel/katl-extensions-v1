# Kata Containers from the upstream static release, trimmed to what the
# default QEMU configuration uses. Every binary is static-pie linked.
{ pkgs, mkImage }:
let
  # renovate: datasource=github-releases depName=kata-containers/kata-containers
  version = "4.5.0";
  src = pkgs.fetchurl {
    url = "https://github.com/kata-containers/kata-containers/releases/download/${version}/kata-static-${version}-amd64.tar.zst";
    hash = "sha256-lZu935k8+x1uor5vEkf1gNDOaifm4fY6liKwy3UeEK0=";
  };

  # The runtime-rs shim, QEMU, virtiofsd, the default guest kernel and root
  # file system image, and QEMU's firmware. The tarball also carries
  # confidential, GPU and alternative-hypervisor payloads that are not
  # shipped. The guest kernel and image names carry versions, so they are
  # taken from the targets of the default symlinks.
  members = [
    "./opt/kata/VERSION"
    "./opt/kata/versions.yaml"
    "./opt/kata/runtime-rs/bin/containerd-shim-kata-v2"
    "./opt/kata/bin/qemu-system-x86_64"
    "./opt/kata/libexec/virtiofsd"
    "./opt/kata/share/kata-qemu"
    "./opt/kata/share/defaults/kata-containers/runtime-rs/configuration-qemu-runtime-rs.toml"
    "./opt/kata/share/kata-containers/vmlinux.container"
    "./opt/kata/share/kata-containers/kata-containers.img"
  ];
in
{
  inherit version;
  sysext = mkImage {
    name = "kata";
    class = "sysext";
    nativeBuildInputs = [ pkgs.zstd ];
    populate = ''
      zstd -dc ${src} | tar -x -C $root ${pkgs.lib.escapeShellArgs members}
      share=./opt/kata/share/kata-containers
      targets=$(cd $root && readlink $share/vmlinux.container $share/kata-containers.img)
      zstd -dc ${src} | tar -x -C $root $(for t in $targets; do echo "$share/$t"; done)
    '';
  };
  confext = mkImage {
    name = "kata-conf";
    class = "confext";
    populate = ''
      install -Dm644 ${./50-kata.toml} $root/etc/containerd/conf.d/50-kata.toml
    '';
  };
}
