#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
ID="${1:-}"
[[ "$ID" =~ ^[a-zA-Z0-9][a-zA-Z0-9_-]{1,30}$ ]] || { echo "Uso: $0 <id-do-usuario>"; exit 2; }
command -v tailscale >/dev/null 2>&1 || { echo "Instale Tailscale no HOST Linux primeiro: https://tailscale.com/download/linux"; exit 1; }
tailscale status >/dev/null 2>&1 || { echo "Faça login no Tailscale do HOST: sudo tailscale up"; exit 1; }
ENV_FILE="$ROOT/instances/$ID/.env"
[[ -f "$ENV_FILE" ]] || { echo "Instância não encontrada: $ID"; exit 1; }
RDP_PORT="$(awk -F= '$1=="RDP_PORT"{print $2}' "$ENV_FILE")"
[[ "$RDP_PORT" =~ ^[0-9]+$ ]] || { echo "RDP_PORT inválida"; exit 1; }
sudo tailscale serve --bg --tcp="$RDP_PORT" "tcp://127.0.0.1:$RDP_PORT"
IP="$(tailscale ip -4 | head -n1)"
echo
echo "Conexão privada ASTRA CORE pronta."
echo "No Windows App, adicione PC: $IP:$RDP_PORT"
echo "O dispositivo cliente também precisa estar conectado à mesma tailnet."
echo "Apenas TCP é encaminhado; o RDP usa TCP como fallback."
