# 11. Sécurité et exposition

**Objectif** : savoir exactement ce qui est exposé, à qui, et ce qui a été écarté.

## Ce qui est exposé à Internet

- **Uniquement** les ports 80 et 443 de la box, redirigés vers BunkerWeb
  ([doc 10](10-bunkerweb.md)), pour le site public.
- **Rien** de la stack arr : ni Sonarr, Radarr, Prowlarr, qBittorrent, Jellyfin, Seerr,
  ni l'interface gluetun. Ils ne sont joignables que sur le LAN.

## Vérifications à refaire après tout changement réseau

1. **Aucune redirection de port** de la box vers les ports de la stack (8989, 7878, 9696,
   8085, 8096, 5055, 3000…).
2. **IPv6** : le serveur a une adresse IPv6 publique **par interface** et Docker publie
   aussi sur `[::]`. La box doit bloquer le trafic entrant. Test : depuis un téléphone en
   4G/5G (IPv6 vérifiable sur `test-ipv6.com`), ouvrir
   `http://[<IPV6_DU_SERVEUR>]:8989`. Délai d'attente ou connexion impossible = protégé ;
   la page de connexion de Sonarr = exposé.
   L'adresse change quand on change d'interface : refaire le test.
3. **Docker contourne UFW** pour les ports publiés : ne pas compter sur UFW pour filtrer.

## Réduire l'exposition sur le LAN

Le compose publie les interfaces web sur `${LAN_IP}` (127.0.0.1 par défaut si la variable
est absente), pas sur toutes les interfaces : ni IPv6, ni les réseaux Docker, ni Tailscale.

### Accès par Tailscale (optionnel)

Pour garder l'accès depuis ses appareils Tailscale, [`compose.tailscale.yaml`](../stacks/arr/compose.tailscale.yaml)
publie les mêmes interfaces **aussi** sur l'adresse Tailscale du serveur (sauf l'interface
gluetun, sans authentification, qui reste sur le LAN). Dans le `.env` :

```bash
TAILSCALE_IP=100.x.y.z                            # tailscale ip -4
COMPOSE_FILE=compose.yaml:compose.tailscale.yaml  # docker compose lit les deux fichiers
```

**Prérequis, avant tout redémarrage du serveur** : au démarrage, Docker peut lancer les
conteneurs avant que `tailscale0` ait son adresse ; la publication échoue alors
(`cannot assign requested address`) et le conteneur ne démarre pas, gluetun compris (donc
qBittorrent et Prowlarr). Autoriser la réservation d'une adresse pas encore présente :

```bash
sudo cp system/sysctl-tailscale-bind.example.conf /etc/sysctl.d/90-nonlocal-bind.conf
sudo sysctl --system && sysctl net.ipv4.ip_nonlocal_bind     # = 1
```

Vérification : `ss -tln | grep 100.` liste les ports publiés sur l'adresse Tailscale, et un
appareil du tailnet ouvre `http://<IP_TAILSCALE>:8096`.

Constaté le 13 décembre 2026 : avec les deux fichiers, les huit interfaces sont publiées sur
`LAN_IP` et sur l'adresse Tailscale, l'interface gluetun (3000) sur `LAN_IP` seulement. Le
réglage `ip_nonlocal_bind` n'était **pas encore installé** à cette date : le démarrage
après un redémarrage du serveur n'a donc pas été testé avec cette configuration.

## Authentification des applications

À activer dans chaque application (Sonarr, Radarr, Lidarr, Prowlarr, Bazarr :
Settings → General → Authentication → « Forms », y compris sur le réseau local), mot de
passe permanent dans qBittorrent. L'**interface gluetun n'a pas d'authentification** : elle
reste sur le LAN.

## Secrets

- `.env`, `gluetun-auth/config.toml` : `chmod 600`, jamais commités (voir `.gitignore`).
- Clé WireGuard, jeton ipinfo, clé de l'API de contrôle, mot de passe MariaDB : uniquement
  dans ces fichiers. Ne jamais les coller dans une conversation, un ticket ou un journal.

## Décisions prises : pas d'accès Docker pour des applications web

Deux outils ont été examinés puis **écartés** :

