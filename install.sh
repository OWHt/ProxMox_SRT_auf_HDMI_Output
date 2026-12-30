#!/usr/bin/env bash
# Richtet auf einem Debian-/Proxmox-Host die SRT-Ausgabe auf HDMI ein (Sway + mpv).
# Aufruf:  sudo bash install.sh
# Anpassbar, z. B.:  sudo SERVER=10.10.10.2:8890 CAMS=3 MODE=1920x1080@50Hz bash install.sh
set -Eeuo pipefail

SERVER="${SERVER:-10.10.10.2:8890}"                     # SRT-Server (Host:Port)
CAMS="${CAMS:-3}"                                       # Anzahl Kameras
OUTPUTS="${OUTPUTS:-HDMI-A-1 HDMI-A-2 HDMI-A-3}"        # Ausgang je Kamera, in Reihenfolge
LATENCY_US="${LATENCY_US:-50000}"                       # mpv/FFmpeg: Mikrosekunden (50000 = 50 ms)
MODE="${MODE:-}"                                        # leer = Sway wählt selbst
ROOT="${ROOT:-}"                                        # nur für Tests

fail() { printf 'FEHLER: %s\n' "$*" >&2; exit 1; }

[[ -n "$ROOT" || $EUID -eq 0 ]] || fail "Bitte mit sudo ausführen."
if grep -qa "Raspberry Pi" "$ROOT/proc/device-tree/model" 2>/dev/null; then
    fail "Das ist ein Raspberry Pi. Dieses Skript ist fuer den HDMI-Host; fuer den Pi: install.sh im Hauptordner."
fi
[[ "$CAMS" =~ ^[1-9]$ ]] || fail "CAMS muss 1 bis 9 sein."
read -r -a OUT <<<"$OUTPUTS"
(( ${#OUT[@]} >= CAMS )) || fail "Für $CAMS Kameras fehlen Einträge in OUTPUTS."

UNITS="$ROOT/etc/systemd/system"
CONF="$ROOT/etc/sway-hdmi.conf"
STAMP="$(date +%Y%m%d-%H%M%S)"
backup() { if [[ -e "$1" ]]; then cp -a "$1" "$1.bak-$STAMP"; fi; }

# --no-remove: bricht ab, falls apt dafür Pakete (z. B. von Proxmox) entfernen wollte
apt-get update
apt-get install -y --no-install-recommends --no-remove sway seatd mpv

mkdir -p "$UNITS"
for ((i = 1; i <= CAMS; i++)); do
    systemctl stop "srt-hdmi$i.service" 2>/dev/null || true
done

backup "$CONF"
{
    printf 'xwayland disable\ndefault_border none\nseat * hide_cursor 1000\n\n'
    [[ -z "$MODE" ]] || printf 'output * mode %s\n\n' "$MODE"
    for ((i = 1; i <= CAMS; i++)); do
        printf 'workspace %d output %s\n' "$i" "${OUT[i-1]}"
        printf 'for_window [app_id="cam%d"] move container to workspace number %d, fullscreen enable\n' "$i" "$i"
    done
} >"$CONF"

backup "$UNITS/sway-hdmi.service"
cat >"$UNITS/sway-hdmi.service" <<'UNIT'
[Unit]
Description=Sway fuer SRT HDMI-Ausgabe
After=seatd.service
Requires=seatd.service

[Service]
RuntimeDirectory=sway-hdmi
RuntimeDirectoryMode=0700
Environment=XDG_RUNTIME_DIR=/run/sway-hdmi
Environment=LIBSEAT_BACKEND=seatd
Environment=WLR_LIBINPUT_NO_DEVICES=1
ExecStart=/usr/bin/sway -c /etc/sway-hdmi.conf
Restart=always
RestartSec=2

[Install]
WantedBy=multi-user.target
UNIT

for ((i = 1; i <= CAMS; i++)); do
    unit="$UNITS/srt-hdmi$i.service"
    backup "$unit"
    cat >"$unit" <<UNIT
[Unit]
Description=SRT ${OUT[i-1]} (cam$i)
After=network-online.target sway-hdmi.service
Wants=network-online.target sway-hdmi.service
StartLimitIntervalSec=0

[Service]
Type=simple
Environment=XDG_RUNTIME_DIR=/run/sway-hdmi
Environment=WAYLAND_DISPLAY=wayland-1
ExecStart=/usr/bin/mpv --vo=gpu --gpu-context=wayland --wayland-app-id=cam$i --hwdec=no --fs --no-osc --no-input-default-bindings --profile=low-latency --no-cache --demuxer-lavf-o=fflags=+nobuffer+discardcorrupt --demuxer-lavf-analyzeduration=0.2 --demuxer-lavf-probesize=32768 --network-timeout=5 --untimed srt://$SERVER?mode=caller&streamid=read:cam$i&pkt_size=1316&latency=$LATENCY_US
Restart=always
RestartSec=2

[Install]
WantedBy=multi-user.target
UNIT
done

systemctl daemon-reload
systemctl enable --now seatd.service
systemctl enable sway-hdmi.service
systemctl restart sway-hdmi.service
for ((i = 1; i <= CAMS; i++)); do
    systemctl enable "srt-hdmi$i.service"
    systemctl restart "srt-hdmi$i.service"
done
printf '\nFertig. Prüfen mit: systemctl status sway-hdmi srt-hdmi1 --no-pager\n'
