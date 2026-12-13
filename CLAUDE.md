# CLAUDE.md

Ce dépôt documente un serveur multimédia domestique réel (Ubuntu + Docker + NAS Synology en NFS).
Ce n'est pas une application : c'est **une documentation pas à pas** (`docs/`) accompagnée des
fichiers de configuration qu'elle décrit (`stacks/`, `system/`, `scripts/`). Tout est rédigé en
**français**. Le dépôt est édité sur un poste Windows mais les fichiers sont **exécutés sur le
serveur Ubuntu** (accès SSH : voir « Serveur » ci-dessous).

## Carte du dépôt

| Chemin | Rôle |
|---|---|
| `docs/01-…` à `docs/13-…` | une page par étape, dans l'ordre d'une installation neuve ; `13-reste-a-faire.md` = backlog |
| `docs/depannage.md` | incidents réellement rencontrés (tableaux Symptôme / Cause / Solution) |
| `stacks/arr/compose.yaml` | gluetun (VPN Surfshark/WireGuard), qBittorrent, Prowlarr, Sonarr, Radarr, Lidarr, Bazarr, Jellyfin, Seerr, gluetun-webui |
| `stacks/arr/gluetun-auth/config.toml.example` | rôle de l'API de contrôle de gluetun (port 8000) |
| `stacks/bunkerweb/compose.yaml` | BunkerWeb 1.6.17 (WAF + reverse proxy, mode autoconf) devant le site public |
| `stacks/arr/compose.tailscale.yaml` | surcouche optionnelle : publie aussi les interfaces sur `TAILSCALE_IP` (via `COMPOSE_FILE`) |
| `system/` | exemples fstab (NFS), netplan (IP fixe), override systemd de Docker, sysctl `ip_nonlocal_bind` (Tailscale) |
| `scripts/check-stack.sh` | vérifications en lecture seule (code 1 si échec) |
| `scripts/vpn-pays.sh` | change `VPN_COUNTRY` dans `.env` puis recrée gluetun et ses dépendants |

L'interface web de gluetun (image `gluetun-webui-local:country`) vient d'un **dépôt séparé**,
`Back2CodeLabs/Gluetarr` : ne pas chercher son code ici.

## Règles absolues

- **Aucun secret dans le dépôt.** Clés WireGuard, jetons, clés d'API, mots de passe, IP publiques
  et adresses MAC sont remplacés par des variables ou des valeurs d'exemple (`app.example.com`,
  `<ADRESSE_MAC_ETHERNET>`, `<IP_PUBLIQUE>`, `<tracker>`). Les vrais `.env` et `config.toml` sont
  ignorés par `.gitignore`. Tout nouveau réglage sensible passe par une variable ajoutée au
  `.env.example` correspondant, avec un commentaire et une valeur vide.
  Les IP privées du LAN (`192.168.1.117` serveur, `192.168.1.215` NAS, `192.168.1.254` box) sont
  volontairement conservées comme exemples.
- **Honnêteté sur ce qui a été testé.** La documentation distingue ce qui a été *constaté sur le
  serveur* de ce qui a été *écrit sans être exécuté* (voir « État de validation » du README).
  Toute modification non exécutée sur le serveur doit être signalée comme telle, dans le doc
  concerné et dans le README si elle change cet état. Ne jamais présenter une commande ou un
  résultat comme vérifié s'il ne l'a pas été.
- **Pas d'accès au socket Docker pour une application web.** C'est une décision documentée
  (`docs/11-securite.md`). Le seul proxy de socket (BunkerWeb) n'a que `CONTAINERS=1`.
  Ne pas proposer d'outil qui exige plus.
- **Fins de ligne LF** pour tous les fichiers (`core.autocrlf=false`, pas de `.gitattributes`) :
  les scripts `.sh` et les compose sont exécutés sous Linux. Ne pas introduire de CRLF.

## Invariants techniques de la stack arr

Ces points expliquent des choix qui peuvent sembler arbitraires ; les casser provoque des pannes
déjà rencontrées (voir `docs/depannage.md`).

- `qbittorrent` et `prowlarr` sont en `network_mode: service:gluetun` : ils n'ont **ni `ports` ni
  nom réseau propre**. C'est gluetun qui publie leurs ports, et chaque port doit aussi figurer dans
  `FIREWALL_INPUT_PORTS`. Les autres applications les joignent via `gluetun:8085` / `gluetun:9696`,
  jamais `prowlarr:9696`.
- `WEBUI_PORT` de qBittorrent = port publié (`8085:8085`), sinon `401 Unauthorized`.
- **Un seul partage `${DATA_DIR}` (`/srv/data`)** monté en `/data` dans les *arr (qBittorrent n'en
  voit que `/data/torrents`) : condition des imports par hardlink. Garder des chemins cohérents.
