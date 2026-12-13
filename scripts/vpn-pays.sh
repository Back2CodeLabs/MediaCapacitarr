#!/usr/bin/env bash
# Fixe le pays PAR DÉFAUT de gluetun (VPN_COUNTRY dans .env) puis recrée gluetun et les
# conteneurs qui partagent son réseau (qBittorrent, Prowlarr).
# Pour un changement à chaud sans recréation, utiliser l'interface web (voir docs/09).
#
# Usage : scripts/vpn-pays.sh Romania
#         scripts/vpn-pays.sh "United Kingdom"
set -euo pipefail

[ $# -eq 1 ] || { echo "Usage : $0 <pays en anglais, tel qu'écrit par gluetun>" >&2; exit 1; }
country="$1"
[[ "$country" =~ ^[A-Za-z][A-Za-z\ .\'-]{1,39}$ ]] || { echo "Nom de pays invalide : $country" >&2; exit 1; }

STACK_DIR="${STACK_DIR:-$(cd "$(dirname "$0")/../stacks/arr" && pwd)}"
cd "$STACK_DIR"
[ -f .env ] || { echo ".env introuvable dans $STACK_DIR" >&2; exit 1; }

if grep -q '^VPN_COUNTRY=' .env; then
  sed -i "s|^VPN_COUNTRY=.*|VPN_COUNTRY=$country|" .env
else
  echo "VPN_COUNTRY=$country" >> .env
fi

echo "Pays par défaut : $country. Recréation de gluetun et de ses dépendants (coupure d'environ une minute)…"
# --wait : rend la main quand les services sont sains (gluetun : tunnel établi),
# au lieu d'une attente fixe trop courte ou trop longue.
if ! docker compose up -d --wait --wait-timeout 180; then
  echo "ATTENTION : services pas tous sains après 3 minutes (docker compose logs gluetun)" >&2
fi
docker compose ps gluetun qbittorrent prowlarr

echo "IP de sortie (doit être identique pour les trois) :"
for c in gluetun qbittorrent; do
  printf '  %-12s ' "$c"; docker exec "$c" wget -qO- --timeout=8 https://api.country.is || echo "ÉCHEC"; echo
done
printf '  %-12s ' prowlarr; docker exec prowlarr curl -s -m 8 https://api.country.is || echo "ÉCHEC"; echo
