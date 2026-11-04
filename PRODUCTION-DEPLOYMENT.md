# Plateforme RUDI — Comment l'installation est organisée

Ce document explique comment une instance ROOB est construite : quels services
tournent, comment ils communiquent, où sont les secrets et ce qu'il faut
surveiller. Il sert de référence une fois la plateforme installée.

- Pour installer : [Comment installer RUDI sur mon serveur ?](./documentation/cookbook/roob-to-prod.md)
- Pour les scripts : [scripts/README.md](./scripts/README.md)
- En cas de problème : [TROUBLESHOOTING.md](./TROUBLESHOOTING.md)

La version de RUDI est fixée par `rudi_version` dans `.env` (`v3.5.1` pour
cette version de ROOB).

---

## Architecture

### Vue d'ensemble

```
                        Internet (ports 80 et 443 uniquement)
                                        │
                              ┌─────────▼─────────┐
                              │      Traefik      │  HTTPS, certificats Let's Encrypt
                              └──┬──────┬──────┬──┘
           rudi.<domaine>        │      │      │       producteur.<domaine>
        ┌────────────────────────┘      │      └───────────────────────┐
        ▼                               │                              ▼
┌──────────────────────────┐            │               ┌──────────────────────────┐
│ Portail (front)          │            │               │ Nœud producteur          │
│ + microservices          │◄───────────┼───────────────│ catalog, storage,        │
│   acl, strukture, kalim, │  métadonnées publiées       │ manager, base MongoDB    │
│   konsult, kos, projekt, │            │               │ (fichiers des données)   │
│   selfdata, konsent,     │───────────►│ téléchargements (apigateway)             │
│   apigateway…            │            │               └──────────────────────────┘
│ base PostgreSQL          │            │
└──────┬────────────┬──────┘            │
       │            │                   │
       ▼            ▼                   │ dataverse.<domaine>, magnolia.<domaine>
┌────────────┐ ┌────────────┐           │
│ Dataverse  │ │ Magnolia   │◄──────────┘
│ + Solr     │ │ (CMS)      │
└────────────┘ └────────────┘
```

- **Le nœud producteur** garde les fichiers des jeux de données. Il envoie au
  portail leurs **métadonnées** (titre, description, thème, licence…).
- **Le portail** reçoit ces métadonnées (microservice kalim) et les enregistre
  dans **Dataverse**, qui les indexe avec **Solr** pour la recherche. Quand un
  usager télécharge un fichier, le portail le récupère auprès du nœud
  (microservice apigateway).
- **Magnolia** fournit les contenus éditoriaux : actualités, conditions
  d'utilisation, FAQ, valeurs du projet.

Le parcours complet d'une donnée est décrit dans
[Comment une donnée est-elle publiée sur le portail RUDI ?](./documentation/cookbook/cycle-de-vie-donnees.md).

### Fichiers Docker Compose

Tous les fichiers partagent le nom de projet `rudiplatform` : les conteneurs
s'appellent `rudiplatform-<service>-1`. Le script `scripts/compose.sh` appelle
`docker compose` avec les fichiers de la plateforme et tous les profils.

| Fichier | Contenu |
|---------|---------|
| `docker-compose-rudi.yml` | Portail, microservices et base PostgreSQL/PostGIS |
| `docker-compose-dataverse.yml` | Dataverse, Solr et la base de Dataverse |
| `docker-compose-magnolia.yml` | Magnolia et sa base |
| `docker-compose-network.yml` | Traefik et les règles de routage. **Indispensable** : sans lui, aucun service n'est joignable |
| `docker-compose-mailhog.yml` | MailHog, qui capture les e-mails quand aucun serveur SMTP n'est configuré (test uniquement) |
| `docker-compose-producer.yml` | Nœud producteur, piloté à part : `docker compose -f docker-compose-producer.yml …` |

### Les services du portail

Les microservices utilisent les images officielles
`rudiplatform/rudi-microservice-<nom>:${rudi_version}`. Ils communiquent entre
eux en HTTPS (port 8443, certificat interne) et se trouvent grâce à un annuaire,
le registry Eureka.

| Service | Rôle |
|---------|------|
| `portail` | Le site public (`rudiplatform/rudi-application-front-office`) |
| `acl` | Comptes, rôles, connexion ; signe les jetons de connexion (JWT) |
| `strukture` | Organisations, nœuds producteurs et leurs rattachements |
| `kalim` | Reçoit les métadonnées publiées par les nœuds et les enregistre dans Dataverse |
| `konsult` | Recherche et consultation du catalogue, personnalisation de l'accueil |
| `kos` | Listes de référence : thèmes et licences |
| `projekt` | Réutilisations et demandes d'accès aux données |
| `selfdata` | Accès des usagers à leurs données personnelles |
| `konsent` | Consentements des usagers |
| `apigateway` | Téléchargement des fichiers des jeux de données |
| `gateway`, `registry` | Passerelle interne et annuaire des microservices |
| `database` | Base PostgreSQL/PostGIS commune (un schéma par microservice) |

### Dataverse et Solr

