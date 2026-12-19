# chrony as a time client. KatlOS ships only systemd-timesyncd, which forgets
# its frequency correction at every boot. The binaries are statically linked
# and follow nixpkgs, so a nixpkgs update is what upgrades chrony.
{ pkgs, mkImage }:
let
  chrony = pkgs.pkgsStatic.chrony.overrideAttrs (old: {
    patches = (old.patches or [ ]) ++ [ ./unprivileged-identity.patch ];
  });
in
{
  inherit (chrony) version;
  sysext = mkImage {
    name = "chrony";
    class = "sysext";
    populate = ''
      # Exercise the command socket with the non-root build user's identity,
      # matching chronyd's DynamicUser service. No clock changes or UDP ports.
      test "$(id -u)" != 0
      runtime=$(mktemp -d)
      chmod 0750 "$runtime"
      ${chrony}/bin/chronyd -d -U -x -t 10 \
        "pidfile $runtime/chronyd.pid" \
        "bindcmdaddress $runtime/chronyd.sock" "port 0" "cmdport 0" \
        > "$runtime/chronyd.log" 2>&1 &
      daemon=$!
      trap 'kill "$daemon" 2>/dev/null || true; wait "$daemon" 2>/dev/null || true' EXIT
      for attempt in $(seq 1 50); do
        if [ -S "$runtime/chronyd.sock" ]; then
          break
        fi
        sleep 0.1
      done
      if ! ${chrony}/bin/chronyc -h "$runtime/chronyd.sock" tracking; then
        cat "$runtime/chronyd.log" >&2
        exit 1
      fi
      kill "$daemon"
      wait "$daemon" || true
      trap - EXIT

      install -Dm755 ${chrony}/bin/chronyd $root/usr/bin/chronyd
      install -Dm755 ${chrony}/bin/chronyc $root/usr/bin/chronyc
      install -Dm644 ${./chronyd.service} $root/usr/lib/systemd/system/chronyd.service
    '';
  };
}