| Outil | Pourquoi écarté |
|---|---|
| Gluetun Companion (changement de serveur) | pilote Docker (socket + écriture du compose + lecture du `.env` avec la clé WireGuard) ; bêta, testée surtout avec un autre fournisseur ; aucun bénéfice avec un fournisseur à un serveur par pays |
| gluetun-monitor (redémarre gluetun et ses dépendants) | bon outil, mais il exige `CONTAINERS=1`, `POST=1`, `EXEC=1` sur le proxy de socket, soit un accès équivalent à root (créer un conteneur avec n'importe quel montage, exécuter dans n'importe quel conteneur) |

Règle retenue : **le changement de pays passe par l'API de gluetun, avec une liste de pays
fermée**, sans aucun accès à Docker ([doc 9](09-changement-de-pays.md)). Le proxy de socket
de BunkerWeb ne donne que la lecture des conteneurs.

Cette règle vaut aussi pour les outils installés **en dehors de ce dépôt** (gestionnaires
Docker, etc.) : un conteneur qui monte le socket en lecture-écriture équivaut à un accès root à
l'hôte, et quiconque obtient son mot de passe contrôle le serveur. À vérifier régulièrement :

```bash
for c in $(docker ps -q); do
  docker inspect -f '{{.Name}} {{range .Mounts}}{{if eq .Destination "/var/run/docker.sock"}}{{if .RW}}SOCKET-RW{{else}}socket-ro{{end}}{{end}}{{end}}' "$c"
done | grep -i socket
```

Seul `bw-docker` (le proxy de BunkerWeb, en lecture seule) devrait apparaître. Pour tout autre
conteneur : le supprimer ou, s'il est indispensable, n'en garder qu'un, le publier sur `LAN_IP`
uniquement et refaire le test IPv6 ci-dessus pour son port.

Cas que gluetun-monitor aurait couvert (qBittorrent ou Prowlarr sans réseau après un
redémarrage du serveur) : à rattraper à la main
(`docker compose up -d --force-recreate qbittorrent prowlarr`). Il ne s'est pas produit au
redémarrage testé ([doc 12](12-exploitation.md)). Quand c'est Compose qui redémarre ou recrée
gluetun, `depends_on … restart: true` redémarre désormais qBittorrent et Prowlarr avec lui,
sans aucun accès à Docker.

## La clé WireGuard exposée par l'interface gluetun

Trouvé en relisant le code (décembre 2026) : `GET /v1/vpn/settings` de gluetun renvoie tous ses
réglages, **clé privée WireGuard comprise**, et l'interface d'origine (gluetun-webui, dont
Gluetarr dérive) les transmettait au navigateur. Comme l'interface n'a pas d'authentification,
**tout appareil du LAN** pouvait lire la clé sur `http://<IP_SERVEUR>:3000/api/health`.
Confirmé sur le serveur le 13 décembre 2026, puis corrigé le même jour en déployant Gluetarr
`7383aca` (interface seule recréée, sans coupure du VPN).

1. Mettre à jour l'interface (Gluetarr ≥ `89a0783`, [doc 8](08-supervision-gluetun.md)), qui ne
   transmet plus que les champs affichés.
2. Vérifier : `scripts/check-stack.sh` (section « aucun secret transmis au navigateur »).
3. **Changer la clé WireGuard** : la clé a pu être lue par n'importe quel appareil du LAN.
   dans l'espace client Surfshark, configuration manuelle WireGuard (comme à la
   [doc 5](05-gluetun-qbittorrent.md)) : générer une nouvelle paire de clés, reporter la clé
   privée dans `WG_PRIVATE_KEY` du `.env`, supprimer l'ancienne paire chez Surfshark, puis
   `docker compose up -d --wait` (recrée gluetun et ses dépendants, environ une minute de
   coupure).

Leçon : une route « en lecture seule » de l'API de contrôle peut renvoyer des secrets. Avant
d'autoriser une route dans le rôle, regarder ce qu'elle renvoie.

## BunkerWeb

- L'interface d'administration est joignable avec le bon nom d'hôte depuis Internet par
  la même redirection 443 : **restreindre par liste blanche d'IP** (LAN, Tailscale) et
  activer la double authentification ([à faire](13-reste-a-faire.md)).
- Mode `block` du WAF activé sur le service public.
