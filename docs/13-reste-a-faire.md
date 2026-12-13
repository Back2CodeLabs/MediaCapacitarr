# 13. Reste à faire

État au moment de la rédaction (dernier relevé sur le serveur : 13 décembre 2026). Ce qui
est cité a été constaté, pas supposé.

## Prioritaire

1. **Changer la clé WireGuard** après l'exposition par l'interface gluetun. L'interface
   corrigée (Gluetarr `7383aca`) est déployée et `scripts/check-stack.sh` confirme qu'aucun
   secret n'est plus transmis
   ([Sécurité](11-securite.md#la-clé-wireguard-exposée-par-linterface-gluetun)).
2. **Accès au socket Docker des outils installés hors dépôt** : vérifier et réduire
   ([Sécurité](11-securite.md#décisions-prises--pas-daccès-docker-pour-des-applications-web)).
3. **Mettre à jour la stack en service** vers le compose du dépôt (ports liés à `LAN_IP`,
   images figées, sous-réseau Docker fixé, Jellyfin hors root, `restart: true`) : compléter
   d'abord le `.env`, qui n'a pas `LAN_IP`, puis suivre la procédure de la
   [doc 12](12-exploitation.md#mettre-à-jour-une-stack-existante-vers-ce-compose). Le compose
   du dépôt, résolu avec le `.env` du serveur, ne diffère de la stack en service que par ces
   points (comparaison faite le 13 décembre 2026, sans `up`). Coupure de toute la stack.
4. **Redirection de ports de la box** : après le passage du Wi-Fi à l'Ethernet, vérifier
   que les règles 80 et 443 pointent bien vers la bonne interface, et tester le site depuis
   l'extérieur (4G/5G). Réserver l'IP du serveur par adresse MAC.
5. **Test IPv6 de la nouvelle interface** (voir [Sécurité](11-securite.md)).
6. **Authentification** de toutes les applications *arr et mot de passe permanent de
   qBittorrent.
7. **Sauvegardes** (voir [Exploitation](12-exploitation.md)).

## Ensuite

8. **Accès par Tailscale** : une fois les ports liés à `LAN_IP` (point 3), les interfaces ne
   sont plus joignables par l'adresse Tailscale ; décider s'il faut les publier aussi sur
   cette adresse.
9. **Rythme de mise à jour des images** : elles sont figées par condensat dans les compose du
   dépôt (versions en service au 13 décembre 2026, [doc 12](12-exploitation.md)) ; reste à
   décider quand les mettre à jour, et à remplacer l'image `nightly` du proxy de socket de
   BunkerWeb par une version publiée.
10. **BunkerWeb** : adresse de contact Let's Encrypt dans le service ; liste blanche d'IP et
    double authentification sur l'interface d'administration.
11. **Finir la configuration applicative** : URL de Prowlarr (`http://gluetun:9696`) dans les
    fiches d'indexeur de Sonarr et Lidarr, connexion Jellyfin dans Sonarr et Lidarr, Lidarr
    et Bazarr.
12. **Démarrage plus tolérant** : aujourd'hui Docker dépend entièrement du montage NFS, donc
    un NAS absent empêche même le site public de démarrer ([doc 4](04-montage-nfs.md)).
13. **Drapeaux sous Windows** : l'interface déployée affiche la liste complète des pays et
    les drapeaux ; reste à vérifier leur affichage dans un navigateur sous Windows.

## Fait

- **Espace du NAS** : 31 % utilisé le 13 décembre 2026 (96 % au relevé précédent).
- **`scripts/check-stack.sh`** exécuté sur le serveur le 13 décembre 2026 : toutes les
  vérifications passent.
