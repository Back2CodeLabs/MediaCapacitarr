# 13. Reste à faire

État au moment de la rédaction. Ce qui est cité a été constaté, pas supposé.

## Prioritaire

1. **Clé WireGuard exposée sur le LAN** par l'interface gluetun : mettre à jour Gluetarr,
   vérifier avec `scripts/check-stack.sh`, puis **changer la clé**
   ([Sécurité](11-securite.md#la-clé-wireguard-exposée-par-linterface-gluetun)).
2. **Mettre à jour la stack en service** vers le compose actuel (sous-réseau Docker fixé,
   Jellyfin hors root, `restart: true`, Start/Stop masqués) : procédure de la
   [doc 12](12-exploitation.md#mettre-à-jour-une-stack-existante-vers-ce-compose).
3. **Espace du NAS** : 19 Go libres sur 454 Go (96 % utilisé) au dernier relevé. Radarr et
   Sonarr refusent les imports quand l'espace manque, et un volume plein est risqué pour
   DSM. Viser 15 à 20 % libres (Storage Analyzer, corbeilles).
4. **Redirection de ports de la box** : après le passage du Wi-Fi à l'Ethernet, vérifier
   que les règles 80 et 443 pointent bien vers la bonne interface, et tester le site depuis
   l'extérieur (4G/5G). Réserver l'IP du serveur par adresse MAC.
5. **Test IPv6 de la nouvelle interface** (voir [Sécurité](11-securite.md)).
6. **Authentification** de toutes les applications *arr et mot de passe permanent de
   qBittorrent.
7. **Sauvegardes** (voir [Exploitation](12-exploitation.md)).

## Ensuite

8. **Lier les ports publiés à `LAN_IP`** (le compose de ce dépôt le fait) sur le serveur
   existant, et décider de l'accès par Tailscale.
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
13. **Déployer** l'interface avec la liste complète des pays et les drapeaux, et vérifier
    leur affichage sur Windows (la police a été contrôlée pour les 100 codes, mais pas dans
    un navigateur réel).
