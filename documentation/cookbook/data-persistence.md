# Comment faire persister et sauvegarder mes données ?

_Cas d'usage_ : je veux savoir où sont stockées les données de mon instance
RUDI, les sauvegarder, les restaurer, et pouvoir repartir de zéro si besoin.

## Où sont les données ?

Les données sont stockées dans des répertoires du serveur, montés dans les
conteneurs. Elles survivent à l'arrêt et à la suppression des conteneurs, et
aux mises à jour.

| Donnée | Répertoire |
|--------|------------|
| Base du portail (comptes, organisations, réutilisations…) | `database-data/rudi` |
| Base de Dataverse (métadonnées des jeux de données) | `database-data/dataverse` |
| Base de Magnolia (actualités, pages) | `database-data/magnolia` |
| Fichiers de Dataverse (logos des organisations, images des réutilisations) | `data/dataverse/dataverse-files` |
| Images et fichiers de Magnolia | `data/magnolia/repository` |
| Nœud producteur (base, fichiers des jeux de données) | `data/producer` |
| Index de recherche Solr (se reconstruit à partir de Dataverse) | `data/solr/solr-data` |
| Fichiers de travail des microservices | `data/<service>` |

La configuration et les secrets sont à la racine du dépôt :

| Élément | Emplacement |
|---------|-------------|
| Configuration et mots de passe générés | `.env`, `.env.smtp` |
| Keystores (clés de chiffrement et de signature) | `config/*/*.jks` |
| Compte administrateur du manager du nœud | `config/producer/manager.env` |
| Clé d'activation de Magnolia | `config/magnolia/default/magnolia-activation-keypair.properties` |
| Certificats HTTPS (se renouvellent seuls) | `traefik/acme.json` |

## Sauvegarder

Trois choses à sauvegarder, de préférence chaque nuit, et à copier hors du
serveur :

1. **les bases de données** ;
2. **les fichiers** de Dataverse, Magnolia et du nœud producteur ;
3. **les secrets**. Sans eux, une partie des données sauvegardées
   (consentements, données personnelles, accès aux fichiers restreints) ne peut
   plus être déchiffrée : chiffrez cette sauvegarde.

```bash
cd ~/rudi-out-of-the-box            # le répertoire de ROOB
mkdir -p /backups
D=$(date +%Y%m%d)

# 1. Bases de données
docker exec rudiplatform-database-1 pg_dump -U rudi -Fc rudi > /backups/rudi-$D.dump
docker exec rudiplatform-dataverse-database-1 pg_dump -U dataverse -Fc dataverse > /backups/dataverse-$D.dump
docker exec rudiplatform-magnolia-database-1 pg_dump -U magnolia -Fc magnolia > /backups/magnolia-$D.dump

# 2. Fichiers (le nœud est arrêté le temps de la copie, pour une copie
#    cohérente de sa base MongoDB)
docker compose -f docker-compose-producer.yml stop
sudo tar czf /backups/fichiers-$D.tar.gz \
  data/dataverse/dataverse-files data/magnolia/repository data/producer
docker compose -f docker-compose-producer.yml start

# 3. Secrets, chiffrés par une phrase de passe
tar czf - .env .env.smtp config/*/*.jks config/producer/manager.env \
  config/magnolia/default/magnolia-activation-keypair.properties \
  | gpg --symmetric > /backups/secrets-$D.tar.gz.gpg
```

Les contenus de Magnolia sont répartis entre sa base et
`data/magnolia/repository` (les images) : sauvegardez et restaurez toujours
les deux ensemble.

Pour automatiser, placez ces commandes dans un script lancé chaque nuit par
`cron`, en remplaçant `gpg --symmetric` par un chiffrement vers une clé publique
(`gpg --encrypt --recipient …`), qui ne demande pas de phrase de passe.

## Restaurer

Pour remettre une instance en état, sur le même serveur ou sur un nouveau
(avec les mêmes noms de domaine). Testez cette procédure sur une machine de
test : une sauvegarde n'est fiable qu'une fois restaurée avec succès.

1. Récupérez ROOB dans la même version que l'instance sauvegardée, puis
   restaurez les secrets à la racine du dépôt :

   ```bash
   git clone https://github.com/rudi-platform/rudi-out-of-the-box.git
   cd rudi-out-of-the-box
   gpg --decrypt /backups/secrets-AAAAMMJJ.tar.gz.gpg | tar xzf -
   ```

2. Restaurez les fichiers, puis préparez la configuration et les répertoires :

   ```bash
   sudo tar xzf /backups/fichiers-AAAAMMJJ.tar.gz
   mkdir -p data/solr/solr-data database-data/{rudi,dataverse,magnolia} traefik logs
   sudo chown -R 8983:8983 data/solr
   ./scripts/prepare-database-init.sh
   ./scripts/prepare-properties.sh
   touch traefik/acme.json && chmod 600 traefik/acme.json
   docker network create traefik
   ```

3. Démarrez les bases seules, puis restaurez-les :

   ```bash
   ./scripts/compose.sh up -d database dataverse-database magnolia-database
   sleep 60
   docker exec -i rudiplatform-database-1 pg_restore -U rudi -d rudi --clean --if-exists < /backups/rudi-AAAAMMJJ.dump
   docker exec -i rudiplatform-dataverse-database-1 pg_restore -U dataverse -d dataverse --clean --if-exists < /backups/dataverse-AAAAMMJJ.dump
   docker exec -i rudiplatform-magnolia-database-1 pg_restore -U magnolia -d magnolia --clean --if-exists < /backups/magnolia-AAAAMMJJ.dump
   ```

4. Démarrez la plateforme et le nœud, puis reconstruisez l'index de recherche :

   ```bash
   ./scripts/compose.sh up -d
   docker compose -f docker-compose-producer.yml up -d
   # quand Dataverse répond (quelques minutes)
   docker exec rudiplatform-dataverse-1 curl -s http://localhost:8080/api/admin/index
   ```

## Repartir de zéro

Pour effacer **toutes les données** et réinstaller une plateforme vide (par
exemple après un essai) :

```bash
./scripts/compose.sh down
docker compose -f docker-compose-producer.yml down
sudo rm -rf database-data/* data/*
```

Les secrets et les keystores sont conservés. Relancez ensuite
`./scripts/deploy.sh` en répondant **non** quand il propose de régénérer les
mots de passe, puis reprenez la mise en service à
l'[étape 5 du guide d'installation](./roob-to-prod.md#étape-5--sécuriser-magnolia)
(le nœud producteur est à redéclarer à l'étape 9).
