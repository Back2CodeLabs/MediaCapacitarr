# 7. Lidarr, Bazarr, Jellyfin, Seerr

**Objectif** : la musique, les sous-titres, la lecture et les demandes des utilisateurs.

Fichier : [`stacks/arr/compose.yaml`](../stacks/arr/compose.yaml).

```bash
cd stacks/arr
mkdir -p lidarr bazarr jellyfin/config jellyfin/cache seerr
sudo chown 1000:1000 seerr                       # Seerr tourne en non-root
mkdir -p /srv/data/media/music /srv/data/torrents/music
docker compose config -q && docker compose up -d
```

## Lidarr

- Root folder : `/data/media/music` ; catégorie qBittorrent `music` (`/data/torrents/music`).
- Client de téléchargement : hôte `gluetun`, port `8085`.
- À déclarer dans Prowlarr (Settings → Apps) avec `http://<IP_SERVEUR>:8686`, comme pour
  Sonarr et Radarr ([doc 6](06-arr.md)), et vérifier l'URL de l'indexeur synchronisé.
- Readarr (livres) n'est pas inclus : le projet est abandonné.

## Bazarr

Liens avec Sonarr et Radarr (adresse `http://<IP_SERVEUR>:<port>` et clé API), langues
souhaitées, fournisseurs de sous-titres.

## Jellyfin

- Le conteneur monte `${DATA_DIR}` en **lecture seule** : il ne peut rien modifier.
- Il tourne sous `${PUID}:${PGID}` (`user:` du compose) et non en root : ses dossiers
  doivent lui appartenir. Sur une installation où il tournait en root, une fois, avant de
  le recréer : `sudo chown -R 1000:1000 jellyfin` (depuis `stacks/arr`).
- Bibliothèques : `/data/media/movies`, `/data/media/tv`, `/data/media/music` ; type
  **Films** pour les films.
- **Radarr/Sonarr/Lidarr → Settings → Connect → Emby/Jellyfin** : hôte `jellyfin`, port
  `8096`, clé API créée dans Jellyfin (Tableau de bord → Avancé → Clés API), cases
  *On Import / On Upgrade / On Rename / On Delete* et **Update Library** cochées. Sans ça,
  un film importé n'apparaît qu'après un scan manuel (le scan automatique ne détecte pas
  toujours les fichiers créés par Radarr sur un montage NFS).

## Seerr

- Settings → Jellyfin (connexion et bibliothèques), puis Settings → Services : Radarr et
  Sonarr (hôte = nom du conteneur, port, clé API, profil de qualité, dossier racine).
- Une demande reste en **Pending** tant qu'un administrateur ne l'a pas **approuvée**
  (sauf approbation automatique pour l'utilisateur) : rien n'arrive alors dans Radarr.
- Pour qu'une demande passe à « disponible » après l'import : le scan Seerr de Jellyfin
  doit trouver le film (Settings → Jobs & Cache → *Jellyfin Recently Added Scan*).

## Vérification de bout en bout

1. Demande dans Seerr (approuvée).
2. Elle apparaît dans Radarr, qui interroge Prowlarr (résultats en recherche interactive).
3. Le torrent arrive dans qBittorrent avec la catégorie `movies`.
4. À la fin, import en **hardlink** (même inode, aucun espace supplémentaire) :

```bash
ls -li /srv/data/torrents/movies/*.mkv /srv/data/media/movies/*/*.mkv
df -h /srv/data
```

5. Le film apparaît dans Jellyfin, et la demande passe à « disponible » dans Seerr.