| Service | Image |
|---------|-------|
| `dataverse` | `gdcc/dataverse:${dataverse_version}` (image officielle) |
| `solr` | `solr:9.8.0` |
| `dataverse-database` | `postgres:15.20-bookworm` |

Dataverse contient les métadonnées des jeux de données (collections
`rudi_data` pour les jeux publiés et `rudi_archive` pour les jeux supprimés),
ainsi que les images propres au portail : logos des organisations, images des
réutilisations (collection `rudi_media_data`). Le schéma de recherche de Solr,
avec les champs propres à RUDI, est dans `config/solr/collection1/conf/`.

`scripts/init-dataverse.sh` prépare Dataverse pour RUDI à l'installation. Voir
[Comment configurer Dataverse et Solr ?](./documentation/cookbook/configuration-dataverse.md).

### Magnolia

- L'image `rudiplatform/magnolia` est construite sur le serveur à partir de
  `image/magnolia/` : Magnolia Community 6.2.40, le module RUDI (modèles de
  contenu et de page) et le contenu de structure (catégories, pages de rendu,
  rôles d'édition), importé au premier démarrage.
- Sa base est `magnolia-database` (`postgres:15.20-bookworm`).
- `config/magnolia/` contient sa configuration ; Magnolia y écrit aussi sa
  paire de clés d'activation au premier démarrage.

Voir [Comment configurer Magnolia CMS pour RUDI ?](./documentation/cookbook/configuration-magnolia.md).

### Nœud producteur

L'image `rudinode` (variables `rudinode_image` et `rudinode_version`) est lancée
en quatre conteneurs qui partagent le répertoire `data/producer` :

| Conteneur | Adresse publique | Rôle |
|-----------|------------------|------|
| `producer-catalog` | `https://<nœud>/catalog` | Métadonnées, lues par le portail |
| `producer-storage` | `https://<nœud>/storage` | Fichiers des jeux de données |
| `producer-manager` | `https://<nœud>/manager/` | Interface d'administration du nœud |
| `producer-db` | — | Base MongoDB |

Voir [Comment déployer et déclarer un nœud producteur RUDI ?](./documentation/cookbook/configuration-producer-node.md).

### Adresses publiques

Traefik est le seul service exposé, sur les ports 80 (redirigé vers HTTPS) et
443. Il obtient et renouvelle seul les certificats Let's Encrypt, stockés dans
`traefik/acme.json`. Son tableau de bord n'est pas exposé.

| Adresse | Service |
|---------|---------|
| `https://rudi.<domaine>/` | Portail |
| `…/acl`, `/anonymous`, `/authenticate`, `/refresh_token`, `/check_credential`, `/oauth` | `acl` |
| `…/strukture`, `/node/*` | `strukture` |
| `…/kalim` | `kalim` |
| `…/konsult`, `/robots.txt` | `konsult` |
| `…/kos`, `…/projekt`, `…/selfdata`, `…/konsent` | microservice du même nom |
| `…/apigateway`, `/medias/*` | `apigateway` (téléchargements) |
| `…/gateway` | `gateway` |
| `https://dataverse.<domaine>` | Dataverse |
| `https://magnolia.<domaine>` | Magnolia |

Ne sont joignables que depuis le serveur :

- les bases de données, le registry, Solr et MailHog : par exemple
  `docker exec -it rudiplatform-database-1 psql -U rudi -d rudi` ;
- l'API d'administration de Dataverse (`/api/admin`, `/api/builtin-users`),
  bloquée sauf depuis le conteneur lui-même :
  `docker exec rudiplatform-dataverse-1 curl -s http://localhost:8080/api/admin/settings`.

---

## Secrets et fichiers générés

Aucun mot de passe n'est livré avec ROOB : ils sont tous générés sur votre
serveur. Le dépôt ne contient que des **modèles** ; les fichiers réellement
utilisés sont produits à partir d'eux et ne sont jamais versionnés.

| Modèle (dans le dépôt) | Fichier produit (sur le serveur) | Produit par |
|------------------------|----------------------------------|-------------|
| `.env.example` | `.env` : configuration et secrets | vous, puis `generate-passwords.sh` |
| `.env.smtp.example` | `.env.smtp` : serveur SMTP | vous |
| `config/<service>/<service>.properties.template` | `config/<service>/<service>.properties` | `prepare-properties.sh` |
| `traefik/traefik.yml.template` | `traefik/traefik.yml` | `prepare-properties.sh` |
| `config/konsult/robots.txt.template` | `config/konsult/robots.txt` : adresse du sitemap | `prepare-properties.sh` |
| `config/rudi-init/01-usr.sql.template` | `config/rudi-init/01-usr.sql` : utilisateurs PostgreSQL | `prepare-database-init.sh` |
| `config/acl/03-oauth-secrets.sql.template` | `config/acl/03-oauth-secrets.sql` : mots de passe des comptes techniques | `prepare-database-init.sh` |
| — | `config/*/*.jks` : keystores | `generate-ssl-keystores.sh` |
| — | `traefik/acme.json` : certificats HTTPS | Traefik |
| — | `config/magnolia/default/magnolia-activation-keypair.properties` | Magnolia |

**Ne modifiez jamais un fichier produit** : il est réécrit à la prochaine
exécution du script. Modifiez le modèle ou `.env`, puis relancez le script.

`generate-passwords.sh` ajoute à la fin de `.env` un bloc « Generated secrets ».
Le détail des variables est dans
[Identifiants de connexion](./documentation/identifiants.md). Les secrets des
comptes techniques (`MS_*`) sont appliqués dans la base par
`config/acl/03-oauth-secrets.sql`, une fois qu'ACL a créé ces comptes à son
premier démarrage.

### Keystores

Un keystore est un fichier qui contient des clés de chiffrement, protégé par
un mot de passe. Tous sont générés par `scripts/generate-ssl-keystores.sh`, au
format PKCS12.

| Keystore | Mot de passe (`.env`) | Sert à |
|----------|-----------------------|--------|
| `config/<service>/rudi-https-certificate.jks` | `KEYSTORE_PASSWORD` | Chiffrer les échanges entre microservices |
| `config/acl/rudi-jwt.jks` | `JWT_KEYSTORE_PASSWORD` | Signer les jetons de connexion |
| `config/konsent/rudi-consent.jks` | `CONSENT_KEYSTORE_PASSWORD` | Signer les consentements des usagers |
| `config/selfdata/rudi-selfdata.jks` | `SELFDATA_KEYSTORE_PASSWORD` | Chiffrer les données personnelles |
| `config/apigateway/rudi-apigateway.jks` | `APIGATEWAY_KEYSTORE_PASSWORD` | Chiffrer les clés d'accès aux fichiers |

- Les keystores **HTTPS internes** sont recréés à chaque exécution du script,
  avec un certificat auto-signé valable 10 ans (ou celui de `certs/` s'il
  existe). Ils ne servent qu'entre les conteneurs : les visiteurs voient le
  certificat Let's Encrypt de Traefik.
- Les **autres keystores ne sont jamais écrasés**. Les perdre ou les régénérer
  rend illisibles les données qu'ils protègent : sauvegardez-les avec `.env`.

Le keystore des jetons de connexion est détaillé dans
[configuration-acl-jwt.md](./documentation/cookbook/configuration-acl-jwt.md).

### Données

Les emplacements des données et les commandes de sauvegarde sont dans
[Comment faire persister et sauvegarder mes données ?](./documentation/cookbook/data-persistence.md).

---

## Checklist de sécurité

À vérifier après l'installation, puis régulièrement.

**Secrets**

- [ ] `.env`, `.env.smtp`, `config/*/*.jks`, `config/producer/manager.env` et la
      clé d'activation Magnolia sont sauvegardés hors du serveur, chiffrés.
- [ ] `.env` n'est lisible que par son propriétaire (`ls -l .env` : `-rw-------`).

**Comptes par défaut**

- [ ] Le mot de passe `superuser` de Magnolia a été changé.
- [ ] Le super-administrateur du manager du nœud a été remplacé
      (`config/producer/manager.env` existe et n'est pas vide).

**Exposition réseau**

- [ ] Seuls les ports 80 et 443 sont ouverts dans le pare-feu.
- [ ] Aucun autre port n'est publié par Docker : dans `docker ps`, seul
      `reverse-proxy` affiche des ports `0.0.0.0` (MailHog, s'il tourne, est
      limité à `127.0.0.1`).
- [ ] L'API d'administration de Dataverse est bloquée depuis l'extérieur :
      `curl -s https://dataverse.<domaine>/api/admin/settings` renvoie une erreur.

**E-mails**

- [ ] Un vrai serveur SMTP est configuré (`.env.smtp`) et MailHog est arrêté
      ([configuration-mail.md](./documentation/cookbook/configuration-mail.md)).

**Exploitation**

- [ ] Les sauvegardes sont automatiques, et une restauration a été testée.
- [ ] Les certificats HTTPS se renouvellent (Traefik le fait seul, 30 jours
      avant l'expiration : vérifier la date dans le navigateur).
- [ ] Une durée de conservation des logs est définie
      ([configuration-logs.md](./documentation/cookbook/configuration-logs.md)).

> Les microservices acceptent les certificats internes sans les vérifier
> (`trust-all-certs=true` dans les modèles), car ce sont des certificats
> auto-signés qui ne circulent que sur le réseau Docker interne. Ne changez ce
> réglage que si vous fournissez des certificats signés par une autorité dans
> `certs/`.

---

## Maintenance

| Fréquence | À faire |
|-----------|---------|
| Chaque jour | Vérifier que les services tournent (`./scripts/compose.sh ps`) et que la sauvegarde a eu lieu |
| Chaque semaine | Surveiller l'espace disque, la mémoire et le processeur |
| Chaque mois | Vérifier les nouvelles versions de RUDI (voir le tableau du [README](./README.md#mettre-à-jour-votre-instance-rudi-roob)) |
| Chaque trimestre | Relire la checklist de sécurité, tester une restauration |

Pour monter de version, voir
[Comment mettre à jour mon instance ?](./documentation/cookbook/update-instance-general.md).
