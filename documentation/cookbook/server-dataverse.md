# Comment séparer le déploiement de Dataverse sur un autre serveur ?

_Cas d'usage_ : je veux faire tourner Dataverse (et Solr) sur un serveur dédié.

Dans ce document :

* *ROOB_RUDI* est le serveur qui fait tourner le portail, les microservices,
  la base de données et Magnolia ;
* *ROOB_DATAVERSE* est le serveur dédié à Dataverse.

> **Avant de commencer.** Cette organisation n'est pas prise en charge par
> `deploy.sh` ni par `scripts/compose.sh`, qui supposent tous les services sur
> le même serveur : elle demande une bonne pratique de Docker Compose. Les deux
> serveurs partagent le même fichier `.env` (mêmes mots de passe). Dataverse
> sera joint par son adresse publique HTTPS.

## 1. Installer Dataverse sur *ROOB_DATAVERSE*

Sur *ROOB_DATAVERSE*, récupérez ROOB et copiez-y le `.env` de *ROOB_RUDI*. Dans
ce `.env`, `DATAVERSE_DOMAIN` doit contenir le nom public de *ROOB_DATAVERSE*
(par exemple `dataverse.mondomaine.fr`, qui pointe vers ce serveur).

```bash
git clone https://github.com/rudi-platform/rudi-out-of-the-box.git
cd rudi-out-of-the-box
# copier ici le .env de ROOB_RUDI
```

Dans `docker-compose-network.yml`, ne gardez que les services `reverse-proxy`,
`dataverse` et `solr`. Puis démarrez Dataverse et initialisez-le :

```bash
mkdir -p data/solr/solr-data data/dataverse database-data/dataverse traefik logs
sudo chown -R 8983:8983 data/solr
touch traefik/acme.json && chmod 600 traefik/acme.json
./scripts/prepare-properties.sh          # génère notamment traefik/traefik.yml
docker network create traefik
docker compose -f docker-compose-dataverse.yml -f docker-compose-network.yml --profile dataverse up -d
./scripts/init-dataverse.sh
```

`init-dataverse.sh` écrit le jeton d'accès de Dataverse (`DATAVERSE_API_TOKEN`)
dans le `.env` de *ROOB_DATAVERSE*. **Reportez cette ligne dans le `.env` de
*ROOB_RUDI***.

Vérifiez depuis *ROOB_RUDI* que Dataverse répond :
`curl -s https://dataverse.mondomaine.fr/api/info/version`.

## 2. Pointer les microservices vers *ROOB_DATAVERSE*

Sur *ROOB_RUDI*, remplacez l'adresse interne de Dataverse dans les modèles de
configuration des microservices (apigateway, kalim, konsult, projekt, selfdata,
strukture), puis régénérez la configuration :

```bash
sed -i 's#dataverse.api.url=http://dataverse:8080/api#dataverse.api.url=https://dataverse.mondomaine.fr/api#' \
  config/*/*.properties.template
./scripts/prepare-properties.sh          # reporte aussi DATAVERSE_API_TOKEN
```

## 3. Retirer Dataverse de *ROOB_RUDI*

Arrêtez Dataverse, Solr et leur base sur *ROOB_RUDI*, puis retirez-les du
démarrage :

- dans `docker-compose-network.yml`, supprimez les services `dataverse` et
  `solr` ;
- dans `scripts/compose.sh`, retirez la ligne `-f docker-compose-dataverse.yml`.

Pensez à reporter ces modifications à chaque mise à jour (voir
[Mettre à jour avec une configuration personnalisée](./update-instance-advanced-config.md)).
Redémarrez enfin les microservices : `./scripts/compose.sh up -d`.
