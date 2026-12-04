#!/usr/bin/env bash
# Remove the local KVM VM, its disk and its cloud-init seed. The cached base image is kept.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=kvm/config.env
source "$SCRIPT_DIR/config.env"

virsh destroy "$VM_NAME" 2>/dev/null || true              # power off if running
virsh undefine "$VM_NAME" --remove-all-storage 2>/dev/null || true
sudo rm -f "/var/lib/libvirt/images/${VM_NAME}-seed.iso"
echo "Removed $VM_NAME"
