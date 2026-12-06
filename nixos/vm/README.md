# Update the existing VM

From this directory, rebuild the image on the host while the VM is shut down.

```sh
./build-vm.sh
sudo systemctl start libvirtd
virsh -c qemu:///system edit nixos-vm
```

In the editor, copy the `<kernel>`, `<initrd>`, and `<cmdline>` values
from `result-vm/virt-manager.xml`. Copy the VirtIO-FS `<binary path>`
as well. Keep the existing disk source pointing to
`/var/lib/libvirt/images/nixos-vm.qcow2`. That disk holds the guest's data.
Copying the generated QCOW2 over it would erase those changes.

```sh
virsh -c qemu:///system start nixos-vm
virt-manager -c qemu:///system --show-domain-console nixos-vm
```

Keep the `result-vm` link so Nix garbage collection retains the system
referenced by libvirt. For a first install, see the [import instructions](../README.md#vm).
