<p align="center">
  <img src="assets/logo.png" alt="MediaCapacitarr" width="360">
</p>

<h1 align="center">MediaCapacitarr</h1>

<p align="center"><em>Great Scott! Powering your media universe.</em></p>

Documentation et fichiers de configuration d'un serveur multimédia domestique
auto-hébergé : la suite *arr (Prowlarr, Sonarr, Radarr, Lidarr, Bazarr), qBittorrent
derrière un VPN (gluetun + Surfshark), Jellyfin et Seerr, un stockage sur NAS
Synology (NFS) et un reverse proxy / WAF (BunkerWeb) devant un site public.

Ce dépôt est le journal d'une installation réelle, rejouée depuis zéro dans l'ordre
d'une installation propre. Chaque étape est un commit, et chaque document décrit
l'objectif, les commandes, la vérification, **et les pièges réellement rencontrés**.

> **Les fichiers de ce dépôt ne contiennent aucun secret.** Clés WireGuard, jetons,
> mots de passe et adresses publiques sont remplacés par des variables ou des
> exemples (`app.example.com`, `<ADRESSE_MAC>`…). Les vrais fichiers `.env` et
> `config.toml` sont ignorés par git (voir `.gitignore`).

## Architecture

```mermaid
flowchart LR
  Internet((Internet)) -->|80/443| BW[BunkerWeb<br/>WAF + reverse proxy]
  BW --> Site[Application web<br/>port 8000 de l'hôte]

  subgraph VPN["Réseau de gluetun (tunnel Surfshark)"]
    G[gluetun] --- Q[qBittorrent]
    G --- P[Prowlarr]
  end

  S[Sonarr / Radarr / Lidarr] -->|gluetun:8085| Q
  P -->|IP de l'hôte:port| S
  S --> NAS[(NAS Synology<br/>NFS /srv/data)]
  Q --> NAS
  J[Jellyfin] --> NAS
  R[Seerr] --> S
  UI[Interface gluetun<br/>Gluetarr] -->|API de contrôle :8000| G
```

Principes retenus :

- **Un seul partage NFS `data`** pour les torrents et les médias, afin que les imports
  se fassent en *hardlink* (aucune copie, aucun espace doublé).
- **Les configurations restent sur le disque local** (SQLite ne supporte pas bien NFS).
- **Tout le trafic de téléchargement et d'indexation passe par le VPN** (kill switch
  de gluetun) grâce à `network_mode: service:gluetun`.
- **Aucune application web ne reçoit l'accès au socket Docker.**

## Prérequis

- Un serveur Ubuntu LTS avec Docker et Docker Compose v2.
- Un NAS Synology (DSM) avec un volume et le service NFS.
- Un abonnement VPN compatible gluetun avec WireGuard (ici Surfshark).
- Une box dont on sait configurer les redirections de ports (pour le site public).

## Démarrage rapide (installation neuve)

Suivre les documents dans l'ordre ci-dessous. En résumé, une fois Docker, le réseau et le
montage NFS prêts :

```bash
cd stacks/arr
cp .env.example .env && chmod 600 .env          # renseigner la clé WireGuard, LAN_IP, etc.
mkdir -p gluetun qbittorrent prowlarr sonarr radarr lidarr bazarr jellyfin/config jellyfin/cache seerr gluetun-auth
sudo chown 1000:1000 seerr
docker compose config -q && docker compose up -d
../../scripts/check-stack.sh
```

## Structure du dépôt

```
docs/                      une page par étape, plus le dépannage
stacks/arr/                compose, .env.example, gluetun-auth/config.toml.example
stacks/bunkerweb/          compose et .env.example de BunkerWeb
system/                    exemples de fstab, de netplan et de dépendance de Docker
scripts/                   vpn-pays.sh (pays par défaut), check-stack.sh (vérifications)
```

L'interface de supervision et de changement de pays est dans un dépôt séparé :
[Back2CodeLabs/Gluetarr](https://github.com/Back2CodeLabs/Gluetarr).

## État de validation (honnêteté)

- **Constaté sur le serveur** : toutes les commandes et réglages décrits dans les documents,
  tels qu'exécutés pendant l'installation (y compris les incidents du dépannage).
- **Écrit pour ce dépôt, pas exécuté tel quel** : les fichiers `compose.yaml` ont été
  reconstruits à partir de la stack en production, avec deux différences, **non testées sur
  le serveur** : les ports publiés sont liés à `${LAN_IP}` (la stack en production les
  publiait sur toutes les interfaces), et les valeurs locales passent par des variables.
  Les deux compose passent `docker compose config -q` avec les `.env.example` (vérifié hors
  du serveur, ce qui valide la syntaxe et les variables, pas le fonctionnement). Faire
  `docker compose config -q` avec le vrai `.env` avant tout `up`.
- **Comparé à la stack en service (13 décembre 2026), sans `up`** : le compose arr du dépôt,
  résolu avec le `.env` du serveur, ne diffère de la stack en service que par les
  changements voulus (ports liés à `LAN_IP`, images figées, sous-réseau Docker fixé, Jellyfin
  hors root, `restart: true`, `VPN_CONTROLS`). Ces changements eux-mêmes n'ont **pas encore été
  appliqués** sur le serveur (procédure : [doc 12](docs/12-exploitation.md)), ni `--wait`
  dans `vpn-pays.sh`.
- **Exécuté sur le serveur le 13 décembre 2026** : `scripts/check-stack.sh` (toutes les
  vérifications passent), et l'interface gluetun corrigée (plus aucun secret transmis).
- Le compose de BunkerWeb est reconstitué d'après la documentation de la version 1.6.17 ;
  ses images sont figées sur les condensats en service.

## Licence

MediaCapacitarr est publié sous licence **GNU Affero General Public License v3.0**
(voir [`LICENSE`](LICENSE)). Les composants tiers cités (gluetun, BunkerWeb, les
applications *arr, etc.) gardent leurs propres licences ; l'interface de supervision est dans
le dépôt séparé Gluetarr, dérivé d'un projet MIT dont la mention est conservée.
