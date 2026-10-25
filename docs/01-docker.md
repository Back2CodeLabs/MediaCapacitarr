# 1. Docker

**Objectif** : un moteur Docker fonctionnel, lancé au démarrage, utilisable sans `sudo`.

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

## À retenir

- `PUID` et `PGID` des conteneurs linuxserver doivent correspondre à un utilisateur qui
  peut écrire sur le partage NFS (voir [le NAS](03-nas-synology.md)).
- Le démon Docker démarre aussi par activation de socket : une commande `docker ps` peut
  le lancer même s'il est inactif. Pour tester le démarrage au boot, utiliser
  `systemctl is-active docker` **avant** toute commande Docker.
