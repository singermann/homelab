# Home Assistant

Home Assistant OS (HAOS) läuft als eigene VM auf Proxmox. HAOS ist ein fertiges
Appliance-System mit Supervisor und Add-ons und aktualisiert sich selbst.
Deshalb wird es **nicht** mit Ansible verwaltet. Als Code im Repo liegt nur das
Anlegen der VM: `scripts/create-haos-vm.sh`.

## VM

| Punkt | Wert |
|---|---|
| VM-ID | 604 |
| Name | `homeassistant` |
| Ressourcen | 2 Kerne (`--cpu host`), 4 GB RAM, 32 GB Disk |
| Firmware | UEFI (OVMF, q35), Secure Boot aus (`pre-enrolled-keys=0`) |
| Netz | `vmbr0`, gleiches LAN wie die Geräte (Discovery, Matter) |
| Autostart | `--onboot 1` |
| IP | fest per FritzBox, Aufruf `http://homeassistant.fritz.box:8123` |

## Anlegen

Auf `root@pve`:
```bash
cd /root/homelab && git pull
bash scripts/create-haos-vm.sh 604
```
Das Skript sucht das neueste **stabile** HAOS-Release, für das es wirklich ein
`haos_ova-*.qcow2.xz` gibt. Hintergrund: Bei der Einrichtung zeigte
`releases/latest` auf 18.5, dort lagen aber noch keine Images (404).
Danach FritzBox: „Immer die gleiche IPv4-Adresse zuweisen“ und das Onboarding im Browser.

Gegenprobe:
```bash
qm config 604 | grep -E 'scsi0|boot|bios|onboot'
qm agent 604 network-get-interfaces | grep '"ip-address"'
```

## Backup

- Eigene NFS-Freigabe `ha-backup` auf dem UGREEN-NAS, nur für die IP der HA-VM freigegeben.
- In HA: Einstellungen → System → Speicher → Netzwerkspeicher `nas_backup` (NFS, Verwendung „Backup“).
- Automatische Backups: täglich, 7 behalten, Ziele `nas_backup` und lokal.
- Der Verschlüsselungsschlüssel liegt im Passwortmanager, **nicht** im Repo.

Stolperfallen:
- Ordnername mit Leerzeichen (`ha backup`) → umbenannt in `ha-backup`.
- Das erste Backup landete nur lokal, weil `nas_backup` nicht als Speicherort angehakt war.

## Matter over Thread

- Kein USB-Funkstick. Border Router ist der Google TV Streamer 4K.
- Ein iPhone bekommt die Thread-Zugangsdaten von Google nicht. Geräte werden deshalb
  **erst in Google Home** eingebunden und dann per Multi-Admin
  („Verknüpfte Matter-Apps und -Dienste“ → Kopplungscode) mit Home Assistant geteilt.
- Voraussetzung: IPv6 im LAN. HA hat eine ULA (`fd..`) und eine Link-Local-Adresse, das reicht.

## Gelernt

- `releases/latest` heißt nicht, dass es schon Downloads gibt. Erst die Assets prüfen.
- `qm disk import` legt die Disk als `unusedN` an. Erst `qm set --scsi0` macht sie zur Boot-Disk.
- Eine Shell-Variable wie `$VER` gilt nur in derselben Sitzung. Im Skript ist das kein Problem.
- NFS-Freigaben je Dienst und je IP trennen. So sieht jeder Dienst nur seinen eigenen Ordner.
