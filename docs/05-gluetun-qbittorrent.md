# 5. gluetun (VPN) et qBittorrent

**Objectif** : qBittorrent ne peut rien envoyer en dehors du VPN, même si le tunnel tombe
(kill switch de gluetun). Fichiers : [`stacks/arr/compose.yaml`](../stacks/arr/compose.yaml)
et [`.env.example`](../stacks/arr/.env.example).

## Principe

qBittorrent utilise `network_mode: service:gluetun` : il partage la pile réseau de
gluetun et n'a donc **pas d'adresse propre**. Conséquences :

- l'interface web de qBittorrent est **publiée par gluetun** (section `ports` de gluetun) ;
- les autres conteneurs le joignent à l'adresse `gluetun:8085`, jamais `qbittorrent:8085` ;
- si gluetun est recréé, qBittorrent doit l'être aussi
  (`docker compose up -d --force-recreate gluetun qbittorrent`).

## Clé WireGuard Surfshark

Espace Surfshark → **VPN → Manuel → Routeur → WireGuard** : générer une paire de clés
puis télécharger un fichier `.conf`. Seules deux lignes servent :

- `PrivateKey` → `WG_PRIVATE_KEY`
- `Address` (IPv4 seulement, souvent `10.14.0.2/16`) → `WG_ADDRESSES`

Le reste (DNS, serveurs) est géré par gluetun. Surfshark ne propose **pas de redirection
de port**.

## Mise en place

```bash
cd stacks/arr
cp .env.example .env && chmod 600 .env       # puis renseigner la clé et l'adresse
mkdir -p gluetun qbittorrent
docker compose config -q && echo "compose OK"
docker compose up -d gluetun
docker logs -f gluetun                       # attendre « healthy » / tunnel établi, puis Ctrl+C
```

Vérifier que le VPN est actif **et** que l'IP diffère de l'IP réelle :

```bash
docker ps                                                   # gluetun (healthy)
docker exec gluetun wget -qO- https://api.country.is; echo  # IP vue depuis le tunnel
curl -s https://api.country.is; echo                        # IP réelle du serveur
```

> N'interroger ipinfo.io, ifconfig.co ou Cloudflare qu'**avec parcimonie** depuis
> gluetun : ces services limitent les IP de VPN (erreur 429) et gluetun bannit ensuite la
> source (voir [Supervision](08-supervision-gluetun.md)). `api.country.is` n'a pas posé de problème.

Puis qBittorrent :

```bash
docker compose up -d qbittorrent
sleep 25
docker logs qbittorrent 2>&1 | grep -i -A1 "temporary password"
```

Interface : `http://<IP_SERVEUR>:8085`, identifiant `admin` et mot de passe temporaire
(régénéré à chaque création du conteneur tant qu'aucun mot de passe n'est défini).

## Réglages de qBittorrent (Options)

| Onglet | Réglage |
|---|---|
| Web UI | définir un **mot de passe permanent** |
| Téléchargements | chemin par défaut `/data/torrents` ; **mode de gestion par défaut : Automatique** ; ne pas utiliser un autre chemin pour les fichiers incomplets (même système de fichiers) |
| Avancé | **interface réseau : `tun0`** (aucun trafic hors VPN) |
| Connexion | décocher UPnP / NAT-PMP (inutile derrière le VPN) |
| Catégories | `tv` → `/data/torrents/tv`, `movies` → `/data/torrents/movies`, `music` → `/data/torrents/music` |

Le chemin par défaut `/downloads` de l'image n'est **pas monté** : les fichiers seraient
écrits dans le conteneur et perdus à sa recréation.

## Test de fuite

```bash
docker stop gluetun
docker exec qbittorrent wget -qO- --timeout=5 https://api.country.is; echo "code: $?"   # doit ÉCHOUER
docker start gluetun
sleep 25 && docker ps
curl -s -o /dev/null -w "%{http_code}\n" http://localhost:8085/   # 200 ; sinon : docker restart qbittorrent
```

## Pièges rencontrés

| Symptôme | Cause | Solution |
|---|---|---|
| `failed to bind host port 0.0.0.0:8080: address already in use` | un autre service utilise 8080 | publier un autre port (ici **8085**) |
| `401 Unauthorized` sur l'interface | qBittorrent vérifie que le port de l'URL est son port d'écoute : publier `8085:8080` ne marche pas | même port des deux côtés (`8085:8085` et `WEBUI_PORT: 8085`) ; `FIREWALL_INPUT_PORTS` aussi |
| Pas de mot de passe dans `docker logs` | commande lancée trop tôt | attendre ~20 s après le démarrage |
| qBittorrent sans réseau après une recréation de gluetun | namespace réseau perdu | `docker restart qbittorrent` ou recréer les deux ensemble |
