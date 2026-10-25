# 2. Réseau : une seule interface, une IP fixe

**Objectif** : le serveur n'a qu'**une interface active (Ethernet)** avec une **adresse IP
fixe**, parce que le NAS, BunkerWeb, l'interface gluetun et les redirections de la box
s'appuient tous sur cette adresse.

Exemple utilisé ici : serveur `192.168.1.117`, NAS `192.168.1.215`, box `192.168.1.254`.
Fichier de référence : [`system/netplan-ethernet-static.example.yaml`](../system/netplan-ethernet-static.example.yaml).

## Pourquoi c'est important (incident réel)

Le serveur avait deux interfaces : Ethernet en DHCP (`.24`) et Wi-Fi en adresse fixe
(`.117`). La règle NFS du NAS n'autorisait que `.117`. Au démarrage, le Wi-Fi n'est pas
encore connecté : le serveur se présentait avec `.24`, le NAS répondait
`access denied by server`, le montage échouait, et **Docker (qui dépend du montage) ne
démarrait pas**. Quelques minutes plus tard, une commande `df` relançait le montage avec
`.117`, qui réussissait : le problème était donc invisible une fois le serveur « chaud ».

Journal caractéristique (`journalctl -b`) :

```
mount.nfs4: access denied by server while mounting 192.168.1.215:/volume1/data
Dependency failed for docker.service - Docker Application Container Engine.
```

## Procédure (avec retour arrière automatique)

```bash
ls /etc/netplan/
sudo sed -E 's/(password:|psk:).*/\1 ***/' /etc/netplan/*.yaml        # relire sans afficher les secrets
sudo mkdir -p /root/netplan-backup && sudo chmod 700 /root/netplan-backup
sudo cp -a /etc/netplan/00-installer-config.yaml /root/netplan-backup/00-installer-config.yaml.$(date +%F)
# écrire le nouveau fichier d'après l'exemple, puis :
sudo chmod 600 /etc/netplan/00-installer-config.yaml
sudo netplan generate && echo "syntaxe OK"
sudo netplan try --timeout 90        # annule tout seul si on ne valide pas (touche Entrée)
```

- Garder la session SSH ouverte **sur l'adresse qui va rester** (`echo $SSH_CONNECTION` :
  le 3e champ est l'adresse du serveur utilisée).
- `netplan try` peut figer la session quelques secondes quand l'adresse change d'interface.
- La sauvegarde peut contenir un mot de passe Wi-Fi : elle reste lisible par root seulement.

## Vérification

```bash
ip -br addr                      # l'Ethernet porte l'IP fixe ; plus d'IPv4 sur le Wi-Fi
ip route get 192.168.1.215       # adresse source utilisée pour joindre le NAS
ping -c1 192.168.1.215
```

## Côté box

- Réserver l'adresse du serveur (par adresse MAC), ou vérifier qu'elle est **hors de la
  plage DHCP** distribuée.
- **Les redirections de ports sont parfois liées à l'appareil (adresse MAC), pas
  seulement à l'IP.** Après un changement d'interface, recréer les règles 80 et 443 en
  désignant le bon appareil.

## IPv6

Une interface reçoit en général sa propre adresse IPv6 publique. La box doit bloquer le
trafic entrant vers elle : **le tester pour chaque nouvelle interface** (voir
[Sécurité](11-securite.md)).