- Les dossiers de **configuration restent sur le disque local** (`./sonarr`, etc.), jamais sur NFS
  (SQLite).
- Recréer gluetun impose de recréer `qbittorrent prowlarr gluetun-webui`. Le pays revient alors à
  `VPN_COUNTRY`.
- Les ports publiés sont liés à `${LAN_IP:-127.0.0.1}` (jamais `0.0.0.0`). Côté BunkerWeb,
  `LAN_IP` est obligatoire (`:?`).
- `gluetun-auth/config.toml` : gluetun **refuse de démarrer** si une route n'existe pas dans sa
  version. Seule route d'écriture autorisée : `PUT /v1/vpn/settings`.
- Images **figées par condensat** (`nom:version@sha256:…`) dans les deux stacks : pour en mettre
  une à jour, changer la version et le condensat ensemble (procédure : doc 12). Jellyfin n'a
  pas d'étiquette de version utile : `latest@sha256:…` avec la version en commentaire.
- Chaque service de la stack arr porte `logging: *logging` (ancre `x-logging`) : à reprendre
  pour tout nouveau service.
- Un port ajouté dans `compose.yaml` qui doit être joignable par Tailscale doit aussi être
  ajouté dans `compose.tailscale.yaml` (jamais l'interface gluetun, sans authentification).

## Vérifier une modification

Depuis ce poste (Docker Desktop est installé ; la commande ne nécessite pas le serveur) :

```bash
cd stacks/arr       && docker compose --env-file .env.example config -q
cd stacks/bunkerweb && docker compose --env-file .env.example config -q
for f in scripts/*.sh; do bash -n "$f" && echo "$f OK"; done
```

Cela valide la syntaxe et l'interpolation, pas le fonctionnement. Ni `shellcheck` ni `yamllint`
ne sont installés. Ne jamais lancer `docker compose up` ni les scripts ici : ils visent le serveur.

## Serveur

- Accès, emplacements et constats propres au serveur réel : **`CLAUDE.local.md`** (non
  versionné). Ne jamais recopier dans un fichier commité un nom d'utilisateur, un chemin de clé,
  un nom d'hôte, l'organisation des dossiers du serveur ni la liste des services installés hors
  de ce dépôt : le dépôt est public.
- **Lecture seule par défaut** (`docker ps`, `inspect`, `logs`, `config`,
  `scripts/check-stack.sh`). Toute action qui recrée gluetun, qBittorrent ou Prowlarr coupe le
  VPN et les téléchargements, et un `down` coupe toute la stack : demander d'abord. Avant de
  modifier un fichier en service, en faire une copie datée. Ne jamais afficher le contenu du
  `.env` ni de `gluetun-auth/config.toml`.
- Recréer seulement l'interface gluetun ne coupe rien :
  `docker compose up -d --no-deps --force-recreate --wait gluetun-webui`.

## Conventions de la documentation

- Chaque page d'étape : titre `# N. Sujet`, un **Objectif** en gras, un lien vers le fichier
  concerné, puis selon le cas *Principe*, *Mise en place* (bloc `bash`), *Vérification*,
  et **« Pièges rencontrés »** sous forme de tableau `| Symptôme | Cause | Solution |`.
- Un incident ajouté à une page est aussi reporté dans `docs/depannage.md`, avec un lien vers la page.
- Liens relatifs entre documents (`[doc 6](06-arr.md)`, `../stacks/arr/compose.yaml`).
- Chemins de menus des interfaces en gras avec des flèches : **Settings → Apps**.
- Les commentaires des fichiers compose, `.env.example` et scripts sont en français et expliquent
  le *pourquoi* (souvent en renvoyant au document concerné).
- Les scripts shell : `#!/usr/bin/env bash`, `set -euo pipefail` (ou `set -u` pour un script de
  vérification qui doit aller au bout), messages en français, code de sortie non nul en cas d'échec.
- Quand un point du backlog est traité, mettre à jour `docs/13-reste-a-faire.md`.

## Git

- Identité et signature GPG configurées localement (comme le dépôt `Yomi`) : les commits sont
  signés automatiquement, ne pas désactiver la signature.
- Messages de commit en français, style conventionnel avec le numéro d'étape en portée :
  `feat(05): …`, `docs(04): …`, `docs(12,13): …`, `docs: …`, `chore: …`.
  `feat` quand un fichier de configuration ou un script change, `docs` pour la documentation seule.
- Branche principale : `main`. Ne committer ou pousser que sur demande.
- Licence AGPL-3.0.
