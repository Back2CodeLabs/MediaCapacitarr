#!/usr/bin/env bash
# Vérifications de santé de la stack (lecture seule, ne modifie rien).
# Usage : scripts/check-stack.sh        (code de sortie 1 si au moins une vérification échoue)
set -u

STACK_DIR="${STACK_DIR:-$(cd "$(dirname "$0")/../stacks/arr" && pwd)}"
env_val() { grep -E "^$1=" "$STACK_DIR/.env" 2>/dev/null | head -n1 | cut -d= -f2-; }
# Priorité : variable d'environnement, puis .env, puis valeur par défaut
# (ex. LAN_IP=192.168.1.117 scripts/check-stack.sh si le .env ne la définit pas).
LAN_IP="${LAN_IP:-$(env_val LAN_IP)}"; LAN_IP="${LAN_IP:-127.0.0.1}"
DATA_DIR="${DATA_DIR:-$(env_val DATA_DIR)}"; DATA_DIR="${DATA_DIR:-/srv/data}"

fails=0
ok() { printf '  [ OK ] %s\n' "$1"; }
ko() { printf '  [FAIL] %s\n' "$1"; fails=$((fails + 1)); }

echo "== Système"
[ "$(systemctl is-active docker 2>/dev/null)" = "active" ] && ok "docker actif" || ko "docker n'est pas actif"
# Disque système : Docker y range images, conteneurs et journaux (/var/lib/docker). Avec LVM,
# Ubuntu n'alloue qu'une partie du disque à / : voir docs/01-docker.md.
docker_root="$(docker info -f '{{.DockerRootDir}}' 2>/dev/null)"; docker_root="${docker_root:-/var/lib/docker}"
root_used="$(df --output=pcent "$docker_root" 2>/dev/null | tail -n1 | tr -dc '0-9')"
root_free="$(df -h --output=avail "$docker_root" 2>/dev/null | tail -n1 | tr -d ' ')"
if [ -z "$root_used" ]; then ko "espace du disque système illisible ($docker_root)"
elif [ "$root_used" -ge 85 ]; then ko "disque système utilisé à ${root_used} % (${root_free} libres) : nettoyer ou agrandir le volume LVM (doc 1)"
else ok "disque système : ${root_used} % utilisé (${root_free} libres)"; fi
# Avec x-systemd.automount, `mountpoint` voit le point autofs même si le NAS est absent :
# accéder au dossier déclenche le montage, puis findmnt exige un vrai montage NFS.
timeout 35 ls "$DATA_DIR" >/dev/null 2>&1
if findmnt -n -t nfs,nfs4 -M "$DATA_DIR" >/dev/null 2>&1; then
  ok "$DATA_DIR est monté (NFS)"
  used="$(timeout 8 df --output=pcent "$DATA_DIR" 2>/dev/null | tail -n1 | tr -dc '0-9')"
  if [ -z "$used" ]; then ko "espace du volume illisible (df sans réponse)"
  elif [ "$used" -ge 90 ]; then ko "espace du volume utilisé à ${used} % (garder 15 à 20 % libres)"
  else ok "espace du volume : ${used} % utilisé"; fi
else
  ko "$DATA_DIR n'est pas monté en NFS (NAS éteint, refus d'accès ou réseau)"
fi

echo "== Conteneurs"
for c in gluetun qbittorrent prowlarr sonarr radarr lidarr bazarr jellyfin seerr gluetun-webui; do
  state="$(docker inspect -f '{{.State.Status}}' "$c" 2>/dev/null || echo absent)"
  health="$(docker inspect -f '{{if .State.Health}}{{.State.Health.Status}}{{end}}' "$c" 2>/dev/null || true)"
  if [ "$state" = "running" ] && { [ -z "$health" ] || [ "$health" = "healthy" ]; }; then ok "$c ($state${health:+, $health})"; else ko "$c : $state ${health}"; fi
done

echo "== VPN : la même IP de sortie pour gluetun, qBittorrent et Prowlarr"
ip_of() { docker exec "$1" sh -c 'wget -qO- --timeout=8 https://api.country.is 2>/dev/null || curl -s -m 8 https://api.country.is' 2>/dev/null | sed -n 's/.*"ip":"\([^"]*\)".*/\1/p'; }
g="$(ip_of gluetun)"; q="$(ip_of qbittorrent)"; p="$(ip_of prowlarr)"
if [ -n "$g" ] && [ "$g" = "$q" ] && [ "$g" = "$p" ]; then ok "IP de sortie identique : $g"; else ko "IP différentes ou absentes (gluetun=${g:-?} qbittorrent=${q:-?} prowlarr=${p:-?}) : docker compose up -d --force-recreate qbittorrent prowlarr"; fi

echo "== Interfaces web (${LAN_IP})"
for e in "qBittorrent:8085" "Prowlarr:9696" "Sonarr:8989" "Radarr:7878" "Lidarr:8686" "Bazarr:6767" "Jellyfin:8096" "Seerr:5055" "Interface-gluetun:3000"; do
  code="$(curl -s -o /dev/null -m 8 -w '%{http_code}' "http://${LAN_IP}:${e##*:}/" 2>/dev/null || true)"
  case "$code" in 2*|3*|401) ok "${e%%:*} ($code)";; *) ko "${e%%:*} (${code:-000})";; esac
done

echo "== Interface gluetun : aucun secret transmis au navigateur"
# Gluetun renvoie sa clé WireGuard dans /v1/vpn/settings ; Gluetarr doit la filtrer (doc 8).
body="$(curl -s -m 15 "http://${LAN_IP}:3000/api/1/health" 2>/dev/null || true)"
if [ -z "$body" ]; then
  ko "interface gluetun sans réponse"
elif printf '%s' "$body" | grep -qE '"(private_key|pre_shared_key|password)"'; then
  ko "l'interface transmet des secrets de gluetun : mettre à jour Gluetarr, puis changer la clé WireGuard"
else
  ok "aucune clé ni mot de passe dans /api/1/health"
fi

echo
if [ "$fails" -eq 0 ]; then echo "Tout est en ordre."; else echo "$fails vérification(s) en échec."; exit 1; fi
