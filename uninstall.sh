#!/usr/bin/env bash
# Entfernt Dienste und Sway-Config. Pakete und Sicherungen (*.bak-*) bleiben erhalten.
set -euo pipefail
[[ $EUID -eq 0 ]] || { echo "Bitte mit sudo ausführen." >&2; exit 1; }
for unit in /etc/systemd/system/srt-hdmi[1-9].service /etc/systemd/system/sway-hdmi.service; do
    [[ -e "$unit" ]] || continue
    systemctl disable --now "$(basename "$unit")"
    rm "$unit"
done
rm -f /etc/sway-hdmi.conf
systemctl daemon-reload
echo "Entfernt. seatd ist noch aktiv."
