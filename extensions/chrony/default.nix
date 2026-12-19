# chrony as a time client. KatlOS ships only systemd-timesyncd, which forgets
# its frequency correction at every boot. The binaries are statically linked
# and follow nixpkgs, so a nixpkgs update is what upgrades chrony.
{ pkgs, mkImage }:
let
  chrony = pkgs.pkgsStatic.chrony;
in
{
  inherit (chrony) version;
  sysext = mkImage {
    name = "chrony";
    class = "sysext";
    populate = ''
      install -Dm755 ${chrony}/bin/chronyd $root/usr/bin/chronyd
      install -Dm755 ${chrony}/bin/chronyc $root/usr/bin/chronyc
      install -Dm644 ${./chronyd.service} $root/usr/lib/systemd/system/chronyd.service
    '';
  };
}
