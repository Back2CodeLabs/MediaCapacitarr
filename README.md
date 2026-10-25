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

## Avancement

Chaque ligne est ajoutée par le commit de l'étape correspondante.

1. [Docker](docs/01-docker.md) : moteur, démarrage automatique, PUID/PGID
2. [Réseau](docs/02-reseau.md) : une interface, IP fixe, incident NFS au démarrage
3. [NAS Synology](docs/03-nas-synology.md) : partage unique, règle NFS, espace disque
4. [Montage NFS](docs/04-montage-nfs.md) : fstab, protection du point de montage, dépendance de Docker
5. [gluetun et qBittorrent](docs/05-gluetun-qbittorrent.md) : VPN Surfshark, kill switch, réglages, test de fuite
6. [Prowlarr, Sonarr, Radarr](docs/06-arr.md) : hardlinks, Prowlarr dans le réseau du VPN, URL d'indexeur
7. [Lidarr, Bazarr, Jellyfin, Seerr](docs/07-media.md) : musique, sous-titres, lecture, demandes, test de bout en bout
8. [Supervision de gluetun](docs/08-supervision-gluetun.md) : API de contrôle protégée, jeton ipinfo, interface web
9. [Changer de pays](docs/09-changement-de-pays.md) : bascule à chaud, liste des 100 pays, drapeaux, script du pays par défaut
10. [BunkerWeb](docs/10-bunkerweb.md) : remplacement de Caddy, WAF, Let's Encrypt et piège du port 80
11. [Sécurité](docs/11-securite.md) : ce qui est exposé, tests IPv6, secrets, outils écartés
12. [Exploitation](docs/12-exploitation.md) : vérifications, mises à jour, test de redémarrage, sauvegardes
13. [Reste à faire](docs/13-reste-a-faire.md) : points ouverts
14. [Dépannage](docs/depannage.md) : incidents rencontrés, causes et corrections

## Licence

MediaCapacitarr est publié sous licence **GNU Affero General Public License v3.0**
(voir [`LICENSE`](LICENSE)). Les composants tiers cités (gluetun, BunkerWeb, les
applications *arr, etc.) gardent leurs propres licences ; l'interface de supervision est dans
le dépôt séparé Gluetarr, dérivé d'un projet MIT dont la mention est conservée.
