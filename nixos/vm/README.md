`# Rebuilding replaces the result-vm symlink. Old images stay until Nix garbage collection.`

```sh
./build-vm.sh
sudo systemctl start libvirtd
# Shut down the VM first. This overwrites its disk and erases guest changes.
sudo rsync --progress --chmod=u+w result-vm/*.qcow2 /var/lib/libvirt/images/nixos-vm.qcow2
virsh -c qemu:///system define --validate result-vm/virt-manager.xml
virsh -c qemu:///system start nixos-vm
virt-manager -c qemu:///system --show-domain-console nixos-vm
```
