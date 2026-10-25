# 13. Reste à faire

État au moment de la rédaction. Ce qui est cité a été constaté, pas supposé.

## Prioritaire

1. **Espace du NAS** : 19 Go libres sur 454 Go (96 % utilisé) au dernier relevé. Radarr et
   Sonarr refusent les imports quand l'espace manque, et un volume plein est risqué pour
   DSM. Viser 15 à 20 % libres (Storage Analyzer, corbeilles).
2. **Redirection de ports de la box** : après le passage du Wi-Fi à l'Ethernet, vérifier
   que les règles 80 et 443 pointent bien vers la bonne interface, et tester le site depuis
   l'extérieur (4G/5G). Réserver l'IP du serveur par adresse MAC.
3. **Test IPv6 de la nouvelle interface** (voir [Sécurité](11-securite.md)).
4. **Authentification** de toutes les applications *arr et mot de passe permanent de
   qBittorrent.
5. **Sauvegardes** (voir [Exploitation](12-exploitation.md)).

## Ensuite

6. **Lier les ports publiés à `LAN_IP`** (le compose de ce dépôt le fait) sur le serveur
   existant, et décider de l'accès par Tailscale.
7. **Figer les versions des images** et décider d'un rythme de mise à jour.
8. **BunkerWeb** : adresse de contact Let's Encrypt dans le service ; liste blanche d'IP et
   double authentification sur l'interface d'administration.
9. **Finir la configuration applicative** : URL de Prowlarr (`http://gluetun:9696`) dans les
   fiches d'indexeur de Sonarr et Lidarr, connexion Jellyfin dans Sonarr et Lidarr, Lidarr
   et Bazarr.
10. **Démarrage plus tolérant** : aujourd'hui Docker dépend entièrement du montage NFS, donc
    un NAS absent empêche même le site public de démarrer ([doc 4](04-montage-nfs.md)).
11. **Déployer** l'interface avec la liste complète des pays et les drapeaux, et vérifier
    leur affichage sur Windows (la police a été contrôlée pour les 100 codes, mais pas dans
    un navigateur réel).
