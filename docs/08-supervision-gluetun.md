# 8. Supervision de gluetun : API de contrôle, IP publique, interface web

**Objectif** : voir l'état du VPN (tunnel, IP publique, DNS, pays configuré) dans une
interface, sans donner l'accès à Docker à une application web.

Interface utilisée : [Gluetun WebUI](https://github.com/Sir-Scuzza/gluetun-webui) (MIT),
ici dans une version dérivée (voir [doc 9](09-changement-de-pays.md)). Elle ne parle qu'à
l'**API de contrôle** de gluetun.

## 1. Protéger l'API de contrôle

```bash
cd stacks/arr
mkdir -p gluetun-auth
KEY=$(docker run --rm qmcgaw/gluetun genkey | tr -d '\n')
sed "s|CHANGE_ME|$KEY|" gluetun-auth/config.toml.example > gluetun-auth/config.toml
chmod 600 gluetun-auth/config.toml
echo "GLUETUN_API_KEY=$KEY" >> .env
unset KEY
grep -c '^apikey = "' gluetun-auth/config.toml           # 1
grep -c '^GLUETUN_API_KEY=' .env                          # 1
```

- Le port 8000 est ouvert **entre conteneurs** (`FIREWALL_INPUT_PORTS`), **pas publié** sur
  l'hôte.
- Rôle en lecture seule ([`config.toml.example`](../stacks/arr/gluetun-auth/config.toml.example)).
  Les routes de démarrage/arrêt du VPN (`PUT /v1/vpn/status`) ne sont **volontairement pas
  autorisées** : `VPN_CONTROLS: "false"` masque donc les boutons Start/Stop de l'interface,
  qui ne pourraient qu'échouer.
- `GET /v1/vpn/settings` renvoie **tous** les réglages de gluetun, **clé privée WireGuard
  comprise**. L'interface doit filtrer cette réponse avant de l'envoyer au navigateur (voir
  « Pièges rencontrés »).
- Le fichier n'est lu qu'au **démarrage** de gluetun : toute modification demande de recréer
  gluetun (et ses dépendants).

## 2. IP publique : le jeton ipinfo

Gluetun interroge plusieurs services pour connaître l'IP publique (ipinfo en premier, puis
Cloudflare, ifconfig.co, ip2location) et **bannit une source pour 30 jours** quand elle
répond 429 (trop de requêtes) ou 403. Les IP de sortie d'un VPN sont partagées, donc
limitées vite ; chaque changement de pays refait une recherche. Sans précaution, toutes
les sources finissent bannies (liste noire **en mémoire** : elle disparaît au redémarrage
de gluetun) et l'IP publique devient vide.

Signature dans les logs : `getting public IP address information: … all fetchers failed`.

Solution : un **jeton ipinfo gratuit** (compte sur ipinfo.io), appliqué à la première source :

```bash
read -rsp "Jeton ipinfo : " T; echo
echo "IPINFO_TOKEN=$T" >> .env; unset T
grep -c '^IPINFO_TOKEN=' .env          # 1
```

(`PUBLICIP_API` et `PUBLICIP_API_TOKEN` du compose : le jeton s'applique à la 1re source.)

## 3. Construire et lancer l'interface

L'image est construite **localement** depuis les sources, à un commit connu :

```bash
git clone https://github.com/Back2CodeLabs/Gluetarr.git
cd Gluetarr && git log --oneline | head -n 3                     # au moins 89a0783 (filtrage des secrets)
docker build -t gluetun-webui-local:country .
cd ../stacks/arr
docker compose up -d --force-recreate --wait gluetun qbittorrent prowlarr gluetun-webui
docker compose ps
curl -s http://<IP_SERVEUR>:3000/api/health | head -c 300; echo      # {"ok":true,"vpnStatus":{"ok":true,...
curl -s http://<IP_SERVEUR>:3000/api/health | grep -c private_key    # 0 : aucun secret transmis
docker logs --since 5m gluetun 2>&1 | grep "Public IP address is"    # plusieurs sources listées
```

Pour une mise à jour de l'interface seule (gluetun n'est pas touché, aucune coupure) :

```bash
cd Gluetarr && git pull && docker build -t gluetun-webui-local:country .
cd ../stacks/arr && docker compose up -d --force-recreate --wait gluetun-webui
```

Recréer gluetun coupe qBittorrent et Prowlarr environ une minute.

L'interface n'a **aucune authentification** : elle n'est publiée que sur l'IP du LAN
(`LAN_IP`), jamais derrière un accès public.

## 4. Lire l'affichage (la géolocalisation peut se tromper)

Le pays géolocalisé d'une IP de VPN dépend de la base de données consultée. Cas réel :
une IP d'un serveur Surfshark « France » était affichée « Albanie » par ipinfo,
ifconfig.co, ip2location et Cloudflare, mais « Marseille, France » par MaxMind et d'autres.
Le bloc d'adresses est enregistré chez un opérateur albanais (registre) et loué à un
hébergeur qui l'annonce en France. Il ne s'agit pas d'une erreur de configuration.

L'interface distingue donc :

- **Selected country** : ce que gluetun a en configuration (ce qui a été demandé) ;
- **Country (geolocation)** : ce que disent les bases de données.

Pour savoir si un site réagit au pays, tester **le site lui-même**, pas une base de géolocalisation.

## Pièges rencontrés

| Symptôme | Cause | Solution |
|---|---|---|
| `wget: server returned error: HTTP/1.1 429` en testant l'IP depuis gluetun | tests manuels répétés vers ipinfo (IP partagée) | utiliser `api.country.is`, et le jeton ipinfo |
| IP publique vide après quelques changements de pays | sources toutes bannies | jeton ipinfo ; `docker restart gluetun` vide la liste noire |
| `{"public_ip":""}` | idem | idem |
| Start/Stop affichent une erreur | route non autorisée (voulu) | `VPN_CONTROLS: "false"` les masque ; ou ajouter `PUT /v1/vpn/status` au rôle |
| La clé privée WireGuard est lisible dans `http://<IP_SERVEUR>:3000/api/health` | gluetun renvoie tous ses réglages sur `/v1/vpn/settings`, et l'interface d'origine les transmettait tels quels au navigateur (trouvé en relisant le code, confirmé sur le serveur le 13 décembre 2026) | Gluetarr ≥ `89a0783` ne transmet que les champs affichés (déployé, vérifié par `scripts/check-stack.sh`) ; **changer la clé WireGuard** chez Surfshark ([doc 11](11-securite.md)) |
