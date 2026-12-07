# NixOS VM

Keep the `result-vm` link so Nix garbage collection retains the system
referenced by libvirt.

## First import

Run these commands from this directory. The disk copy fails if the destination
already exists.

```sh
./build-vm.sh
sudo systemctl start libvirtd
sudo install -d /var/lib/libvirt/images
sudo cp --reflink=auto --update=none-fail --no-preserve=mode \
  result-vm/*.qcow2 /var/lib/libvirt/images/nixos-vm.qcow2
virsh -c qemu:///system define --validate result-vm/virt-manager.xml
```

Open `nixos-vm` in virt-manager under **QEMU/KVM** and start it. The first boot
creates `~/dotfiles` for `ivm`.

The [libvirt template](virt-manager.xml) is sized for IVPC. On another host,
check the vCPU and core counts, memory, and QEMU EGL render node before building.
The guest mounts the host's `/nix/store` read-only over VirtIO-FS.

## Update an existing VM

From this directory, rebuild the image on the host while the VM is shut down.

```sh
./build-vm.sh
sudo systemctl start libvirtd
virsh -c qemu:///system edit nixos-vm
```

In the editor, copy the `<kernel>`, `<initrd>`, and `<cmdline>` values
from `result-vm/virt-manager.xml`. Copy the VirtIO-FS `<binary path>`
as well. Keep the disk source already attached to the VM. You can check its
path with `virsh -c qemu:///system domblklist nixos-vm --inactive`.
Copying the generated QCOW2 over that disk would erase the guest's data.

```sh
virsh -c qemu:///system start nixos-vm
virt-manager -c qemu:///system --show-domain-console nixos-vm
```
