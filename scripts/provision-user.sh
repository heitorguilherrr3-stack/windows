#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
ID="${1:-}"
if [[ ! "$ID" =~ ^[a-zA-Z0-9][a-zA-Z0-9_-]{1,30}$ ]]; then
  echo "Uso: $0 <id-do-usuario>  (2-31 caracteres: letras, números, _ ou -)"
  exit 2
fi
if ! command -v docker >/dev/null 2>&1 || ! docker compose version >/dev/null 2>&1; then
  echo "Docker Engine e Docker Compose v2 são obrigatórios."
  exit 1
fi
if [[ ! -e /dev/kvm ]]; then
  echo "ERRO: /dev/kvm não existe. Use um host Linux com virtualização KVM habilitada."
  exit 1
fi

DIR="$ROOT/instances/$ID"
if [[ -e "$DIR/.env" ]]; then
  echo "A instância '$ID' já existe. Nada foi alterado."
  exit 1
fi

read -r -p "Nome de usuário do Windows [AstraCore]: " WINUSER
WINUSER="${WINUSER:-AstraCore}"
read -r -s -p "Senha do Windows (não será exibida): " WINPASS
echo
if [[ ${#WINPASS} -lt 8 ]]; then echo "Use uma senha com pelo menos 8 caracteres."; exit 1; fi
read -r -p "RAM [8G]: " RAM
RAM="${RAM:-8G}"
read -r -p "Núcleos de CPU [4]: " CPU
CPU="${CPU:-4}"
read -r -p "Disco [128G]: " DISK
DISK="${DISK:-128G}"

mkdir -p "$DIR/storage"
# Allocate a free local port pair for this instance.
WEB=18006
RDP=13389
while ss -ltn 2>/dev/null | grep -qE ":(${WEB}|${RDP})[[:space:]]"; do
  WEB=$((WEB+1)); RDP=$((RDP+1))
done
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

(
  cd "$DIR"
  docker compose -p "astra-$ID" up -d
)
unset WINPASS
echo
echo "Instância criada: $ID"
echo "Hostname: $HOST"
echo "Console web local: http://127.0.0.1:$WEB"
echo "RDP local: 127.0.0.1:$RDP"
echo "Disco persistente: $DIR/storage"
echo "IMPORTANTE: configure Tailscale no host e publique apenas os serviços necessários na tailnet."
