#!/usr/bin/env bash
# Legt eine Home-Assistant-OS-VM auf Proxmox an.
# Aufruf auf root@pve:  bash scripts/create-haos-vm.sh [VMID]   (Standard: 604)
#
# Sucht das neueste stabile HAOS-Release, für das es wirklich ein
# haos_ova-*.qcow2.xz gibt ("latest" hat nicht immer schon Images).
set -euo pipefail

VMID="${1:-604}"
NAME="homeassistant"
STORAGE="local-lvm"
BRIDGE="vmbr0"
MEMORY=4096
CORES=2
DISK_SIZE="32G"
IMG_DIR="/var/lib/vz/template"
API="https://api.github.com/repos/home-assistant/operating-system/releases?per_page=10"

# 1. Abbruch, wenn die ID schon belegt ist
if qm status "$VMID" &>/dev/null; then
  echo "FEHLER: VM $VMID existiert bereits." >&2
  exit 1
fi

# 2. Neuestes stabiles Release mit Image finden (rc/beta fallen durch das Muster)
URL=$(curl -fsSL "$API" \
  | grep -oP '"browser_download_url": "\K[^"]*/haos_ova-[0-9.]+\.qcow2\.xz' \
  | head -n1 || true)
if [[ -z "$URL" ]]; then
  echo "FEHLER: Kein haos_ova-*.qcow2.xz in den letzten Releases gefunden." >&2
  exit 1
fi
VER=$(basename "$URL" | sed -E 's/^haos_ova-([0-9.]+)\.qcow2\.xz$/\1/')
IMG="$IMG_DIR/haos_ova-${VER}.qcow2"
echo "HAOS-Version: $VER"

# 3. Image laden (nur falls noch nicht vorhanden)
if [[ ! -f "$IMG" ]]; then
  wget -q --show-progress -O "${IMG}.xz" "$URL"
  unxz "${IMG}.xz"
fi

# 4. VM anlegen: UEFI ohne vorinstallierte Secure-Boot-Schlüssel (Pflicht für HAOS)
qm create "$VMID" --name "$NAME" --memory "$MEMORY" --cores "$CORES" --cpu host \
  --machine q35 --bios ovmf \
  --efidisk0 "${STORAGE}:0,efitype=4m,pre-enrolled-keys=0" \
  --scsihw virtio-scsi-pci --net0 "virtio,bridge=${BRIDGE}" \
  --ostype l26 --agent enabled=1 --onboot 1

# 5. Disk importieren und als Boot-Disk einhängen
qm disk import "$VMID" "$IMG" "$STORAGE"
DISK=$(qm config "$VMID" | awk '/^unused0:/ {print $2}')
if [[ -z "$DISK" ]]; then
  echo "FEHLER: Importierte Disk nicht gefunden (kein unused0)." >&2
  exit 1
fi
qm set "$VMID" --scsi0 "$DISK" --boot order=scsi0
qm resize "$VMID" scsi0 "$DISK_SIZE"

# 6. Starten
qm start "$VMID"
echo "Fertig: VM $VMID ($NAME) läuft mit HAOS $VER."
echo "Nach 5-20 Minuten: http://${NAME}.fritz.box:8123"
