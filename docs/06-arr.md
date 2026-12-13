# 6. Prowlarr, Sonarr, Radarr

**Objectif** : une recherche d'indexeurs centralisée (Prowlarr) qui alimente Sonarr
(séries) et Radarr (films), lesquels pilotent qBittorrent et importent les fichiers.

Fichier : [`stacks/arr/compose.yaml`](../stacks/arr/compose.yaml).

## Principe

- Les **configurations** (`./sonarr`, `./radarr`, `./prowlarr`) restent sur le **disque
  local** : SQLite supporte mal NFS (verrouillage, corruption).
- Sonarr et Radarr montent tout `${DATA_DIR}` en `/data`, comme qBittorrent monte
  `/data/torrents` : **les chemins vus par chaque application doivent être cohérents**.
- **Prowlarr est dans le réseau de gluetun** (`network_mode: service:gluetun`) : voir
  « Pourquoi Prowlarr passe par le VPN » ci-dessous.

## Mise en place

```bash
cd stacks/arr
mkdir -p prowlarr sonarr radarr
sudo ss -tlnp | grep -E ':(9696|8989|7878)\b' || echo "ports libres"
docker compose config -q && echo "compose OK"
docker compose up -d
docker compose ps
```

Premier réglage dans **chaque** application (Settings → General → Authentication) :
« Forms », activé, avec un identifiant et un mot de passe.

## Sonarr et Radarr

- **Media Management → Root Folders** : `/data/media/tv` (Sonarr), `/data/media/movies` (Radarr).
  « Use Hardlinks instead of Copy » doit être coché.
- **Download Clients → qBittorrent** : hôte **`gluetun`**, port **`8085`**, identifiants
  de qBittorrent, catégorie `tv` ou `movies` → **Test** (coche verte) → Save.
- Test des hardlinks entre les deux dossiers (doit afficher le même numéro d'inode) :

```bash
echo test > /srv/data/torrents/movies/hl-test.txt
ln /srv/data/torrents/movies/hl-test.txt /srv/data/media/movies/hl-test.txt
ls -li /srv/data/torrents/movies/hl-test.txt /srv/data/media/movies/hl-test.txt
rm /srv/data/torrents/movies/hl-test.txt /srv/data/media/movies/hl-test.txt
```

## Pourquoi Prowlarr passe par le VPN

Un indexeur (ici un tracker francophone) refusait la connexion depuis le serveur :
`Connection refused` en quelques millisecondes (un refus aussi rapide est produit près
de chez soi, typiquement par un blocage du fournisseur d'accès), alors que la connexion
passait depuis gluetun. Solution : placer Prowlarr dans le réseau de gluetun.

```bash
curl -sS -m 10 -o /dev/null -w "hôte : %{http_code}\n" https://<tracker>                     # 000 : bloqué
docker exec gluetun wget -S --spider -T 10 https://<tracker> 2>&1 | head -n 5               # connecté
docker exec prowlarr curl -sS -m 10 -o /dev/null -w "prowlarr : %{http_code}\n" https://<tracker>
```

### Conséquences à traiter (sinon plus rien ne se synchronise)

Prowlarr n'a plus de nom réseau propre et ne résout plus les noms de conteneurs :

1. Le compose retire ses `ports` : c'est **gluetun** qui publie `9696` (et `9696` figure
   dans `FIREWALL_INPUT_PORTS`).
2. `FIREWALL_OUTBOUND_SUBNETS` autorise le LAN et le réseau Docker (`DOCKER_SUBNET`, que le
   compose fixe aussi comme sous-réseau du réseau `arr_default` : les deux ne peuvent plus
   diverger sans que rien ne le signale), pour que Prowlarr
   joigne les autres applications.
3. **Settings → Apps** de Prowlarr, pour chaque application :
   - *Prowlarr Server* : `http://gluetun:9696` ;
   - *Radarr/Sonarr/Lidarr Server* : `http://<IP_SERVEUR>:<port>` (7878, 8989, 8686) ;
   - **Test**, **Save**, puis **Sync App Indexers**.
4. Vérifier dans **chaque** application (Settings → Indexers → fiche de l'indexeur) que
   l'URL commence par `http://gluetun:9696/…` et pas par `http://prowlarr:9696/…`.
   Une URL restée sur l'ancien nom donne une **recherche interactive vide** : corriger à
   la main, puis **Test**.

Test rapide de la liaison depuis Prowlarr :

```bash
docker exec prowlarr curl -s -o /dev/null -w "radarr : %{http_code}\n" http://192.168.1.117:7878
```

## Pièges rencontrés

| Symptôme | Cause | Solution |
|---|---|---|
| Recherche interactive vide dans Radarr | Radarr n'atteint plus Prowlarr (URL de l'indexeur en `prowlarr:9696`) | URL en `gluetun:9696`, Test, Save |
| `Not enough free space (…) to import` alors que le fichier est déjà sur le NAS | Radarr compare l'espace libre à la taille du fichier, sans tenir compte du hardlink | libérer de l'espace ; ou, une seule fois, Media Management → Show Advanced → **Skip Free Space Check**, importer, puis **le désactiver** |
| Torrent terminé mais pas importé | import bloqué (espace, chemin, droits) | Activity → Queue : survoler l'icône d'avertissement |
| Un ancien « unauthorized » persistant | cookie de session d'un autre service sur la même IP (cookies partagés entre ports) | navigation privée |
