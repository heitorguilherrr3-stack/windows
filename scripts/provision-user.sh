#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
ID="${1:-}"
if [[ ! "$ID" =~ ^[a-zA-Z0-9][a-zA-Z0-9_-]{1,30}$ ]]; then
  echo "Uso: $0 <id-do-usuario>"
  exit 2
fi
command -v docker >/dev/null 2>&1 && docker compose version >/dev/null 2>&1 || { echo "Docker Engine + Compose v2 obrigatórios."; exit 1; }
[[ -e /dev/kvm ]] || { echo "ERRO: /dev/kvm não existe. É necessário host Linux com KVM."; exit 1; }

DIR="$ROOT/instances/$ID"
[[ ! -e "$DIR/.env" ]] || { echo "Instância '$ID' já existe."; exit 1; }

read -r -p "Usuário Windows [AstraCore]: " WINUSER
WINUSER="${WINUSER:-AstraCore}"
read -r -s -p "Senha do Windows: " WINPASS; echo
[[ ${#WINPASS} -ge 8 ]] || { echo "A senha precisa ter ao menos 8 caracteres."; exit 1; }
read -r -p "RAM [8G]: " RAM; RAM="${RAM:-8G}"
read -r -p "CPU [4]: " CPU; CPU="${CPU:-4}"
read -r -p "Disco [128G]: " DISK; DISK="${DISK:-128G}"

mkdir -p "$DIR/storage" "$DIR/oem"
WEB=18006; RDP=13389
while ss -ltn 2>/dev/null | grep -qE ":(${WEB}|${RDP})[[:space:]]"; do WEB=$((WEB+1)); RDP=$((RDP+1)); done
HOST="ASTRA-PC-$(printf '%s' "$ID" | tr '[:lower:]' '[:upper:]' | tr -cd 'A-Z0-9-' | cut -c1-12)"

{
  printf 'CONTAINER_NAME=astra-%s\n' "$ID"
  printf 'WINDOWS_USERNAME=%s\n' "$WINUSER"
  printf 'WINDOWS_PASSWORD=%s\n' "$WINPASS"
  printf 'WINDOWS_HOSTNAME=%s\n' "$HOST"
  printf 'RAM_SIZE=%s\nCPU_CORES=%s\nDISK_SIZE=%s\n' "$RAM" "$CPU" "$DISK"
  printf 'WEB_PORT=%s\nRDP_PORT=%s\n' "$WEB" "$RDP"
} > "$DIR/.env"
chmod 600 "$DIR/.env"
cp "$ROOT/compose.instance.yml" "$DIR/compose.yml"

# Dockur runs /oem/install.bat at the end of Windows setup.
cat > "$DIR/oem/install.bat" <<'BAT'
@echo off
setlocal
powershell -NoProfile -ExecutionPolicy Bypass -Command ^
 "$wallpaper='C:\\oem\\wallpaper.jpg'; if (Test-Path $wallpaper) { New-Item -Path 'HKCU:\\Control Panel\\Desktop' -Force | Out-Null; Set-ItemProperty -Path 'HKCU:\\Control Panel\\Desktop' -Name Wallpaper -Value $wallpaper; Set-ItemProperty -Path 'HKCU:\\Control Panel\\Desktop' -Name WallpaperStyle -Value '10'; Set-ItemProperty -Path 'HKCU:\\Control Panel\\Desktop' -Name TileWallpaper -Value '0'; rundll32.exe user32.dll,UpdatePerUserSystemParameters }"
curl.exe -L "https://pkgs.tailscale.com/stable/tailscale-setup-latest-amd64.msi" -o "%TEMP%\tailscale.msi"
if exist "%TEMP%\tailscale.msi" (
  msiexec.exe /i "%TEMP%\tailscale.msi" /qn /norestart
)
endlocal
exit /b 0
BAT

# Use the user's original ASTRA CORE wallpaper if they add it to this exact path.
if [[ -f "$ROOT/assets/astra-core-wallpaper.png" ]]; then
  cp "$ROOT/assets/astra-core-wallpaper.png" "$DIR/oem/wallpaper.png"
fi

(
  cd "$DIR"
  docker compose -p "astra-$ID" up -d
)
unset WINPASS
echo
echo "PC virtual criado: $ID"
echo "Windows user: $WINUSER"
echo "Hostname: $HOST"
echo "Console web local: http://127.0.0.1:$WEB"
echo "RDP local: 127.0.0.1:$RDP"
echo "Tailscale será instalado durante a configuração do Windows; conclua o login da tailnet no Windows."
if [[ ! -f "$ROOT/assets/astra-core-wallpaper.png" ]]; then
  echo "Wallpaper pendente: coloque o arquivo original em assets/astra-core-wallpaper.png antes de criar a VM."
fi
