# 3. NAS Synology : partage `data` et NFS

**Objectif** : un unique dossier partagé `data` exporté en NFS vers le serveur.

## Dossier partagé (DSM → Panneau de configuration → Dossier partagé → Créer)

| Réglage | Valeur | Raison |
|---|---|---|
| Nom | `data` | |
| Emplacement | le volume principal (ext4 ou btrfs) | les hardlinks fonctionnent sur les deux |
| Corbeille | **désactivée** | elle garde chaque fichier supprimé ou remplacé dans `#recycle` |
| Chiffrement | aucun | un partage chiffré se monte mal en NFS |
| Quota | aucun | |

Créer la structure (File Station) :

```
data/
├── torrents/{movies,tv,music}
└── media/{movies,tv,music}
```

**Un seul partage** pour `torrents` et `media` : un hardlink ne peut pas traverser deux
partages. C'est ce qui permet à Radarr/Sonarr/Lidarr d'importer sans copier.

## NFS (Panneau de configuration → Services de fichiers → NFS)

1. Activer le service NFS, version maximale **NFSv4.1**.
2. Dossier `data` → **Modifier → Autorisations NFS → Créer** :

| Champ | Valeur |
|---|---|
| Nom d'hôte ou IP | l'IP **fixe** du serveur (voir [Réseau](02-reseau.md)) |
| Privilège | Lecture/écriture |
| Squash | Mappage de tous les utilisateurs à **admin** |
| Sécurité | `sys` |
| Mode asynchrone | activé (acceptable pour des téléchargements) |
| Connexions depuis des ports non privilégiés (> 1024) | **coché** |
| Accès aux sous-dossiers montés | non coché |

3. Noter le **chemin de montage** affiché en bas de l'onglet (ici `/volume1/data`).

> **Une règle par adresse, jamais un sous-réseau entier** : avec ce squash, toute
> machine autorisée a les droits d'administrateur sur le partage.
>
> Si le serveur peut se présenter avec plusieurs adresses (deux interfaces), chacune doit
> avoir sa règle, sinon le montage échoue au démarrage. Le plus simple est de n'avoir
> qu'une interface.

## Espace disque : le point faible

Le volume doit garder de la marge (**au moins 15 à 20 % libres**). Constaté ici :

- Avec 2,8 Go libres, Radarr a refusé un import de 8,4 Go (`Not enough free space`).
- Un volume ext4 plein à 100 % est risqué pour DSM lui-même (journaux, bases).
- Pour savoir ce qui occupe la place : paquet **Storage Analyzer** (analyse du volume),
  et vider les corbeilles des autres partages.

La commande `df -h /srv/data` côté serveur montre l'espace du **volume entier**, pas du
seul dossier `data`.
