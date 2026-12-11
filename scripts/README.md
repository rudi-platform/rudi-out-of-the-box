# Scripts de déploiement RUDI

Ces scripts installent et initialisent une instance RUDI. Lancez-les depuis la
racine du dépôt : ils lisent leur configuration dans `.env`.

Vous n'avez pas besoin de les connaître tous : le guide
[Comment installer RUDI sur mon serveur ?](../documentation/cookbook/roob-to-prod.md)
indique lequel lancer à chaque étape. Cette page sert de référence.
Les variables de `.env` sont décrites dans [`.env.example`](../.env.example) et à
l'[étape 2 du guide](../documentation/cookbook/roob-to-prod.md#étape-2--configurer-linstance) ;
les fichiers générés, dans
[PRODUCTION-DEPLOYMENT.md](../PRODUCTION-DEPLOYMENT.md#secrets-et-fichiers-générés).

| Script | Rôle | Quand |
|--------|------|-------|
| [`check-prerequisites.sh`](#check-prerequisitessh) | Vérifie les outils nécessaires | Avant l'installation |
| [`compose.sh`](#composesh) | Pilote les services (démarrer, arrêter, logs…) | Au quotidien |
| [`deploy.sh`](#deploysh) | Installation complète automatisée | Première installation |
| [`generate-passwords.sh`](#generate-passwordssh) | Génère les secrets dans `.env` | Première installation |
| [`generate-ssl-keystores.sh`](#generate-ssl-keystoressh) | Génère les keystores | Première installation |
| [`prepare-database-init.sh`](#prepare-database-initsh) | Génère les scripts SQL d'initialisation | Première installation |
| [`prepare-properties.sh`](#prepare-propertiessh) | Génère la configuration des microservices et de Traefik | Installation et après chaque changement de `.env` |
| [`init-dataverse.sh`](#init-dataversesh) | Initialise Dataverse pour RUDI | Première installation |
| [`init-kos.sh`](#init-kossh) | Charge les thèmes et licences | Après la création du premier administrateur |
| [`init-projekt.sh`](#init-projektsh) | Synchronise les listes de référence des réutilisations | Installation et après chaque changement des listes |
| [`deploy-producer.sh`](#deploy-producersh) | Déclare un nœud producteur sur le portail | Avant le démarrage du nœud |

---

## `check-prerequisites.sh`

```bash
./scripts/check-prerequisites.sh
```

Vérifie Docker et Docker Compose, Git, OpenSSL, `keytool` (JDK Java), Python 3,
curl et `envsubst`, et indique comment installer ce qui manque.

---

## `compose.sh`

```bash
./scripts/compose.sh ps                # état des services
./scripts/compose.sh up -d             # tout démarrer
./scripts/compose.sh logs -f kalim     # suivre les logs d'un service
./scripts/compose.sh restart acl       # redémarrer un service
./scripts/compose.sh stop              # tout arrêter (les données sont conservées)
```

Appelle `docker compose` avec tous les fichiers de la plateforme (portail,
Dataverse, Magnolia, routage Traefik) et tous les profils, en ajoutant MailHog
quand `.env.smtp` est absent. Les arguments sont passés tels quels à
`docker compose`. Le nœud producteur se pilote à part :
`docker compose -f docker-compose-producer.yml …`.

---

## `deploy.sh`

Installation automatisée, avec des bases de données vides : c'est
l'[étape 4 du guide](../documentation/cookbook/roob-to-prod.md#étape-4--installer-la-plateforme).

```bash
./scripts/deploy.sh
```

Étapes exécutées :

1. Vérification des prérequis et chargement de `.env` (`LETSENCRYPT_EMAIL` obligatoire)
2. Création des répertoires et de leurs permissions
3. Génération des secrets (`generate-passwords.sh`)
4. Génération des keystores (`generate-ssl-keystores.sh`)
5. Préparation des fichiers de configuration (`prepare-database-init.sh`, `prepare-properties.sh`)
6. Création de `traefik/acme.json` et du réseau Docker `traefik`
7. Démarrage des bases, puis de Dataverse, Solr et Magnolia
8. Initialisation de Dataverse (`init-dataverse.sh`), puis régénération des propriétés
9. Démarrage du portail RUDI
10. Application des secrets OAuth2 des microservices (`config/acl/03-oauth-secrets.sql`)
11. Vérification de l'accessibilité des services

Sans `.env.smtp`, le script démarre aussi MailHog (`docker-compose-mailhog.yml`) :
les e-mails sont capturés et non délivrés.

Si `.env` contient déjà des secrets, le script demande avant de les régénérer.
**Ne pas les régénérer sur une instance qui contient des données.**

---

## `generate-passwords.sh`

```bash
./scripts/generate-passwords.sh
```

Ajoute à la fin de `.env` un bloc « Generated secrets » : mots de passe des
bases, secrets OAuth2 des microservices, mots de passe des keystores, comptes
d'administration, sels de hachage, et une ligne `DATAVERSE_API_TOKEN` vide
(renseignée par `init-dataverse.sh`). La liste complète est dans
[Identifiants de connexion](../documentation/identifiants.md).

Relancé, le script remplace tout ce bloc : à ne faire que sur une installation
vierge. Sauvegarder `.env` de manière sécurisée (par exemple `gpg -c .env`).

---

## `generate-ssl-keystores.sh`

```bash
./scripts/generate-ssl-keystores.sh
```

Génère les keystores PKCS12 des microservices (mode `600`) avec les mots de
passe de `.env`. Le détail des keystores est dans
[PRODUCTION-DEPLOYMENT.md](../PRODUCTION-DEPLOYMENT.md#keystores).

- **HTTPS interne** (`config/<service>/rudi-https-certificate.jks`) : régénérés à
  chaque exécution, à partir de `certs/fullchain.pem` et `certs/privkey.pem`, ou
  d'un certificat auto-signé valable 10 ans. Ils ne servent qu'entre les
  conteneurs : Traefik gère le TLS public.
- **Applicatifs** (JWT, consentements, selfdata, apigateway) : jamais écrasés
  s'ils existent. Les régénérer rendrait illisibles les données déjà chiffrées
  ou signées.

Variables facultatives : `CERT_DIR` (défaut `./certs`), `CERT_FILE` (défaut
`$CERT_DIR/fullchain.pem`), `KEY_FILE` (défaut `$CERT_DIR/privkey.pem`).

---

## `prepare-database-init.sh`

```bash
./scripts/prepare-database-init.sh
```

Génère, à partir des modèles et de `.env` :

- `config/rudi-init/01-usr.sql` : utilisateurs et schémas PostgreSQL, créés au
  premier démarrage du conteneur `database` ;
- `config/acl/03-oauth-secrets.sql` : secrets OAuth2 des microservices, à
  appliquer après les migrations Flyway d'ACL.

À lancer avant le premier démarrage du conteneur `database`.

---

## `prepare-properties.sh`

```bash
./scripts/prepare-properties.sh
```

Génère `config/<service>/<service>.properties` à partir des
`.properties.template`, `traefik/traefik.yml` à partir de
`traefik/traefik.yml.template` et `config/konsult/robots.txt` (adresse du
sitemap) à partir de son modèle. Les valeurs viennent de `.env` et de
`.env.smtp` (MailHog par défaut). Seules les variables de déploiement sont
remplacées : les références internes de Spring Boot (comme
`${server.ssl.key-store-password}`) sont conservées.

À relancer après chaque modification de `.env`, de `.env.smtp` ou d'un modèle,
puis redémarrer les services concernés (les microservices ne relisent leur
configuration qu'au démarrage).

---

## `init-dataverse.sh`

```bash
./scripts/init-dataverse.sh
./scripts/prepare-properties.sh   # reporte le token API dans la configuration

# Options
./scripts/init-dataverse.sh --email contact@mondomaine.fr   # contact des collections (défaut : LETSENCRYPT_EMAIL)
./scripts/init-dataverse.sh --version v3.5.1                # tag rudi-portal de rudi.tsv (défaut : rudi_version)
```

Dataverse étant démarré, le script :

1. initialise Dataverse avec `gdcc/configbaker` : blocs de métadonnées, rôles,
   utilisateur `dataverseAdmin` (mot de passe `DATAVERSE_ADMIN_PASSWORD`),
   collection racine, licences ;
2. écrit le token API de `dataverseAdmin` dans `.env` (`DATAVERSE_API_TOKEN`) ;
3. charge le bloc de métadonnées `rudi` (`rudi.tsv` du dépôt rudi-portal) ;
4. crée et publie les collections `rudi_data`, `rudi_archive` et `rudi_media_data` ;
5. configure les facettes de recherche de `rudi_data`.

Chaque étape déjà faite est sautée : le script peut être relancé. Voir
[Comment configurer Dataverse et Solr ?](../documentation/cookbook/configuration-dataverse.md).

---

## `init-kos.sh`

```bash
./scripts/init-kos.sh --login admin@mondomaine.fr --password 'MotDePasse'

# Ou par variables d'environnement
KOS_ADMIN_LOGIN=admin@mondomaine.fr KOS_ADMIN_PASSWORD='MotDePasse' ./scripts/init-kos.sh

# Autre tag rudi-portal (défaut : rudi_version)
./scripts/init-kos.sh --login admin@mondomaine.fr --password 'MotDePasse' --version v3.5.1
```

Charge les schémas de thèmes (`scheme-keyword.json`) et de licences
(`scheme-licence.json`) du dépôt rudi-portal dans KOS, avec un compte
administrateur du portail. Les schémas déjà présents sont ignorés. Sans eux, le
portail n'affiche pas les tuiles thématiques et kalim rejette les jeux de
données. Voir
[Comment initialiser les vocabulaires KOS ?](../documentation/cookbook/configuration-kos.md).

---

## `init-projekt.sh`

```bash
./scripts/init-projekt.sh --login admin@mondomaine.fr --password 'MotDePasse' --dry-run
./scripts/init-projekt.sh --login admin@mondomaine.fr --password 'MotDePasse'

# Autre fichier
./scripts/init-projekt.sh --login admin@mondomaine.fr --password 'MotDePasse' \
  --file /chemin/referentiels.json
```

Synchronise les listes du formulaire de réutilisation (type, échelle, public
cible, accompagnement souhaité) avec `config/projekt/referentiels.json`, ou à
défaut `config/projekt/referentiels.example.json`. Les entrées sont comparées
par `code` : création si absente, mise à jour du libellé, de l'ordre ou de
l'état (`"closed": true`) sinon. Rien n'est supprimé ; les valeurs du portail
absentes du fichier sont signalées. `--dry-run` affiche les changements sans
les appliquer. Voir
l'[étape 8 du guide](../documentation/cookbook/roob-to-prod.md#étape-8--définir-les-listes-du-formulaire-de-réutilisation).

---

## `deploy-producer.sh`

```bash
./scripts/deploy-producer.sh \
  --domain producteur.mondomaine.fr \
  --login admin@mondomaine.fr \
  --password 'MotDePasse' \
  --label "Mon Organisation Productrice"   # facultatif

docker compose -f docker-compose-producer.yml up -d
```

Déclare le nœud producteur sur le portail, avec un compte administrateur :

1. crée le fournisseur (`POST /strukture/v1/providers`) ;
2. déclare le nœud (`POST /strukture/v1/providers/{uuid}/nodes`) ;
3. crée le compte ROBOT du nœud (`POST /acl/v1/users`, rôle `PROVIDER`), dont le
   login est l'UUID du nœud ;
4. écrit `PRODUCER_DOMAIN`, `PRODUCER_PROVIDER_UUID`, `PRODUCER_NODE_UUID`,
   `PRODUCER_PASSWORD` et `PRODUCER_PASSWORD_B64` dans `.env`.

Chaque exécution déclare un **nouveau** fournisseur et un nouveau nœud. Voir
[Comment déployer et déclarer un nœud producteur RUDI ?](../documentation/cookbook/configuration-producer-node.md).

---

En cas de problème, voir [TROUBLESHOOTING.md](../TROUBLESHOOTING.md).
