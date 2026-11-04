# Comment installer RUDI sur mon serveur ?

_Cas d'usage_ : je veux héberger ma propre plateforme RUDI, accessible depuis
Internet, pour publier les données de mon territoire.

Ce guide part d'un serveur vide et aboutit à une plateforme en service : un
portail où l'on peut créer un compte, un nœud producteur relié au portail, et
un premier jeu de données publié. Comptez une demi-journée, dont une bonne
partie à attendre que les services démarrent.

L'installation se déroule en trois temps :

| Temps | Étapes | Ce que vous faites |
|-------|--------|--------------------|
| Préparer | [1](#étape-1--récupérer-roob) à [3](#étape-3--configurer-lenvoi-des-e-mails) | Récupérer ROOB, décrire votre instance (domaine, nom du portail, serveur d'e-mails) |
| Installer | [4](#étape-4--installer-la-plateforme) | Lancer l'installation : un script fait tout, ou vous suivez le détail pas à pas |
| Mettre en service | [5](#étape-5--sécuriser-magnolia) à [11](#étape-11--publier-un-premier-jeu-de-données) | Créer le premier administrateur, charger les référentiels, installer le nœud producteur, publier une première donnée |

> **Vocabulaire.** Le *portail* est le site public. Il s'appuie sur des
> *microservices* (acl pour les comptes, strukture pour les organisations,
> kalim pour la réception des métadonnées…), sur **Dataverse** qui indexe les
> métadonnées des jeux de données, et sur **Magnolia**, le CMS des actualités et
> des pages éditoriales. Le *nœud producteur* est l'outil avec lequel une
> organisation publie ses jeux de données vers le portail. Le schéma complet est
> dans [PRODUCTION-DEPLOYMENT.md](../../PRODUCTION-DEPLOYMENT.md#architecture).

---

## Avant de commencer

### Le serveur

- Linux (Ubuntu 22.04 LTS ou Debian 12 et plus récents)
- 8 cœurs, 32 Go de RAM et 500 Go de disque SSD au minimum ; 16 cœurs et 64 Go
  de RAM pour une instance très utilisée
- Ports 80 et 443 ouverts depuis Internet. Aucun autre port n'est publié : tout
  passe par Traefik, qui sert les services en HTTPS.

Installez Docker et les outils utilisés par les scripts :

```bash
curl -fsSL https://get.docker.com | sudo sh
sudo usermod -aG docker $USER && newgrp docker
sudo apt install git openssl openjdk-17-jdk python3 curl gettext-base
```

`openjdk-17-jdk` fournit `keytool`, qui fabrique les keystores ;
`gettext-base` fournit `envsubst`, qui remplit les modèles de configuration.

### Les noms de domaine

Créez ces entrées DNS **avant l'installation**, toutes vers l'adresse IP du
serveur. Au premier démarrage, Traefik demande les certificats HTTPS à Let's
Encrypt, qui vérifie que chaque nom pointe bien vers votre serveur.

| Nom | Service |
|-----|---------|
| `rudi.<domaine>` | Portail |
| `dataverse.<domaine>` | Dataverse |
| `magnolia.<domaine>` | Magnolia, l'interface d'édition des contenus |
| `producteur.<domaine>` | Nœud producteur |

Les noms de Dataverse et Magnolia peuvent être différents (variables
`DATAVERSE_DOMAIN` et `MAGNOLIA_DOMAIN`, [étape 2](#étape-2--configurer-linstance)).
Le nœud producteur peut porter n'importe quel nom.

Vérifiez avant de continuer :

```bash
dig +short rudi.mondomaine.fr   # doit afficher l'adresse IP du serveur
```

### Ce qu'il vous faut sous la main

- une adresse e-mail de contact technique, pour Let's Encrypt ;
- les paramètres d'un serveur SMTP pour l'envoi des e-mails (hôte, port,
  identifiant, mot de passe, adresse d'expédition) ;
- un endroit sûr, hors du serveur, pour sauvegarder les secrets générés
  pendant l'installation.

---

## Étape 1 — Récupérer ROOB

```bash
git clone https://github.com/rudi-platform/rudi-out-of-the-box.git
cd rudi-out-of-the-box
./scripts/check-prerequisites.sh
```

Toutes les commandes de ce guide se lancent depuis ce répertoire.
`check-prerequisites.sh` signale les outils manquants.

## Étape 2 — Configurer l'instance

La configuration propre à votre instance est dans le fichier `.env`. Il n'est
pas versionné : `git pull` ne le modifie jamais.

```bash
cp .env.example .env
```

Renseignez au minimum :

```
base_dn=mondomaine.fr
LETSENCRYPT_EMAIL=admin@mondomaine.fr
```

- `base_dn` : le domaine sous lequel les services sont publiés
  (`rudi.mondomaine.fr`, `dataverse.mondomaine.fr`…).
- `LETSENCRYPT_EMAIL` : obligatoire. Let's Encrypt y envoie ses avis
  d'expiration de certificats.
- `rudi_version` et `dataverse_version` : laissez les valeurs du fichier, ce
  sont celles que cette version de ROOB a été testée avec.

Les autres variables sont facultatives. Vides, elles prennent la valeur par
défaut indiquée :

| Variable | Par défaut | À quoi elle sert |
|----------|------------|------------------|
| `RUDI_TEAM_NAME`, `RUDI_PROJECT_NAME` | `RUDI` | Nom de votre portail, affiché sur le site et dans les e-mails (« L'équipe RUDI ») |
| `RUDI_CONTACT_URL` | `mailto:<LETSENCRYPT_EMAIL>` | Lien « contactez-nous » des e-mails envoyés par le portail |
| `RUDI_PRIVACY_POLICY_URL` | `https://rudi.<base_dn>/` | Lien vers votre politique de confidentialité, dans le formulaire de consentement aux données personnelles |
| `DATAVERSE_DOMAIN`, `MAGNOLIA_DOMAIN` | `dataverse.<base_dn>`, `magnolia.<base_dn>` | Noms publics de Dataverse et de Magnolia |
| `KONSENT_S3_*` | vides | Stockage S3 des consentements signés. Sans lui, les usagers ne peuvent pas donner leur consentement à l'accès à leurs données personnelles (selfdata) ; le reste du portail fonctionne |

Vous pourrez modifier ces valeurs plus tard : relancez alors
`./scripts/prepare-properties.sh` puis `./scripts/compose.sh restart`. Les
services ne relisent leur configuration qu'au démarrage.

## Étape 3 — Configurer l'envoi des e-mails

Le portail envoie des e-mails pour activer les comptes, réinitialiser les mots
de passe et prévenir des demandes à traiter. Sans eux, personne ne peut créer
de compte. Renseignez votre serveur SMTP dans `.env.smtp` :

```bash
cp .env.smtp.example .env.smtp
# éditer .env.smtp : SMTP_HOST, SMTP_PORT, SMTP_USERNAME, SMTP_PASSWORD, SMTP_FROM…
```

`SMTP_FROM` doit être une adresse que votre compte SMTP a le droit d'utiliser.

Si vous n'avez pas encore de serveur SMTP, vous pouvez sauter cette étape pour
tester : les e-mails seront capturés par MailHog sans être envoyés (voir
[Comment configurer l'envoi de mails ?](./configuration-mail.md)).

---

## Étape 4 — Installer la plateforme

Cette étape génère les secrets de votre instance, prépare la configuration,
démarre les services et initialise Dataverse. Elle est entièrement automatisée :

```bash
./scripts/deploy.sh
```

Le script dure de 10 à 20 minutes, surtout pour télécharger les images et
attendre que Dataverse démarre. Il affiche à la fin l'adresse des services et
vérifie qu'ils répondent. Un service qui ne répond pas encore est souvent
simplement en train de démarrer : attendez quelques minutes et ouvrez le
portail dans un navigateur.

**Sauvegardez dès maintenant `.env`** hors du serveur : il contient les mots de
passe générés, sans lesquels vos données deviennent inutilisables (voir
[Sauvegarder votre instance](#sauvegarder-votre-instance)).

Ce que fait le script, et comment le faire à la main, est détaillé ci-dessous.
Si `deploy.sh` s'est bien terminé, passez directement à
l'[étape 5](#étape-5--sécuriser-magnolia).

<details>
<summary><strong>Installation pas à pas</strong> (ce que fait <code>deploy.sh</code>)</summary>

#### a. Créer les répertoires de données

```bash
mkdir -p data/{rudi,dataverse,magnolia,producer} data/solr/solr-data
mkdir -p database-data/{rudi,dataverse,magnolia} traefik logs
sudo chown -R 8983:8983 data/solr       # Solr tourne avec l'utilisateur 8983
sudo chown -R 5001:5001 data/producer   # le nœud producteur tourne avec l'utilisateur 5001
```

#### b. Générer les secrets

```bash
./scripts/generate-passwords.sh
```

Ajoute à la fin de `.env` un bloc « Generated secrets » : mots de passe des
bases de données, des comptes techniques et des keystores. La liste est dans
[Identifiants de connexion](../identifiants.md).

#### c. Générer les keystores

```bash
./scripts/generate-ssl-keystores.sh
```

Les keystores contiennent les clés qui chiffrent les échanges entre services,
signent les jetons de connexion et chiffrent certaines données. Ceux qui
protègent des données ne sont jamais écrasés une fois créés : les régénérer
rendrait ces données illisibles. Détail dans
[PRODUCTION-DEPLOYMENT.md](../../PRODUCTION-DEPLOYMENT.md#keystores).

#### d. Préparer les fichiers de configuration

```bash
./scripts/prepare-database-init.sh
./scripts/prepare-properties.sh
```

Ces scripts remplissent les modèles de configuration (`*.template`) avec les
valeurs de `.env` et `.env.smtp` : configuration des microservices, de
Traefik, et scripts SQL de création des bases.

#### e. Préparer Traefik

```bash
touch traefik/acme.json && chmod 600 traefik/acme.json   # stockage des certificats
docker network create traefik
```

#### f. Démarrer les bases de données

À partir d'ici, les services se pilotent avec `./scripts/compose.sh`, qui
appelle `docker compose` avec tous les fichiers de la plateforme (et MailHog si
`.env.smtp` est absent) :

```bash
./scripts/compose.sh up -d database dataverse-database magnolia-database
sleep 60
```

#### g. Démarrer Dataverse et Magnolia

```bash
./scripts/compose.sh up -d reverse-proxy solr dataverse magnolia
```

Dataverse met 3 à 5 minutes à démarrer. Il doit être initialisé avant le
portail, car les microservices ont besoin de son jeton d'accès (« token API »).

#### h. Initialiser Dataverse

```bash
./scripts/init-dataverse.sh
./scripts/prepare-properties.sh
```

`init-dataverse.sh` crée l'administrateur de Dataverse et écrit son token API
dans `.env`, charge la description des métadonnées RUDI et crée les collections
qui recevront les jeux de données. `prepare-properties.sh` reporte ensuite le
token dans la configuration des microservices. Le détail est dans
[Comment configurer Dataverse et Solr ?](./configuration-dataverse.md).

#### i. Démarrer le portail

```bash
./scripts/compose.sh up -d
```

Jusqu'à l'étape suivante, les logs des microservices affichent des erreurs
`[invalid_client]` : c'est normal.

#### j. Appliquer les secrets des microservices

Au premier démarrage, ACL crée les comptes techniques des microservices avec un
mot de passe par défaut. On les remplace par les secrets générés :

```bash
until docker exec rudiplatform-database-1 psql -U rudi -d rudi \
  -c "SELECT 1 FROM acl_data.user_ WHERE login='kalim';" &>/dev/null; do
  echo "Attente du démarrage d'ACL..."; sleep 10
done

docker exec -i rudiplatform-database-1 psql -U rudi -d rudi < config/acl/03-oauth-secrets.sql
./scripts/compose.sh restart acl kalim strukture konsult kos projekt selfdata konsent apigateway
```

</details>

---

## Étape 5 — Sécuriser Magnolia

Magnolia démarre avec un compte administrateur `superuser` dont le mot de passe
est `superuser`. **Changez-le tout de suite** : tant que ce n'est pas fait,
n'importe qui peut prendre la main sur les contenus du portail.

1. Ouvrez `https://magnolia.<domaine>/.magnolia/admincentral` et connectez-vous
   avec `superuser` / `superuser`.
2. **Security** → **Users** → `system` → `superuser`, saisissez un nouveau mot
   de passe, **Save**.

Créez ensuite les comptes des personnes qui rédigeront les actualités et les
pages du portail : voir
[Comment configurer Magnolia CMS pour RUDI ?](./configuration-magnolia.md).

## Étape 6 — Créer le premier administrateur

Le portail n'a aucun compte à l'installation. Le premier administrateur se crée
directement dans la base de données ; les suivants pourront s'inscrire sur le
portail.

```bash
docker exec -it rudiplatform-database-1 psql -U rudi -d rudi
```

Dans la console PostgreSQL, adaptez puis collez (le mot de passe est chiffré par
`crypt`) :

```sql
INSERT INTO acl_data.user_ (uuid, company, firstname, lastname, login, password, type)
VALUES (gen_random_uuid(), 'Mon organisation', 'Prénom', 'Nom',
        'admin@mondomaine.fr', crypt('MotDePasseSecurise123!', gen_salt('bf')), 'PERSON');

INSERT INTO acl_data.user_role (user_fk, role_fk)
SELECT u.id, r.id FROM acl_data.user_ u, acl_data.role r
WHERE u.login = 'admin@mondomaine.fr' AND r.code IN ('ADMINISTRATOR', 'MODERATOR');
```

Quittez avec `\q`, puis connectez-vous au portail avec ce compte.

Ce compte a deux rôles :

- **Administrateur** (`ADMINISTRATOR`) : gère la plateforme (comptes, nœuds,
  référentiels) ;
- **Animateur** (`MODERATOR`) : valide les demandes (nouvelles organisations,
  réutilisations…) dans **« Mes notifications »**. Vous pourrez donner ce rôle à
  d'autres personnes (voir
  [Disposer d'un animateur](./organisations-et-rattachement.md#étape-1--disposer-dun-animateur)).

## Étape 7 — Charger les thèmes et les licences

Le portail classe les jeux de données par thème et affiche leur licence. Ces
deux listes de référence (« vocabulaires ») sont livrées avec RUDI mais pas
chargées à l'installation :

```bash
./scripts/init-kos.sh --login admin@mondomaine.fr --password 'MotDePasseSecurise123!'
```

Sans elles, le portail refuse les jeux de données publiés par les nœuds. Les
thèmes apparaîtront sur l'accueil avec les premiers jeux de données publiés :
d'ici là, la section « Rechercher par thématique » reste en chargement. Voir
[Comment initialiser les vocabulaires KOS ?](./configuration-kos.md).

## Étape 8 — Définir les listes du formulaire de réutilisation

Quand un usager déclare une réutilisation (application, étude, carte…), il
choisit dans quatre listes : type de réutilisation, échelle territoriale, public
cible et accompagnement souhaité. C'est à vous de définir leurs valeurs, dans un
fichier JSON :

```bash
cp config/projekt/referentiels.example.json config/projekt/referentiels.json
nano config/projekt/referentiels.json
```

Chaque valeur a un `code` (identifiant stable, 30 caractères au plus), un
`label` (le texte affiché) et un `order` (sa position dans la liste) :

```json
{
  "types": [
    { "code": "traitement", "label": "Traitement de données", "order": 1 },
    { "code": "application", "label": "Application", "order": 2 }
  ],
  "territorial_scales": [ … ],
  "target_audiences": [ … ],
  "supports": [ … ]
}
```

Envoyez ensuite le fichier au portail. `--dry-run` montre ce qui va changer,
sans rien modifier :

```bash
./scripts/init-projekt.sh --login admin@mondomaine.fr --password 'MotDePasseSecurise123!' --dry-run
./scripts/init-projekt.sh --login admin@mondomaine.fr --password 'MotDePasseSecurise123!'
```

Pour modifier les listes plus tard, éditez le fichier et relancez le script. Il
ne supprime jamais une valeur, car des réutilisations l'utilisent peut-être ;
pour la retirer du formulaire, ajoutez-lui `"closed": true`.

<details>
<summary>Faire la même chose avec l'API du portail</summary>

```bash
set -a; source .env; set +a
TOKEN=$(curl -s -X POST "https://rudi.$base_dn/authenticate" \
  --data-urlencode "login=admin@mondomaine.fr" \
  --data-urlencode 'password=MotDePasseSecurise123!' \
  | python3 -c "import sys,json; print(json.load(sys.stdin)['jwtToken'].replace('Bearer ',''))")
API="https://rudi.$base_dn/projekt/v1"

# Lister les valeurs (listes : types, territorial-scales, target-audience, supports)
curl -s -H "Authorization: Bearer $TOKEN" "$API/types?limit=1000"

# Ajouter une valeur
curl -s -X POST "$API/types" -H "Authorization: Bearer $TOKEN" \
  -H "Content-Type: application/json" \
  -d '{"code": "application", "label": "Application", "order": 2, "opening_date": "2026-01-01T00:00:00"}'

# Modifier ou retirer une valeur : renvoyer l'objet complet, avec son uuid, en
# changeant label, order ou closing_date (PUT $API/<liste>/<uuid> ;
# pour target-audience : PUT $API/target-audience)
```

</details>

## Étape 9 — Installer le nœud producteur

Le nœud producteur est l'outil avec lequel une organisation décrit ses jeux de
données, dépose ses fichiers et les publie sur le portail. ROOB en installe un
sur le même serveur.

Le nœud doit d'abord être **déclaré** sur le portail, qui lui attribue un compte
technique ; il peut ensuite **démarrer** avec ce compte.

```bash
# 1. Déclarer le nœud (écrit ses identifiants dans .env)
./scripts/deploy-producer.sh \
  --domain producteur.mondomaine.fr \
  --login admin@mondomaine.fr \
  --password 'MotDePasseSecurise123!' \
  --label "Mon organisation"

# 2. Démarrer le nœud
docker compose -f docker-compose-producer.yml up -d
```

L'interface d'administration du nœud, le *manager*, démarre avec un compte
dont le mot de passe est le même pour toutes les installations. Remplacez-le
par vos propres identifiants :

```bash
SU=$(curl -s --json '{"usr": "admin", "pwd": "MotDePasseManager!"}' \
  https://producteur.mondomaine.fr/manager/api/open/hash-credentials)
echo "SU=$SU" > config/producer/manager.env
docker compose -f docker-compose-producer.yml up -d producer-manager
```

Connectez-vous ensuite au manager sur `https://producteur.mondomaine.fr/manager/`
avec `admin` et ce mot de passe. Le détail, et la déclaration manuelle, sont
dans [Comment déployer et déclarer un nœud producteur RUDI ?](./configuration-producer-node.md).

## Étape 10 — Déclarer l'organisation productrice

Sur le portail, chaque jeu de données est publié au nom d'une organisation, qui
doit exister sur le portail et être autorisée à publier par ce nœud :

1. dans le manager du nœud, créez l'organisation : le nœud demande aussitôt au
   portail de créer l'organisation et de la rattacher au nœud ;
2. sur le portail, en animateur, acceptez ces deux demandes dans **« Mes
   notifications »**.

Le pas à pas, et la création d'une organisation depuis le portail, sont dans
[Comment déclarer une organisation productrice et la rattacher à un nœud ?](./organisations-et-rattachement.md).

## Étape 11 — Publier un premier jeu de données

Pour vérifier toute la chaîne, publiez un petit jeu de données depuis le
manager du nœud et retrouvez-le sur le portail : voir
[Publier un premier jeu de données de test](./cycle-de-vie-donnees.md#publier-un-premier-jeu-de-données-de-test).

Votre plateforme est en service. Pour la suite :

- [Comment fonctionnent les réutilisations sur le portail RUDI ?](./reutilisations.md)
- [Comment personnaliser la page d'accueil ?](./configuration-welcome-page.md)
- [Comment mettre à jour mon instance ?](./update-instance-general.md)

---

## Sauvegarder votre instance

Sauvegardez hors du serveur, et dès l'installation :

- `.env` et `.env.smtp` : configuration et mots de passe générés ;
- les keystores `config/*/*.jks` ;
- `config/producer/manager.env` ;
- `config/magnolia/default/magnolia-activation-keypair.properties`, créé par
  Magnolia à son premier démarrage.

Sans ces fichiers, une partie des données (consentements, données
personnelles, accès aux fichiers restreints) devient illisible, et l'instance
ne peut pas être réinstallée à l'identique. Mettez ensuite en place des
sauvegardes régulières des bases et des fichiers : voir
[Comment faire persister et sauvegarder mes données ?](./data-persistence.md).

## Gérer la plateforme au quotidien

```bash
./scripts/compose.sh ps                 # état des services
./scripts/compose.sh logs -f kalim      # suivre les logs d'un service
./scripts/compose.sh restart acl        # redémarrer un service
./scripts/compose.sh stop               # tout arrêter (les données sont conservées)
./scripts/compose.sh up -d              # tout démarrer

docker compose -f docker-compose-producer.yml ps   # le nœud producteur
```

## Pour aller plus loin

- [Architecture, routage, secrets et checklist de sécurité](../../PRODUCTION-DEPLOYMENT.md)
- [Référence des scripts](../../scripts/README.md)
- [Identifiants de connexion](../identifiants.md)
- [Dépannage](../../TROUBLESHOOTING.md)
- [Comment une donnée est-elle publiée sur le portail RUDI ?](./cycle-de-vie-donnees.md)
- [Comment configurer l'envoi de mails ?](./configuration-mail.md)
- [Comment mettre en place un SSO ?](./configuration-sso.md)
- [Comment configurer les logs ?](./configuration-logs.md)
