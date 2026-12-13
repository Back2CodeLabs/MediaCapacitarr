# 13. Reste à faire

État au moment de la rédaction (dernier relevé sur le serveur : 13 décembre 2026). Ce qui
est cité a été constaté, pas supposé.

## Prioritaire

1. **Changer la clé WireGuard** après l'exposition par l'interface gluetun. L'interface
   corrigée (Gluetarr `7383aca`) est déployée et `scripts/check-stack.sh` confirme qu'aucun
   secret n'est plus transmis
   ([Sécurité](11-securite.md#la-clé-wireguard-exposée-par-linterface-gluetun)).
2. **Accès au socket Docker des outils installés hors dépôt** : leur publication est
   restreinte au LAN depuis le 13 décembre 2026 ; ils gardent un accès complet au socket
   (équivalent root). Reste à décider s'ils sont tous nécessaires
   ([Sécurité](11-securite.md#décisions-prises--pas-daccès-docker-pour-des-applications-web)).
3. **Réservation d'adresse Tailscale, puis mises à jour système et redémarrage**, dans cet
   ordre :
   - installer `system/sysctl-tailscale-bind.example.conf` **avant tout redémarrage** : sans
     lui, les conteneurs publiés sur l'adresse Tailscale (gluetun compris) peuvent ne pas
     démarrer ([Sécurité](11-securite.md#accès-par-tailscale-optionnel)) ;
   - `sudo apt full-upgrade` (48 paquets en attente, dont Docker et containerd) puis
     `sudo reboot` (noyau et `libc6` mis à jour mais pas actifs), suivi du test de
     redémarrage ([doc 12](12-exploitation.md#test-de-redémarrage-du-serveur)).
4. **Redirection de ports de la box** : après le passage du Wi-Fi à l'Ethernet, vérifier
   que les règles 80 et 443 pointent bien vers la bonne interface, et tester le site depuis
   l'extérieur (4G/5G). Réserver l'IP du serveur par adresse MAC.
5. **Test IPv6 de la nouvelle interface** (voir [Sécurité](11-securite.md)).
6. **Authentification** de toutes les applications *arr et mot de passe permanent de
   qBittorrent.
7. **Sauvegardes** (voir [Exploitation](12-exploitation.md)).

## Ensuite

8. **Rythme de mise à jour des images** : elles sont figées par condensat dans les compose du
   dépôt (stack arr mise à jour le 13 décembre 2026, [doc 12](12-exploitation.md)) ; reste à
   décider quand les mettre à jour, et à remplacer l'image `nightly` du proxy de socket de
   BunkerWeb par une version publiée.
9. **BunkerWeb** : adresse de contact Let's Encrypt dans le service ; liste blanche d'IP et
   double authentification sur l'interface d'administration.
10. **Finir la configuration applicative** : URL de Prowlarr (`http://gluetun:9696`) dans les
    fiches d'indexeur de Sonarr et Lidarr, connexion Jellyfin dans Sonarr et Lidarr, Lidarr
    et Bazarr. Radarr signale un indexeur en échec depuis plus de 6 heures (relevé du
    13 décembre 2026) : à vérifier dans Prowlarr.
11. **Démarrage plus tolérant** : aujourd'hui Docker dépend entièrement du montage NFS, donc
    un NAS absent empêche même le site public de démarrer ([doc 4](04-montage-nfs.md)).
12. **Drapeaux sous Windows** : l'interface déployée affiche la liste complète des pays et
    les drapeaux ; reste à vérifier leur affichage dans un navigateur sous Windows.
13. **Rotation des journaux hors stack arr** : la stack arr limite ses journaux dans son
    compose ; BunkerWeb et les conteneurs hors dépôt n'ont aucune limite (pilote `json-file`
    sans `max-size`). Ajouter `"log-opts": {"max-size": "50m", "max-file": "3"}` dans
    `/etc/docker/daemon.json` (redémarrage de Docker ; s'applique aux conteneurs recréés
    ensuite).

## Fait

- **Stack arr migrée vers le compose du dépôt** le 13 décembre 2026 (procédure de la
  [doc 12](12-exploitation.md#mettre-à-jour-une-stack-existante-vers-ce-compose)) : ports liés
  à `LAN_IP`, sous-réseau Docker fixé, Jellyfin hors root, `restart: true` (testé),
  `.env` complété. Coupure de 44 s, tous les conteneurs sains, `check-stack.sh` sans erreur.
- **Images de la stack arr mises à jour** le même jour, dont deux versions majeures (Radarr
  6 → 7, Prowlarr 2 → 3), après sauvegarde des dossiers de configuration.
- **Rotation des journaux de la stack arr** : 3 fichiers de 50 Mo au plus par conteneur.
- **Accès par Tailscale** : interfaces publiées aussi sur l'adresse Tailscale
  (`compose.tailscale.yaml`), sauf l'interface gluetun. La réservation d'adresse avant
  redémarrage reste à installer (point 3).
- **Disque système** : volume LVM de `/` agrandi de 100 à 200 Go le 13 décembre 2026 (il
  était plein à 96 % ; 48 % après), à chaud ([doc 1](01-docker.md)). `check-stack.sh`
  surveille désormais son occupation.
- **Espace du NAS** : 31 % utilisé le 13 décembre 2026 (96 % au relevé précédent).
- **`scripts/check-stack.sh`** exécuté sur le serveur le 13 décembre 2026, avant et après la
  migration : toutes les vérifications passent.
