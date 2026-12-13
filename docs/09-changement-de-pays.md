# 9. Changer de pays du VPN

**Objectif** : choisir le pays de sortie en un clic, sans recréer de conteneur, parmi tous
les pays proposés par Surfshark, avec leur drapeau.

## Comment ça marche

L'API de contrôle de gluetun accepte `PUT /v1/vpn/settings`. D'après le code de gluetun,
le changement **arrête puis relance le tunnel dans le même conteneur** : les conteneurs
qui partagent son réseau (qBittorrent, Prowlarr) ne sont pas recréés et conservent leur
interface. Vérifié ici : après un changement, gluetun, qBittorrent et Prowlarr sortent
par la **même IP**.

```bash
docker exec gluetun wget -qO- --timeout=8 https://api.country.is; echo
docker exec qbittorrent wget -qO- --timeout=8 https://api.country.is; echo
docker exec prowlarr curl -s -m 8 https://api.country.is; echo
```

(Éviter ipinfo.io / ifconfig.co pour ces tests : voir [doc 8](08-supervision-gluetun.md).)

Le changement est **temporaire** (en mémoire) : après une recréation de gluetun, c'est
`VPN_COUNTRY` du `.env` qui s'applique. Pour changer le pays **par défaut** :

```bash
scripts/vpn-pays.sh Romania
```

(le script modifie `VPN_COUNTRY`, recrée gluetun et ses dépendants, puis compare les IP).

## L'interface (dépôt Gluetarr)

Le sélecteur est ajouté à Gluetun WebUI dans le dépôt
[Back2CodeLabs/Gluetarr](https://github.com/Back2CodeLabs/Gluetarr) (licence MIT de
l'amont conservée, voir son `NOTICE.md`). Sécurité du dispositif :

- **Liste fermée** : la variable `ALLOWED_COUNTRIES` (une liste, ou `all`) définit les
  seuls noms qui peuvent être envoyés ; correspondance exacte, tout le reste est refusé.
- Aucun accès à Docker, au compose, ni au `.env` : l'interface ne parle qu'à l'API de
  gluetun, avec une clé en lecture seule **sauf** `PUT /v1/vpn/settings`.
- Origine identique obligatoire, corps JSON obligatoire, une bascule à la fois, 5 requêtes
  par minute.
- Autoriser l'écriture dans le rôle ([`config.toml.example`](../stacks/arr/gluetun-auth/config.toml.example)),
  puis recréer gluetun (le fichier n'est lu qu'au démarrage) :

```bash
docker compose up -d --force-recreate --wait gluetun qbittorrent prowlarr gluetun-webui
```

## La liste des pays

`ALLOWED_COUNTRIES=all` active les **100 pays** disponibles en WireGuard dans le
catalogue de serveurs de gluetun (Albanie à Vietnam). Particularités :

- le nom envoyé à gluetun est **son orthographe** (`Marocco`), affichée « Morocco » ;
- seuls ces noms fonctionnent ; un autre nom est refusé par gluetun ;
- la liste se rafraîchit avec `node scripts/update-countries.js` du dépôt Gluetarr.

Pour lister soi-même les pays d'un fournisseur :

```bash
docker run --rm -v eraseme:/gluetun qmcgaw/gluetun format-servers -surfshark | grep -i wireguard | head
docker volume rm eraseme
```

Surfshark n'a **qu'un serveur par pays** pour certains pays (par exemple la Roumanie et le
Panama) : changer de pays y retombe toujours sur la même machine.

## Drapeaux

Les drapeaux sont des emoji construits depuis le code ISO du pays. Les navigateurs Windows
n'ont pas de glyphes de drapeaux : l'interface embarque une petite police (78 Ko,
limitée aux caractères de drapeaux). Attribution : Twemoji, CC BY 4.0 (voir `NOTICE.md` du
dépôt Gluetarr).

## Pièges rencontrés

| Symptôme | Cause | Solution |
|---|---|---|
| Après le changement, l'IP publique disparaît de l'interface | sources de recherche d'IP bannies | jeton ipinfo ([doc 8](08-supervision-gluetun.md)) |
| Le pays géolocalisé ne correspond pas au pays choisi | bases de géolocalisation en désaccord sur l'IP | se fier à « Selected country » |
| Le changement est annulé après une recréation de gluetun | il n'est pas persistant | `scripts/vpn-pays.sh <Pays>` |
