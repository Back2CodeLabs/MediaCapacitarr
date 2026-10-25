# 10. BunkerWeb : WAF et reverse proxy devant un site public

**Objectif** : remplacer un reverse proxy installé sur l'hôte (Caddy) par BunkerWeb, qui
protège un site public (WAF ModSecurity, certificats Let's Encrypt automatiques).

Fichiers : [`stacks/bunkerweb/compose.yaml`](../stacks/bunkerweb/compose.yaml) et
[`.env.example`](../stacks/bunkerweb/.env.example). Le site d'exemple est
`app.example.com`, servi par une application qui écoute sur le port 8000 de l'hôte.

> Les ports 80/443 de la **box** doivent être redirigés vers le serveur. Ce site est donc
> exposé sur Internet : ce n'est pas le cas de la stack arr (voir [Sécurité](11-securite.md)).

## Avant de commencer

```bash
sudo ss -tlnp | grep -E ':(80|443)\b'                 # qui occupe déjà 80/443 ?
sudo ss -tlnp | grep ':8000'                          # l'application écoute-t-elle sur 0.0.0.0 ?
docker network inspect $(docker network ls -q) --format '{{.Name}} {{range .IPAM.Config}}{{.Subnet}} {{end}}'
cat /etc/caddy/Caddyfile && sudo cp /etc/caddy/Caddyfile ~/Caddyfile.bak      # sauvegarde de l'ancienne conf
```

- Constaté : Caddy écoutait sur `<IP>:80/443`, et **Tailscale sur le 443 de son adresse
  `100.x`**. D'où la liaison des ports de BunkerWeb à l'IP du serveur (`LAN_IP`) et non à
  `0.0.0.0`.
- L'application doit écouter sur `0.0.0.0:8000` (ou l'IP du serveur) : depuis un
  conteneur, `localhost` désigne le conteneur lui-même.
- Le sous-réseau `10.20.30.0/24` du compose doit être libre.
- Comment l'ancien proxy obtenait son certificat conditionne la suite : voir « Let's Encrypt ».

## Installation

```bash
cd stacks/bunkerweb
cp .env.example .env && chmod 600 .env
sed -i "s|^DB_PASSWORD=.*|DB_PASSWORD=$(openssl rand -hex 16)|" .env
docker compose config -q && echo "compose OK"
docker compose pull

# bascule (le site est indisponible entre l'arrêt de l'ancien proxy et la création du service)
sudo systemctl disable --now caddy
sudo ss -tlnp | grep -E '192.168.1.117:(80|443)\b' || echo "ports libres"
docker compose up -d
sleep 30 && docker compose ps
```

Retour arrière : `docker compose down && sudo systemctl enable --now caddy`.

## Assistant de configuration

`https://<IP_SERVEUR>/setup` (certificat auto-signé : à accepter pour cette étape).
Pendant que l'assistant n'est pas terminé, **n'importe qui qui atteint le serveur peut y
créer le compte administrateur** : le faire sans attendre.

- Étape 1 : compte administrateur (mot de passe long et unique).
- Étape 2 : *Server Name* = l'IP du serveur, et **désactiver Auto Let's Encrypt** (Let's
  Encrypt n'émet pas de certificat pour une adresse IP privée).
- Étape 3 (offre PRO) : ignorer.

## Créer le service du site

Dans l'interface, **mode Easy** (le mode Raw a répondu `403` ici) :

- *Front service* : *Server name* `app.example.com`, **Automatic Let's Encrypt** activé,
  *Challenge type* `http`, *Staging* désactivé, *Security mode* `block`.
- *Upstream server* : **Use reverse proxy** activé, *Reverse proxy host*
  `http://192.168.1.117:8000`, *URL* `/`.
- Sauvegarder : la configuration est appliquée en quelques dizaines de secondes.

## Let's Encrypt : le piège du port 80

Le challenge `http` passe par le **port 80**. L'ancien proxy (Caddy) validait par le
**port 443** (TLS-ALPN) et n'en avait pas besoin : la box avait la redirection du port 80
vers le **port 8000 de l'application**, qui répondait `404` aux requêtes du challenge.

Symptômes : `Failed to generate certificate(s)`, et dans le journal de Certbot
`Invalid response from http://app.example.com/.well-known/acme-challenge/…: 404`, alors que
les logs de BunkerWeb ne montraient **aucune** requête de validation (elles n'arrivaient
jamais jusqu'à lui).

Diagnostic :

```bash
docker exec bw-scheduler grep -hiE "Detail:" /var/log/bunkerweb/letsencrypt/letsencrypt.log*
# depuis un téléphone en 4G/5G, ouvrir http://<IP_PUBLIQUE>/zz-80test (en HTTP, avec l'IP),
# puis sur le serveur :
docker logs --since 5m bunkerweb 2>&1 | grep zz-80test      # HTTP/1.1 = le port 80 arrive bien
```

Piège de lecture : un navigateur mobile passe en HTTPS (`HTTP/2.0` dans les logs) : un test
en HTTPS ne prouve rien sur le port 80.

Correction : sur la box, **80 → `<IP_SERVEUR>`:80** et **443 → `<IP_SERVEUR>`:443**. Puis, une
seule fois (Let's Encrypt limite à environ cinq validations échouées par heure et par
domaine), **Jobs → certbot-new (plugin Let's Encrypt) → Run**.

```bash
docker compose logs -f --tail=10 bw-scheduler | grep -iE "ghost|app.example|certificate|LETS-ENCRYPT.NEW"
curl -sI https://app.example.com | head -n 3                 # HTTP/2 200
```

Tester ensuite depuis l'extérieur (4G/5G, wifi coupé).

## Pièges rencontrés

| Symptôme | Cause | Solution |
|---|---|---|
| `failed to bind … address already in use` sur 443 | Tailscale (ou un autre service) sur 443 | lier les ports à l'IP du serveur |
| Certificat refusé, 404 sur le challenge | redirection du port 80 de la box vers l'application | 80 → port 80 du serveur |
| 403 en mode Raw de l'interface | non analysé | utiliser le mode Easy |
| `EMAIL_LETS_ENCRYPT is not set` | adresse de contact facultative | à renseigner dans le service (voir [à faire](13-reste-a-faire.md)) |
| Après un changement d'interface réseau, le site ne répond plus | redirection de la box liée à l'ancien appareil | recréer les règles (voir [réseau](02-reseau.md)) |
