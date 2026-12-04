#!/usr/bin/env bash
# Create the local KVM VM from the official Ubuntu 24.04 cloud image.
# Usage: kvm/create-vm.sh   (run from the repository root)
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=kvm/config.env
source "$SCRIPT_DIR/config.env"

CACHE_DIR="${HOME}/.cache/afya-kvm"            # downloads live outside the repo
POOL_DIR=/var/lib/libvirt/images               # libvirt's default image location
BASE="$POOL_DIR/$IMAGE_FILE"
DISK="$POOL_DIR/${VM_NAME}.qcow2"
SEED="$POOL_DIR/${VM_NAME}-seed.iso"
SSH_PUB="${SSH_PUB:-$HOME/.ssh/id_ed25519.pub}"

[[ -r "$SSH_PUB" ]] || { echo "No SSH public key at $SSH_PUB (create one with ssh-keygen -t ed25519)"; exit 1; }
if virsh dominfo "$VM_NAME" >/dev/null 2>&1; then
  echo "VM $VM_NAME already exists. Remove it first with kvm/destroy-vm.sh"; exit 1
fi

# 1. Download the image and its checksum list; verify signature and checksum.
mkdir -p "$CACHE_DIR"
cd "$CACHE_DIR"
curl -fsSLO "$IMAGE_URL_BASE/SHA256SUMS"
curl -fsSLO "$IMAGE_URL_BASE/SHA256SUMS.gpg"
KEYRING=/usr/share/keyrings/ubuntu-cloudimage-keyring.gpg
if [[ -r "$KEYRING" ]]; then
  gpgv --keyring "$KEYRING" SHA256SUMS.gpg SHA256SUMS
else
  echo "WARNING: $KEYRING not found; checksum list signature NOT verified"
fi
EXPECTED="$(awk -v f="$IMAGE_FILE" '$2 == f || $2 == "*" f {print $1}' SHA256SUMS)"
[[ -n "$EXPECTED" ]] || { echo "$IMAGE_FILE is not listed in SHA256SUMS"; exit 1; }
if [[ -f "$IMAGE_FILE" ]] && echo "$EXPECTED  $IMAGE_FILE" | sha256sum -c --status -; then
  echo "Cached image verified: $IMAGE_FILE"
else
  # Download to a temporary name (resumable, retried), verify, and only then rename.
  # A partial or corrupt file can therefore never be mistaken for a good cached image.
  rm -f "$IMAGE_FILE"
  curl -fL --retry 5 --retry-delay 5 -C - --progress-bar \
    -o "$IMAGE_FILE.part" "$IMAGE_URL_BASE/$IMAGE_FILE"
  if ! echo "$EXPECTED  $IMAGE_FILE.part" | sha256sum -c -; then
    rm -f "$IMAGE_FILE.part"
    echo "Checksum mismatch: partial file removed. Re-run to download again."
    exit 1
  fi
  mv "$IMAGE_FILE.part" "$IMAGE_FILE"
fi

# 2. Thin-provisioned copy-on-write disk on top of the read-only base image.
sudo install -m 0644 "$IMAGE_FILE" "$BASE"
sudo qemu-img create -q -f qcow2 -F qcow2 -b "$BASE" "$DISK" "${DISK_GB}G"

# 3. cloud-init seed: user-data with this host's SSH public key, plus meta-data.
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
sed "s|__SSH_KEY__|$(cat "$SSH_PUB")|" "$SCRIPT_DIR/user-data.tpl.yaml" > "$WORK/user-data"
printf 'instance-id: %s\nlocal-hostname: %s\n' "$VM_NAME" "$VM_NAME" > "$WORK/meta-data"
cloud-localds "$WORK/seed.iso" "$WORK/user-data" "$WORK/meta-data"
sudo install -m 0644 "$WORK/seed.iso" "$SEED"

# 4. Define and boot the VM (virtio disk and network for near-native I/O).
virt-install \
  --name "$VM_NAME" \
  --memory "$RAM_MB" \
  --vcpus "$VCPUS" \
  --cpu host-passthrough \
  --os-variant "$OS_VARIANT" \
  --import \
  --disk "path=$DISK,format=qcow2,bus=virtio" \
  --disk "path=$SEED,device=cdrom" \
  --network network=default,model=virtio \
  --graphics none \
  --noautoconsole

# 5. Wait for an address from libvirt's DHCP server.
echo -n "Waiting for IP"
for _ in $(seq 1 60); do
  IP="$(virsh domifaddr "$VM_NAME" | awk '/ipv4/ {split($4, a, "/"); print a[1]}')"
  [[ -n "$IP" ]] && break
  echo -n "."; sleep 2
done
echo
[[ -n "${IP:-}" ]] || { echo "No IP after 2 minutes; check: virsh console $VM_NAME"; exit 1; }
echo "VM $VM_NAME is up at $IP"
echo "Connect with: ssh ${VM_USER}@${IP}"
