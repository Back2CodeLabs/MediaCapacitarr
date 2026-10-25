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
est absente), pas sur toutes les interfaces. Conséquence : un accès par une autre adresse
du serveur (par exemple l'adresse Tailscale) ne fonctionne plus ; il faudrait publier le
port aussi sur cette adresse. À tester avant de basculer une stack existante.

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

Cas que gluetun-monitor aurait couvert (qBittorrent ou Prowlarr sans réseau après un
redémarrage du serveur) : à rattraper à la main
(`docker compose up -d --force-recreate qbittorrent prowlarr`). Il ne s'est pas produit au
redémarrage testé ([doc 12](12-exploitation.md)).

## BunkerWeb

- L'interface d'administration est joignable avec le bon nom d'hôte depuis Internet par
  la même redirection 443 : **restreindre par liste blanche d'IP** (LAN, Tailscale) et
  activer la double authentification ([à faire](13-reste-a-faire.md)).
- Mode `block` du WAF activé sur le service public.
