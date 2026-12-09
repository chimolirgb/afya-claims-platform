# Bonus: KVM virtual machine

## Approach

- **A local VM with KVM and libvirt on my Ubuntu laptop.** It gives a real Linux server to work against without any cloud cost.
- **Configured on first boot by cloud-init.** A seed ISO built with `cloud-localds` provides the user, SSH key, sudo rule and guest agent, so the VM is ready to manage as soon as it boots, the same way the cloud VM is.
- **A qcow2 overlay on a shared Ubuntu base image.** The base image stays untouched and the overlay stores only the VM's changes, so a new VM takes seconds and very little disk space.
- **The base image is verified before use.** Its signature is checked with `gpgv` and its checksum with SHA-256, so I know it is the genuine Ubuntu image and was not altered.
- **Atomic download.** The image downloads to a `.part` file, is verified, and is only then renamed, so a half-downloaded or corrupted image can never be used.
- **Used as the rehearsal environment.** I developed every Ansible role on this VM and proved it idempotent (a second run reports `changed=0`) before running it against the cloud VM.

## Challenges

- **libvirt permission errors.** After adding my user to the `libvirt` group, commands were still denied until I logged out and back in, because new group membership only applies to new sessions.
