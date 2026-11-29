# 42IoTpt3 VirtualBox appliance

Import `42IoTpt3-share.ova` in VirtualBox using **File → Import Appliance**.
The appliance was exported with VirtualBox 7.2.22 and passed
`VBoxManage import --dry-run`.

## VM configuration

- ARM64 guest; requires an ARM64 host and VirtualBox with ARM guest support
- 4 virtual CPUs and 4096 MB RAM
- 40 GiB dynamically allocated disk
- EFI firmware and NAT networking
- Ubuntu ARM64 with K3s, Docker, and k3d installed
- No k3d cluster was created in the exported state

The VirtualBox guest-profile metadata says Ubuntu 25.04 ARM64, while the
installer ISO used for this VM was Ubuntu 26.04.1 ARM64. The profile is
VirtualBox metadata, not proof of the installed release. Check
`/etc/os-release` inside the guest to confirm it.

The image retains its existing dummy Ubuntu account. Login details are not
stored in this handoff file; obtain them from the image owner. Change the
password before using the VM outside a trusted test environment.

## Verify the download

Keep `42IoTpt3-share.ova.sha256` beside the OVA, then run:

```bash
shasum -a 256 -c 42IoTpt3-share.ova.sha256
```
