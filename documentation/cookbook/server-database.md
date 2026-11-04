# Comment utiliser un serveur de base de données séparé ?

_Cas d'usage_ : je veux héberger la base de données du portail RUDI sur un
serveur PostgreSQL dédié.

Dans ce document :

* *ROOB_RUDI* est le serveur qui fait tourner les services RUDI (portail,
  microservices, Dataverse, Magnolia) ;
* *ROOB_BDD* est le serveur dédié à la base de données.

> **Avant de commencer.** Cette organisation n'est pas prise en charge par
> `deploy.sh`, qui suppose une base locale : suivez l'installation pas à pas du
> [guide d'installation](./roob-to-prod.md#étape-4--installer-la-plateforme)
> en l'adaptant. Les deux serveurs doivent communiquer par un **réseau privé** :
> le port de PostgreSQL ne doit jamais être accessible depuis Internet. Ils
> partagent le même fichier `.env` (mêmes mots de passe).

## 1. Préparer la base sur *ROOB_BDD*

Sur *ROOB_BDD*, récupérez ROOB, copiez-y le `.env` de *ROOB_RUDI* (avec ses
secrets générés), puis générez les scripts de création des utilisateurs de la
base :

```bash
git clone https://github.com/rudi-platform/rudi-out-of-the-box.git
cd rudi-out-of-the-box
# copier ici le .env de ROOB_RUDI
./scripts/prepare-database-init.sh
```

Créez un fichier `docker-compose-database.yml`, en remplaçant
`<ip_privée_ROOB_BDD>` par l'adresse de *ROOB_BDD* sur le réseau privé :

```yaml
---
name: rudiplatform

services:
  database:
    image: postgis/postgis:15-master
    restart: unless-stopped
    ports:
      - <ip_privée_ROOB_BDD>:5432:5432
    environment:
      - POSTGRES_USER=rudi
      - POSTGRES_PASSWORD=${DB_RUDI}
      - POSTGRES_DB=rudi
    healthcheck:
      test: ["CMD-SHELL", "pg_isready -U $$POSTGRES_USER -d $$POSTGRES_DB"]
      interval: 30s
      timeout: 30s
      retries: 5
      start_period: 500s
    volumes:
      - ./config/rudi-init/:/docker-entrypoint-initdb.d/
      - ./database-data/rudi:/var/lib/postgresql/data
```

Démarrez la base :

```bash
docker compose -f docker-compose-database.yml up -d
```

Les données sont conservées dans `database-data/rudi` de *ROOB_BDD* : c'est là
qu'il faut faire les sauvegardes (voir
[Comment faire persister et sauvegarder mes données ?](./data-persistence.md)).

## 2. Pointer les microservices vers *ROOB_BDD*

Sur *ROOB_RUDI*, remplacez l'adresse de la base dans les modèles de
configuration des microservices (acl, apigateway, kalim, konsent, kos,
projekt, selfdata, strukture), puis régénérez la configuration :

```bash
sed -i 's#jdbc:postgresql://database:5432/rudi#jdbc:postgresql://<ip_privée_ROOB_BDD>:5432/rudi#' \
  config/*/*.properties.template
./scripts/prepare-properties.sh
```

Modifiez toujours les modèles (`*.properties.template`) : les fichiers
`*.properties` sont réécrits à chaque exécution de `prepare-properties.sh`.

## 3. Retirer la base locale de *ROOB_RUDI*

Dans `docker-compose-rudi.yml`, supprimez le service `database` et les lignes
`depends_on` qui y font référence. Pensez à reporter ces modifications à chaque
mise à jour (voir
[Mettre à jour avec une configuration personnalisée](./update-instance-advanced-config.md)).

Les secrets des microservices (étape j de l'installation pas à pas)
s'appliquent alors sur *ROOB_BDD*, une fois qu'acl a démarré. Le fichier a été
généré à l'étape 1 par `prepare-database-init.sh` :

```bash
# sur ROOB_BDD
docker exec -i rudiplatform-database-1 psql -U rudi -d rudi < config/acl/03-oauth-secrets.sql
```

Redémarrez enfin les services de *ROOB_RUDI* : `./scripts/compose.sh up -d`.
