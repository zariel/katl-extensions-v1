# Kata Containers

[Kata Containers](https://katacontainers.io/) as a containerd runtime handler
named `kata`, from the upstream static release.

| Path | Purpose |
| --- | --- |
| `/opt/kata/runtime-rs/bin/containerd-shim-kata-v2` | runtime-rs shim |
| `/opt/kata/bin/qemu-system-x86_64`, `/opt/kata/share/kata-qemu/` | hypervisor and firmware |
| `/opt/kata/libexec/virtiofsd` | shared file system daemon |
| `/opt/kata/share/kata-containers/` | guest kernel and root file system image |
| `/opt/kata/share/defaults/kata-containers/runtime-rs/configuration-qemu-runtime-rs.toml` | runtime configuration |

The confext (`kata-conf.raw`) adds `/etc/containerd/conf.d/50-kata.toml`,
which KatlOS's base containerd configuration already imports.

## Node requirements

KatlOS already provides the rest: KVM, `vhost_vsock` and `vhost_net`, which
load on first use, cgroup v2, and containerd's `conf.d` imports. No host
configuration is needed. The node needs:

- hardware virtualization exposed to it. On bare metal that's VT-x or AMD-V
  enabled in firmware. On a VM it means nested virtualization with a
  host-passthrough CPU. `/dev/kvm` must exist.
- memory for the guests: each Kata pod starts a 2 GiB VM by default.

## Why not the kata-deploy Helm chart

The upstream `kata-deploy` chart installs Kata by writing to the host from a
privileged DaemonSet: binaries under `/opt/kata`, containerd drop-ins under
`/etc/containerd`, and files under `/etc/systemd/system`,
`/etc/modules-load.d` and `/boot`. The KatlOS runtime root is immutable, so
the chart fails with `read-only file system`, and moving its installation
prefix under `/var` only moves the failure to the next fixed path. Install
Kata from this extension instead: KatlOS merges it at boot as part of the
versioned runtime root.

## Use it

1. Install the node without the extension. Install carries extension
   payloads in the configuration bundle, which is capped at 64 MiB
   ([katl#1674](https://github.com/katl-dev/katl/issues/1674)).
2. Add the extension and apply. The node fetches the bundle itself, so the
   registry must have a certificate that the node trusts, from a public CA
   ([katl#1675](https://github.com/katl-dev/katl/issues/1675)).

   ```yaml
   spec:
     defaults:
       systemExtensions:
         - bundle: ghcr.io/zariel/katl-extensions-v1/kata:VERSION-katl.N@sha256:DIGEST
   ```

   ```sh
   katlctl cluster apply --config cluster.yaml
   katlctl node reboot cp-1 --config cluster.yaml
   katlctl system-extension status --config cluster.yaml --node cp-1
   ```

3. Create the RuntimeClass and run a pod with it:

   ```sh
   kubectl apply -f examples/runtimeclass.yaml
   kubectl logs kata-demo     # prints the guest kernel, not the node's
   ```

## Validated

Tested on 2026-12-19 on a one-node katldev world built from katl
`e5684020` (kernel 7.3.9-300.fc45, Kubernetes v1.36.1, Flannel). The
extension merged on the next boot and containerd reported the `kata`
handler. The pod ran under QEMU with virtiofsd, reached the Kubernetes
service and resolved cluster DNS. That bundle came from an earlier build script; this
repository's image holds the same files.
