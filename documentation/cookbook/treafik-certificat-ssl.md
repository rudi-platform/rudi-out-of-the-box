# Comment utiliser mon propre certificat SSL avec Traefik ?

_Cas d'usage_ : je ne veux pas utiliser Let's Encrypt (serveur non joignable
depuis Internet, politique de mon organisation…) et je dispose de mon propre
certificat pour mes noms de domaine.

Par défaut, Traefik obtient et renouvelle seul des certificats Let's Encrypt :
dans ce cas, vous n'avez rien à faire et pouvez ignorer cette page.

## Ce qu'il vous faut

Un certificat qui couvre tous les noms publics de la plateforme
(`rudi.<domaine>`, `dataverse.<domaine>`, `magnolia.<domaine>` et celui du
nœud producteur), par exemple un certificat générique `*.<domaine>` :

- le certificat, avec sa chaîne de certification (`fullchain.pem`) ;
- sa clé privée (`privkey.pem`).

N'oubliez pas de le renouveler avant son expiration : Traefik ne le fera pas.

## 1. Déposer le certificat

```bash
mkdir -p traefik/certs traefik/dynamic
cp /chemin/fullchain.pem traefik/certs/fullchain.pem
cp /chemin/privkey.pem traefik/certs/privkey.pem
chmod 600 traefik/certs/privkey.pem
```

Ces fichiers ne sont pas versionnés : sauvegardez-les avec vos autres secrets.

## 2. Déclarer le certificat à Traefik

Créez `traefik/dynamic/certificats.yml` :

```yaml
tls:
  stores:
    default:
      defaultCertificate:
        certFile: /etc/traefik/certs/fullchain.pem
        keyFile: /etc/traefik/certs/privkey.pem
```

Dans `traefik/traefik.yml.template` :

- activez le fournisseur de fichiers, dans la section `providers` :

  ```yaml
    file:
      directory: "/etc/traefik/dynamic"
      watch: true
  ```

- supprimez la ligne `certResolver: letsencrypt` du point d'entrée
  `websecure`.

Dans `docker-compose-network.yml`, ajoutez au service `reverse-proxy` les deux
répertoires :

```yaml
    volumes:
      # … lignes existantes …
      - ./traefik/certs:/etc/traefik/certs:ro
      - ./traefik/dynamic:/etc/traefik/dynamic:ro
```

## 3. Ne plus demander de certificats à Let's Encrypt

Les règles de routage demandent un certificat Let's Encrypt pour chaque
service. Retirez ces demandes :

```bash
sed -i '/tls.certresolver=letsencrypt/d' docker-compose-network.yml docker-compose-producer.yml
```

## 4. Appliquer

```bash
./scripts/prepare-properties.sh                # régénère traefik/traefik.yml
./scripts/compose.sh up -d --force-recreate reverse-proxy
./scripts/compose.sh up -d
docker compose -f docker-compose-producer.yml up -d
```

Vérifiez dans le navigateur, ou avec :

```bash
echo | openssl s_client -connect rudi.mondomaine.fr:443 -servername rudi.mondomaine.fr 2>/dev/null \
  | openssl x509 -noout -subject -issuer -enddate
```

Ces modifications portent sur des fichiers du dépôt : reportez-les à chaque
mise à jour (voir
[Mettre à jour avec une configuration personnalisée](./update-instance-advanced-config.md)).

Pour un certificat utilisé aussi entre les microservices, voir le dossier
`certs/` dans [scripts/README.md](../../scripts/README.md#generate-ssl-keystoressh).
