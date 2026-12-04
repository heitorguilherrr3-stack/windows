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

# Dockur copies /oem to C:\\OEM and runs install.bat on first logon.
cat > "$DIR/oem/install.ps1" <<'PS1'
$ErrorActionPreference = 'Continue'
$wallpaper = 'C:\\OEM\\wallpaper.png'
if (Test-Path $wallpaper) {
  Set-ItemProperty -Path 'HKCU:\\Control Panel\\Desktop' -Name Wallpaper -Value $wallpaper
  Set-ItemProperty -Path 'HKCU:\\Control Panel\\Desktop' -Name WallpaperStyle -Value '10'
  Set-ItemProperty -Path 'HKCU:\\Control Panel\\Desktop' -Name TileWallpaper -Value '0'
  rundll32.exe user32.dll,UpdatePerUserSystemParameters
}
$installer = Join-Path $env:TEMP 'tailscale-setup.msi'
try {
  Invoke-WebRequest -Uri 'https://pkgs.tailscale.com/stable/tailscale-setup-latest-amd64.msi' -OutFile $installer
  Start-Process msiexec.exe -ArgumentList @('/i', $installer, '/qn', '/norestart') -Wait
} catch {
  Add-Content -Path 'C:\\OEM\\install.log' -Value "Tailscale install failed: $_"
}
PS1
cat > "$DIR/oem/install.bat" <<'BAT'
@echo off
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "C:\\OEM\\install.ps1" >> "C:\\OEM\\install.log" 2>&1
exit /b 0
BAT

# Exact wallpaper uploaded by the user to this repository branch.
WALLPAPER="$ROOT/assets/file_000000002898820eb5a32db3d44bab60.png"
if [[ -f "$WALLPAPER" ]]; then
  cp "$WALLPAPER" "$DIR/oem/wallpaper.png"
else
  echo "ERRO: wallpaper não encontrado em $WALLPAPER" >&2
  exit 1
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
