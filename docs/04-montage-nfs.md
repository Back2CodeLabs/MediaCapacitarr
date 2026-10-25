# 4. Monter le NAS sur le serveur

**Objectif** : `/srv/data` est monté de façon fiable au démarrage, avant Docker.

## Étapes

```bash
sudo apt install -y nfs-common
sudo mkdir -p /srv/data
sudo mount -t nfs4 192.168.1.215:/volume1/data /srv/data     # test manuel
df -h /srv/data
touch /srv/data/test && rm /srv/data/test                     # l'écriture doit fonctionner
sudo umount /srv/data
```

Si le montage échoue :

| Message | Cause probable |
|---|---|
| `access denied by server` | la règle NFS ne correspond pas à l'IP **source** du serveur |
| `Protocol not supported` / `No such file` | essayer `-t nfs -o vers=4.1`, vérifier le chemin d'export |
| blocage, puis timeout | NAS éteint ou pare-feu |

## Rendre le montage permanent

```bash
sudo chattr +i /srv/data          # protège le dossier local : impossible d'y écrire si le NAS n'est pas monté
```

Ajouter la ligne de [`system/fstab.example`](../system/fstab.example) à `/etc/fstab`, puis :

```bash
sudo systemctl daemon-reload
sudo mount -a
df -h /srv/data
```

### Docker attend le montage

Pour qu'aucun conteneur ne démarre sur un dossier vide, Docker dépend du montage
([`system/docker-requires-mounts.override.conf`](../system/docker-requires-mounts.override.conf)).
Créer le fichier directement (plus fiable que l'éditeur de `systemctl edit`) :

```bash
sudo mkdir -p /etc/systemd/system/docker.service.d
sudo tee /etc/systemd/system/docker.service.d/override.conf > /dev/null <<'EOT'
[Unit]
RequiresMountsFor=/srv/data
EOT
sudo systemctl daemon-reload
systemctl show docker.service -p RequiresMountsFor      # doit afficher /srv/data
```

## Vérification : le test de redémarrage

C'est le seul test qui prouve que tout revient seul :

```bash
sudo reboot
# à la reconnexion, avant toute commande Docker :
systemctl is-active docker        # doit répondre "active"
df -h /srv/data
```

## Limite connue

Avec `RequiresMountsFor`, **un NAS absent ou qui refuse le montage empêche Docker de
démarrer**, y compris pour les services qui n'utilisent pas le NAS (par exemple le site
public derrière BunkerWeb). Une alternative plus tolérante : retirer cette dépendance et
compter sur `chattr +i` (écriture impossible sur un point de montage vide) et sur
l'automount, qui retente le montage à chaque accès. À décider selon ce qui compte le plus :
disponibilité du site public ou absence totale de conteneurs sur un dossier vide.
