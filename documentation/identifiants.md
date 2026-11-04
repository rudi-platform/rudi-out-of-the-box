# Identifiants de connexion

ROOB ne livre aucun mot de passe par défaut. Les mots de passe techniques sont
générés sur votre serveur à l'installation et écrits dans le fichier `.env`,
qui n'est pas versionné. **Sauvegardez `.env` hors du serveur** : sans lui, les
données chiffrées deviennent illisibles et l'instance ne peut pas être
réinstallée à l'identique.

## Les comptes des personnes

Ces comptes sont créés par vous pendant la mise en service :

| Compte | Où | Comment |
|--------|----|---------|
| Premier administrateur du portail | Portail | [Étape 6 du guide d'installation](./cookbook/roob-to-prod.md#étape-6--créer-le-premier-administrateur) |
| Autres comptes du portail | Portail | Chacun s'inscrit sur le portail ; un administrateur peut ensuite leur donner des rôles |
| `superuser` de Magnolia | Magnolia | Mot de passe `superuser` au premier démarrage, **à changer tout de suite** ([étape 5](./cookbook/roob-to-prod.md#étape-5--sécuriser-magnolia)) |
| Rédacteurs | Magnolia | Créés dans l'interface de Magnolia ([configuration de Magnolia](./cookbook/configuration-magnolia.md#étape-3--créer-les-comptes-éditoriaux)) |
| Administrateur du manager du nœud | Nœud producteur | [Étape 9 du guide d'installation](./cookbook/roob-to-prod.md#étape-9--installer-le-nœud-producteur), enregistré dans `config/producer/manager.env` |

## Les identifiants techniques (dans `.env`)

Vous n'avez normalement pas à les utiliser : les scripts et les services les
lisent eux-mêmes.

| Variables | À quoi ils servent |
|-----------|--------------------|
| `DB_RUDI`, `DB_DATAVERSE`, `DB_MAGNOLIA` | Mots de passe des bases de données `rudi`, `dataverse` et `magnolia` |
| `DB_ACL`, `DB_KALIM`, `DB_KONSENT`, `DB_KOS`, `DB_PROJEKT`, `DB_SELFDATA`, `DB_STRUKTURE`, `DB_APIGATEWAY`, `DB_TEMPLATE` | Mots de passe des microservices dans la base du portail (un schéma chacun) |
| `MS_*` | Mots de passe des comptes techniques des microservices auprès d'acl |
| `DATAVERSE_ADMIN_PASSWORD` | Mot de passe de `dataverseAdmin`, l'administrateur de Dataverse |
| `DATAVERSE_API_TOKEN` | Jeton d'accès à Dataverse, utilisé par les microservices (écrit par `init-dataverse.sh`) |
| `EUREKA_USER`, `EUREKA_PASSWORD` | Accès à l'annuaire des microservices |
| `ADMIN_REGISTRY`, `ADMIN_GATEWAY`, `ADMIN_APIGATEWAY` | Accès aux pages techniques de supervision de ces services |
| `*_KEYSTORE_PASSWORD` | Mots de passe des keystores (`config/*/*.jks`) |
| `CONSENT_*_SALT`, `TREATMENTVERSION_PUBLISH_SALT` | Valeurs secrètes utilisées pour sceller les consentements |
| `PRODUCER_NODE_UUID`, `PRODUCER_PASSWORD` | Identifiant et mot de passe du compte technique du nœud producteur (écrits par `deploy-producer.sh`) |

Les bases de données ne sont pas accessibles depuis l'extérieur. Pour vous y
connecter, passez par le serveur, par exemple
`docker exec -it rudiplatform-database-1 psql -U rudi -d rudi`.
