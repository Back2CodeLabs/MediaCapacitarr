# Dépannage : incidents réellement rencontrés

Chaque ligne est un incident de l'installation, avec sa cause établie et sa correction.
Premier réflexe : `scripts/check-stack.sh`, puis `docker compose ps` et `docker logs <service>`.

## Démarrage et stockage

| Symptôme | Cause | Solution |
|---|---|---|
| Après un redémarrage, site et applications injoignables alors que SSH fonctionne | Docker n'a pas démarré : montage NFS refusé (`access denied by server`) car le serveur s'est présenté avec une IP non autorisée (Ethernet DHCP avant le Wi-Fi) | une seule interface à IP fixe ([doc 2](02-reseau.md)) ou une règle NFS par adresse |
| `systemctl is-active docker` = `inactive` puis tout démarre après une commande Docker | l'activation de socket a lancé Docker | tester `is-active` avant toute commande Docker |
| `Not enough free space (…) to import` | volume du NAS presque plein, contrôle de Radarr sans prise en compte du hardlink | libérer de l'espace ([doc 3](03-nas-synology.md)), voir [doc 6](06-arr.md) |
| Disque système `/` plein à 96 % alors que le disque fait 1 To | l'installeur d'Ubuntu n'a donné que 100 Go au volume LVM du système ; le reste est réservé mais non alloué | `sudo vgs` puis `sudo lvextend -r -L +100G /dev/ubuntu-vg/ubuntu-lv`, à chaud ([doc 1](01-docker.md)) |
| Fichier téléchargé de 8 Go mais volume à 100 % | écriture interrompue par le disque plein | vérifier `du -h` et `du -h --apparent-size` ; revérifier le torrent |

## VPN et qBittorrent

| Symptôme | Cause | Solution |
|---|---|---|
| `address already in use` à la publication du port 8080 | port déjà pris | publier un autre port, identique des deux côtés |
| qBittorrent : `Unauthorized` (texte brut) | port de l'URL différent de `WEBUI_PORT` | `8085:8085` et `WEBUI_PORT: 8085` |
| qBittorrent ou Prowlarr sans réseau après une recréation ou un démarrage | ils ont démarré avant gluetun, ou gluetun a été recréé seul | `docker compose up -d --force-recreate qbittorrent prowlarr` ; `restart: true` du compose l'évite quand Compose redémarre gluetun ([doc 12](12-exploitation.md)) |
| Aucune IP publique dans l'interface gluetun | toutes les sources de recherche d'IP bannies (429/403) | jeton ipinfo ([doc 8](08-supervision-gluetun.md)) ; `docker restart gluetun` vide la liste noire |
| 429 en testant l'IP à la main | IP de sortie partagée, limitée | utiliser `api.country.is`, éviter les tests répétés |
| Pays géolocalisé différent du pays choisi | bases en désaccord (registre vs routage) | se fier à « Selected country » |
| Clé privée WireGuard lisible par tout le LAN dans `http://<IP_SERVEUR>:3000/api/health` | gluetun renvoie tous ses réglages sur `/v1/vpn/settings` et l'interface les transmettait au navigateur | Gluetarr ≥ `89a0783`, puis changer la clé ([doc 11](11-securite.md)) |
| Pays sélectionné affiché en minuscules (`romania`), sans drapeau | gluetun renvoie ses pays en minuscules | Gluetarr ≥ `7383aca` |
| Le pays revient à l'ancien après une recréation | le changement à chaud n'est pas persistant | `scripts/vpn-pays.sh <Pays>` |

## Applications *arr

| Symptôme | Cause | Solution |
|---|---|---|
| Recherche interactive vide dans Radarr | URL de l'indexeur en `prowlarr:9696` alors que Prowlarr est derrière gluetun | `http://gluetun:9696/…` ([doc 6](06-arr.md)) |
| `Connection refused` immédiat vers un tracker | blocage par le fournisseur d'accès | placer Prowlarr dans le réseau de gluetun |
| Demande Seerr absente de Radarr | demande en attente d'approbation | l'approuver |
| Film importé mais absent de Jellyfin | pas de notification de bibliothèque | connexion Jellyfin dans Radarr/Sonarr/Lidarr ([doc 7](07-media.md)) |
| Seerr ne démarre pas (droits) | dossier de configuration créé par Docker (root) | `chown 1000:1000 seerr` |

## BunkerWeb et site public

| Symptôme | Cause | Solution |
|---|---|---|
| Certificat Let's Encrypt refusé, `…acme-challenge/…: 404` | port 80 de la box redirigé vers l'application (qui répond 404) | 80 → port 80 du serveur ([doc 10](10-bunkerweb.md)) |
| Aucune requête de validation dans les logs de BunkerWeb | elles n'arrivent pas jusqu'à lui | tester `http://<IP_PUBLIQUE>/zz` et lire `docker logs bunkerweb` |
| Test sur mobile non concluant pour le port 80 | le navigateur bascule en HTTPS (`HTTP/2.0`) | tester en HTTP avec l'IP |
| Site injoignable après le passage Wi-Fi → Ethernet | redirections de la box liées à l'ancien appareil | recréer les règles 80 et 443 |
| `bind: address already in use` sur 443 | Tailscale sur son adresse 100.x | lier les ports de BunkerWeb à l'IP du serveur |

## Trois habitudes qui ont évité des erreurs

- **Sauvegarder avant d'éditer** (`cp compose.yaml compose.yaml.bak`), puis `diff` et
  `docker compose config -q` avant d'appliquer.
- **Ne pas relancer deux fois** une commande `sed` qui a déjà modifié un fichier : elle
  dupliquerait les lignes. Vérifier avec `grep`/`diff` d'abord.
- **Tester le chemin réel** : depuis l'extérieur (4G/5G) pour tout ce qui est public, et
  par un redémarrage du serveur pour tout ce qui doit revenir seul.
