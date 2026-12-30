# SRT-Ausgabe auf HDMI (Debian-/Proxmox-Host)

`SRT-Server → mpv → Sway → HDMI → ATEM`

Ohne Fenstermanager kann nur ein mpv die Grafikkarte steuern (DRM-Master). Deshalb läuft Sway als einziges
Programm auf der Karte, und jede Kamera ist ein Fenster mit festem Workspace auf ihrem Ausgang.

## Installation

```bash
git clone https://github.com/OWHt/Dynamic-SRT-Puplisher-DSP.git
sudo bash Dynamic-SRT-Puplisher-DSP/proxmox-hdmi/install.sh
```

| Variable | Standard | Bedeutung |
|---|---|---|
| `SERVER` | `10.10.10.2:8890` | SRT-Server |
| `CAMS` | `3` | Anzahl Kameras (`cam1` …) |
| `OUTPUTS` | `HDMI-A-1 HDMI-A-2 HDMI-A-3` | Ausgang je Kamera |
| `LATENCY_US` | `50000` | SRT-Latenz in Mikrosekunden |
| `MODE` | leer | z. B. `1920x1080@50Hz` |

Variablen stehen vor dem Befehl: `sudo CAMS=2 bash install.sh`. Ein erneuter Lauf unterbricht die Ausgabe kurz
und sichert vorhandene Dateien als `*.bak-<Zeitstempel>`.

## Prüfen

```bash
systemctl status sway-hdmi srt-hdmi1 srt-hdmi2 srt-hdmi3 --no-pager
sudo journalctl -u sway-hdmi -b -n 40 --no-pager
sudo sh -c 'SWAYSOCK=$(ls /run/sway-hdmi/sway-ipc.*.sock) swaymsg -t get_outputs'
```

## Entfernen

```bash
sudo bash uninstall.sh
```

## Hinweise

- Das Skript wurde nicht auf einem echten Host ausgeführt. Die Dienste entsprechen der von Hand eingerichteten Version.
- Eine zweite Grafikkarte kann die Anschlussnamen verschieben. Dann `OUTPUTS` anpassen.
