# 1. Docker

**Objectif** : un moteur Docker fonctionnel, lancé au démarrage, utilisable sans `sudo`.

## Avant de commencer : l'espace du disque système (LVM)

Docker range ses images, conteneurs, volumes et journaux dans `/var/lib/docker`, donc sur `/`.
Avec LVM, l'installeur d'Ubuntu ne donne au volume système qu'**une partie du disque**
(100 Go ici, sur un disque de 1 To) et laisse le reste non alloué : `/` se remplit alors que
le disque paraît presque vide.

```bash
lsblk -o NAME,SIZE,TYPE,MOUNTPOINTS      # taille du disque, de la partition LVM et du volume /
df -h /                                  # taille et occupation réelles de /
sudo vgs                                 # colonne VFree : espace réservé à LVM mais non utilisé
```

Si `VFree` est important, agrandir le volume **à chaud** (sans redémarrage ni coupure ; `-r`
agrandit aussi le système de fichiers ext4) :

```bash
sudo lvextend -r -L +100G /dev/ubuntu-vg/ubuntu-lv     # ou -l +100%FREE pour tout prendre
df -h /
```

Garder de l'espace libre dans le groupe de volumes permet d'agrandir plus tard, au besoin.
Un volume ne se réduit pas à chaud : agrandir par paliers plutôt que tout allouer d'un coup.

## Étapes

```bash
sudo systemctl enable --now docker
sudo usermod -aG docker $USER        # puis fermer et rouvrir la session
docker run --rm hello-world
docker compose version
id                                    # noter l'UID/GID (en général 1000/1000) : ce seront PUID/PGID
```

## Vérification

- `hello-world` affiche son message d'accueil.
- `docker compose version` répond (Compose v2).
- `systemctl is-enabled docker` répond `enabled`.
- `df -h /` laisse de la marge (moins de 80 % utilisé) ; `scripts/check-stack.sh` le vérifie
  ensuite à chaque passage.

## À retenir

- `PUID` et `PGID` des conteneurs linuxserver doivent correspondre à un utilisateur qui
  peut écrire sur le partage NFS (voir [le NAS](03-nas-synology.md)).
- Le démon Docker démarre aussi par activation de socket : une commande `docker ps` peut
  le lancer même s'il est inactif. Pour tester le démarrage au boot, utiliser
  `systemctl is-active docker` **avant** toute commande Docker.
