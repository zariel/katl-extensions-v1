# chrony

chrony 4.x from nixpkgs, statically linked, with `chronyd.service`. It
replaces systemd-timesyncd, which forgets its frequency correction at every
boot. chronyd keeps its drift file in `/var/lib/chrony`, which persists across
KatlOS generations.

`chronyd.service` runs as a dynamic user with only `CAP_SYS_TIME` and
conflicts with `systemd-timesyncd.service`. It reads `/etc/chrony.conf`, which
the operator supplies. chronyd cannot bind ports below 1024, so the
configuration must disable the NTP and command ports; `chronyc` reaches the
daemon through `/run/chrony/chronyd.sock`. The static build uses the process
UID and GID when launched unprivileged, so chronyd can use the runtime
directory that systemd owns on behalf of the dynamic user.

```
server 192.0.2.1 iburst minpoll 4 maxpoll 6
driftfile /var/lib/chrony/drift
makestep 0.1 3
rtcsync
port 0
cmdport 0
```

```yaml
spec:
  defaults:
    systemExtensions:
      - bundle: ghcr.io/zariel/katl-extensions-v1/chrony:VERSION-katl.N@sha256:DIGEST
        configuration:
          files:
            - path: /etc/chrony.conf
              source: chrony.conf
        units:
          - name: chronyd.service
            enable: true
    hostConfiguration:
      maskedUnits:
        - systemd-timesyncd.service
```

The extension needs the next boot; check `chronyc sources` on the node
afterwards.
