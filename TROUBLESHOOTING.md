# Dépannage de la plateforme RUDI

Cette page aide à diagnostiquer les problèmes les plus courants d'une instance
ROOB. Chaque entrée décrit ce que vous constatez, la cause probable et la
marche à suivre.

## Premiers réflexes

Lancez ces commandes depuis le répertoire de ROOB.

**1. Tous les services tournent-ils ?**

```bash
./scripts/compose.sh ps
docker compose -f docker-compose-producer.yml ps
```

Un service `Restarting` ou `Exited` est le premier suspect. Juste après un
démarrage, attendez quelques minutes : Dataverse met jusqu'à 5 minutes à
démarrer, les microservices 1 à 2 minutes.

**2. Que disent ses logs ?**

```bash
./scripts/compose.sh logs --tail=200 kalim          # un service
./scripts/compose.sh logs --tail=50 | grep -i error  # toutes les erreurs récentes
```

Les logs des microservices sont très verbeux (requêtes SQL `Hibernate`, en
particulier) : cherchez les lignes `ERROR` et les lignes `Caused by` des traces
d'erreur.

**3. Cherchez votre symptôme ci-dessous.**

| Ce que vous constatez | Voir |
|-----------------------|------|
| Le navigateur signale un certificat invalide | [Certificat invalide](#le-navigateur-signale-un-certificat-invalide-ou-auto-signé) |
| Toutes les pages du portail mènent à « non autorisé » | [Redirection vers /not-authorized](#toutes-les-pages-redirigent-vers-not-authorized) |
| Un service redémarre en boucle | [Service qui ne démarre pas](#un-service-ne-démarre-pas-ou-redémarre-en-boucle) |
| Les usagers ne reçoivent pas d'e-mail | [E-mails](#les-e-mails-ne-partent-pas) |
| Des boutons manquent, des actions échouent alors qu'on est connecté | [Jetons de connexion](#des-boutons-manquent-ou-des-actions-échouent-alors-quon-est-connecté) |
| L'accueil reste en chargement sur les thématiques | [Thématiques](#laccueil-reste-en-chargement-sur-les-thématiques) |
| Le nœud affiche « Refus portail » | [Refus portail](#le-nœud-affiche--refus-portail-) |
| Un jeu de données publié n'apparaît pas sur le portail | [Jeu de données absent](#un-jeu-de-données-publié-napparaît-pas-sur-le-portail) |
| Une fenêtre de décision n'a pas de bouton de validation | [Fenêtre sans validation](#la-fenêtre--accepter-la-demande--ne-propose-que--annuler-) |
| Les listes du formulaire de réutilisation sont vides | [Listes vides](#listes-déroulantes-vides-dans-le-formulaire-de-réutilisation) |

---

## Installation et démarrage

### Le navigateur signale un certificat invalide ou auto-signé

**Ce que vous voyez** : un avertissement de sécurité sur `https://rudi.<domaine>`,
ou le certificat par défaut de Traefik.

**Pourquoi** : Traefik n'a pas pu obtenir de certificat de Let's Encrypt. Soit
le nom de domaine ne pointe pas vers le serveur, soit les ports 80 et 443 ne
sont pas joignables depuis Internet, soit le fichier des certificats n'a pas
les bonnes permissions.

**Que faire** :

```bash
# Le nom pointe-t-il vers le serveur ?
dig +short rudi.mondomaine.fr

# Le fichier des certificats doit être en mode 600
ls -l traefik/acme.json
chmod 600 traefik/acme.json

# L'adresse Let's Encrypt est-elle renseignée ?
grep "email:" traefik/traefik.yml

# Que répond Let's Encrypt ?
grep -i acme logs/traefik/traefik.log | tail -20
```

Après correction, redémarrez Traefik : `./scripts/compose.sh restart reverse-proxy`.
Let's Encrypt limite le nombre de demandes par domaine : après plusieurs échecs,
attendez une heure avant de réessayer. Voir aussi
[treafik-certificat-ssl.md](documentation/cookbook/treafik-certificat-ssl.md).

### Toutes les pages redirigent vers /not-authorized

**Ce que vous voyez** : l'accueil du portail redirige aussitôt vers
`/not-authorized`. Dans les outils de développement du navigateur, la requête
`POST /anonymous` échoue en `405`.

**Pourquoi** : la plateforme a été démarrée sans le fichier
`docker-compose-network.yml`, qui contient les règles de routage. Toutes les
requêtes arrivent alors au serveur web du site, qui ne sait pas les traiter.

**Que faire** : démarrez toujours la plateforme avec `./scripts/compose.sh`,
qui inclut tous les fichiers nécessaires :

```bash
./scripts/compose.sh up -d
```

Pour vérifier : `curl -s -o /dev/null -w "%{http_code}\n" -X POST https://rudi.mondomaine.fr/anonymous`
doit afficher `200`.

### Un service ne démarre pas ou redémarre en boucle

**Que faire**, dans l'ordre :

1. **Lisez ses logs** : `./scripts/compose.sh logs --tail=200 <service>`.
2. **Vérifiez la configuration.** Si les logs mentionnent une valeur comme
   `${DB_ACL}`, la configuration a été générée avant que `.env` contienne les
   secrets :

   ```bash
   grep -c "Generated secrets" .env           # doit afficher 1
   grep -nE '\$\{[A-Z_]+\}' config/*/*.properties   # variables non remplacées
   ./scripts/prepare-properties.sh
   ```

3. **Vérifiez la mémoire** : `free -h` et `docker stats --no-stream`. La
   plateforme a besoin d'au moins 32 Go de RAM.
4. **Redémarrez dans l'ordre** : les microservices ont besoin de la base et du
   registry.

   ```bash
   ./scripts/compose.sh stop
   ./scripts/compose.sh up -d database dataverse-database magnolia-database
   sleep 30
   ./scripts/compose.sh up -d
   ```

### Solr ne démarre pas : « permission denied »

**Pourquoi** : le répertoire `data/solr` doit appartenir à l'utilisateur 8983,
sous lequel tourne Solr.

```bash
sudo chown -R 8983:8983 data/solr
./scripts/compose.sh restart solr
```

### Docker : « Cannot connect to the Docker daemon »

Docker n'est pas démarré, ou votre utilisateur n'a pas le droit de l'utiliser :

```bash
sudo systemctl enable --now docker
sudo usermod -aG docker $USER && newgrp docker
docker ps
```

### Docker : « port is already allocated »

Un autre logiciel du serveur occupe le port 80 ou 443 (souvent un Apache ou un
nginx installé par défaut) :

```bash
sudo ss -tulpn | grep -E ':80 |:443 '
sudo systemctl disable --now apache2 nginx
```

Pour garder votre serveur web existant devant RUDI, voir
[treafik-to-apache.md](documentation/cookbook/treafik-to-apache.md).

### Docker : « no space left on device »

```bash
df -h
docker image prune -a      # supprime les images inutilisées
```

`docker system prune -a` libère plus de place ; il ne touche pas aux
répertoires `data/` et `database-data/`.

---

## Comptes, connexion et e-mails

### Les e-mails ne partent pas

**Ce que vous voyez** : les usagers ne reçoivent pas l'e-mail d'activation de
leur compte ni les notifications. Les logs d'`acl` (ou de kalim, projekt,
selfdata, strukture) contiennent `EMailException catched`, avec par exemple
`535 5.7.8 Error: authentication failed` ou `UnknownHostException: mailhog`.

**Pourquoi**, le plus souvent :

- il n'y a pas de fichier `.env.smtp` : les e-mails partent vers MailHog, qui
  les garde sans les envoyer ;
- l'identifiant ou le mot de passe SMTP est refusé (erreur `535`) ;
- l'adresse d'expédition `SMTP_FROM` n'est pas autorisée pour ce compte SMTP.

**Que faire** :

```bash
# Configuration utilisée par les services
grep -n "mail\." config/acl/acl.properties

# Tester le compte SMTP sans RUDI (paquet swaks)
set -a; source .env.smtp; set +a
swaks --server "$SMTP_HOST:$SMTP_PORT" --tls --auth LOGIN \
  --auth-user "$SMTP_USERNAME" --auth-password "$SMTP_PASSWORD" \
  --from "$SMTP_FROM" --to vous@exemple.fr

# Après correction de .env.smtp
./scripts/prepare-properties.sh
./scripts/compose.sh restart acl kalim projekt selfdata strukture
```

Une inscription dont l'e-mail n'a pas pu partir est annulée : l'usager peut se
réinscrire avec la même adresse. Voir
[Comment configurer l'envoi de mails ?](documentation/cookbook/configuration-mail.md).

### Des boutons manquent ou des actions échouent alors qu'on est connecté

**Ce que vous voyez** : connecté, un usager ne voit pas certains boutons (par
exemple « Créer une organisation ») ou ses actions échouent (erreur 403). Les
logs des microservices répètent
`JwtRequestFilter - Le token n'est pas un token JWT valide.`

**Pourquoi** : le portail identifie les usagers par un jeton de connexion
(JWT), signé par acl avec la clé de `config/acl/rudi-jwt.jks`. Le jeton
présenté par le navigateur a été signé avec une autre clé : acl a été
redémarré sans ce keystore (il prend alors une clé au hasard, différente à
chaque démarrage), ou le keystore a changé.

**Que faire** :

```bash
ls -l config/acl/rudi-jwt.jks                       # le keystore existe-t-il ?
grep "security.jwt" config/acl/acl.properties       # est-il configuré ?

./scripts/generate-ssl-keystores.sh                 # le crée s'il manque
./scripts/prepare-properties.sh
./scripts/compose.sh restart acl
```

Les usagers doivent ensuite se déconnecter et se reconnecter. Voir
[configuration-acl-jwt.md](documentation/cookbook/configuration-acl-jwt.md).

### Personne ne peut administrer le portail

Le portail n'a aucun compte à l'installation : créez le premier administrateur
comme indiqué à
l'[étape 6 du guide d'installation](documentation/cookbook/roob-to-prod.md#étape-6--créer-le-premier-administrateur).

---

## Catalogue et publication des données

### L'accueil reste en chargement sur les thématiques

**Ce que vous voyez** : la section « Rechercher par thématique » de l'accueil
tourne sans fin ; sur les fiches des jeux de données, le thème s'affiche sous
forme de code, comme `[economy]`.

**Pourquoi** : le portail n'affiche que les thèmes qui ont au moins un jeu de
données publié, qu'il lit dans les « facettes » de la recherche Dataverse.
Tant qu'aucun jeu de données n'est publié, la liste est vide et la section
reste en chargement (anomalie connue de RUDI) : c'est normal sur une
installation neuve. Si des jeux de données sont publiés, les facettes ne sont
pas configurées (initialisation de Dataverse interrompue) ou les thèmes ne
sont pas chargés.

**Que faire** :

```bash
./scripts/init-dataverse.sh      # ne refait que ce qui manque
./scripts/init-kos.sh --login <admin> --password '<mot de passe>'

# Avec au moins un jeu de données publié, le portail doit renvoyer des thèmes
A=$(curl -s -X POST https://rudi.mondomaine.fr/anonymous | python3 -c "import sys,json; print(json.load(sys.stdin)['jwtToken'].replace('Bearer ',''))")
curl -s -H "Authorization: Bearer $A" "https://rudi.mondomaine.fr/konsult/v1/datasets/metadatas/facets?facets=theme"
```

Rechargez ensuite l'accueil.

### Le nœud affiche « Refus portail »

**Ce que vous voyez** : dans le manager du nœud, la publication d'un jeu de
données se termine par « Refus portail ».

**Pourquoi** : kalim, le service qui reçoit les jeux de données, les a rejetés.
Le motif est enregistré dans la base :

```bash
docker exec rudiplatform-database-1 psql -U rudi -d rudi -c "
SELECT error_date, code, field_name, message FROM kalim_data.integration_request_error
ORDER BY error_date DESC LIMIT 10;"
```

| Code | Signification | Que faire |
|------|---------------|-----------|
| `ERR-113` | L'organisation productrice est inconnue du portail | Déclarer et rattacher l'organisation : [organisations-et-rattachement.md](documentation/cookbook/organisations-et-rattachement.md) |
| `ERR-307` avec un champ (`type`, `theme`, `licence`…) | La valeur n'est pas dans les listes de référence du portail (type de fichier, thème ou licence inconnus) | Charger les thèmes et licences (`init-kos.sh`), ou corriger la valeur dans le nœud |
| `ERR-500` | Erreur technique | Lire les logs de kalim : `./scripts/compose.sh logs --tail=300 kalim` |

**Cas fréquent** : un `ERR-500` avec, dans les logs de kalim,
`403 Forbidden from POST http://dataverse:8080/api/dataverses/rudi_data/datasets`.
Malgré le code 403, ce n'est pas un problème de droits : Dataverse a refusé le
jeu de données parce qu'une valeur est invalide. La cause la plus fréquente est
une **adresse e-mail de contact au domaine fictif** (par exemple
`contact@domaine.tld`), que Dataverse refuse. Corrigez le contact dans le
manager du nœud, puis republiez. Si ce n'est pas l'adresse, vérifiez les champs
obligatoires : titre, producteur, description.

### Un jeu de données publié n'apparaît pas sur le portail

**Pourquoi** : la chaîne de publication est incomplète. Les causes habituelles
sont des thèmes et licences non chargés, une initialisation de Dataverse
inachevée, ou un jeton d'accès à Dataverse que les microservices n'ont pas
reçu.

**Que faire** : consultez d'abord le rapport de publication dans le manager du
nœud (voir aussi [Refus portail](#le-nœud-affiche--refus-portail-)), puis :

```bash
# Dataverse est-il initialisé ? (bloc rudi chargé, collections présentes)
docker exec rudiplatform-dataverse-1 curl -s http://localhost:8080/api/metadatablocks/rudi | head -c 200; echo
for c in rudi_data rudi_archive rudi_media_data; do
  docker exec rudiplatform-dataverse-1 curl -s -o /dev/null -w "$c : %{http_code}\n" \
    http://localhost:8080/api/dataverses/$c
done

# Les microservices ont-ils le jeton de Dataverse ? (les deux valeurs doivent être identiques)
grep "^DATAVERSE_API_TOKEN=" .env
grep "dataverse.api.token" config/kalim/kalim.properties
```

Si un élément manque :

```bash
./scripts/init-dataverse.sh
./scripts/prepare-properties.sh
./scripts/compose.sh restart kalim apigateway konsult projekt selfdata strukture
```

Le parcours complet d'une donnée est décrit dans
[cycle-de-vie-donnees.md](documentation/cookbook/cycle-de-vie-donnees.md).

### Les métadonnées du nœud n'arrivent pas au portail

**Pourquoi** : le nœud n'arrive pas à s'authentifier auprès du portail, ou ne
connaît pas son adresse.

```bash
# Identifiants du compte technique du nœud
grep -E "^PRODUCER_(DOMAIN|NODE_UUID|PASSWORD_B64)=" .env

# Adresse du portail vue par le nœud
docker exec rudiplatform-producer-catalog printenv PORTAL_URL

# Ce que reçoit le portail
./scripts/compose.sh logs --tail=200 kalim | grep -i -E "error|integration"
```

Le compte technique du nœud a pour identifiant `PRODUCER_NODE_UUID` et pour mot
de passe `PRODUCER_PASSWORD` (voir
[configuration-producer-node.md](documentation/cookbook/configuration-producer-node.md)).
Si ces identifiants ont été perdus, il faut déclarer un nouveau nœud avec
`deploy-producer.sh`, puis refaire les demandes d'organisation et de
rattachement.

### Le nœud ne démarre pas : l'image ne se télécharge pas

**Ce que vous voyez** : `docker compose -f docker-compose-producer.yml up -d`
échoue au téléchargement de l'image, par exemple avec `425 Too Early` ou
`unauthorized`.

**Pourquoi** : le dépôt d'images configuré ne répond pas.

**Que faire** : l'image du nœud est publiée sur deux dépôts. Dans `.env`,
essayez l'autre valeur de `rudinode_image`, puis relancez la commande :

```
rudinode_image=ghcr.io/rudi-platform/rudinode
# ou
rudinode_image=registry.aqmo.org/public-rudi/public-packages/rudinode
```

### Le manager du nœud : « incorrect signature for this JWT »

**Pourquoi** : le manager signe ses requêtes vers le catalog et le storage avec
une clé dont ils gardent la partie publique en mémoire. Si le manager a changé
de clé (son conteneur recréé sans clé conservée), ses requêtes sont refusées.

**Que faire** : vérifiez que `producer-manager` a bien
`SAFE_DIR: /data/safe/manager` dans `docker-compose-producer.yml` (la clé est
alors conservée), puis faites relire la clé au catalog et au storage :

```bash
docker compose -f docker-compose-producer.yml up -d producer-manager
docker compose -f docker-compose-producer.yml restart producer-catalog producer-storage
```

---

## Demandes et formulaires

### La fenêtre « Accepter la demande » ne propose que « Annuler »

**Ce que vous voyez** : dans **« Mes notifications »**, l'action « Accepter la
demande » (sur une demande d'organisation, par exemple) ouvre une fenêtre sans
bouton de validation.

**Pourquoi** : c'est une anomalie connue de RUDI. Au démarrage, certains
microservices rechargent les formulaires des demandes, et le formulaire de
certaines actions perd son lien avec la demande. Le formulaire existe toujours,
mais la fenêtre ne le trouve plus.

**Que faire** : cette requête liste les formulaires qui ont perdu leur lien
(dans strukture) :

```bash
docker exec rudiplatform-database-1 psql -U rudi -d rudi -c "
SELECT f.name FROM strukture_data.form_definition f
WHERE f.name ~ '^[a-z-]+__UserTask_[0-9]+__[a-z]+$'
  AND NOT EXISTS (SELECT 1 FROM strukture_data.process_form_definition p
                  WHERE p.form_definition_fk = f.id);"
```

et celle-ci recrée les liens manquants (elle ne fait rien s'il n'en manque
pas). Rechargez ensuite la page :

```bash
docker exec rudiplatform-database-1 psql -U rudi -d rudi -c "
INSERT INTO strukture_data.process_form_definition
  (uuid, process_definition_id, revision, user_task_id, action_name, form_definition_fk)
SELECT gen_random_uuid(), split_part(f.name, '__', 1),
       (SELECT max(p.revision) FROM strukture_data.process_form_definition p
        WHERE p.process_definition_id = split_part(f.name, '__', 1)),
       split_part(f.name, '__', 2), split_part(f.name, '__', 3), f.id
FROM strukture_data.form_definition f
WHERE f.name ~ '^[a-z-]+__UserTask_[0-9]+__[a-z]+$'
  AND NOT EXISTS (SELECT 1 FROM strukture_data.process_form_definition p
                  WHERE p.process_definition_id = split_part(f.name, '__', 1)
                    AND p.user_task_id = split_part(f.name, '__', 2)
                    AND p.action_name = split_part(f.name, '__', 3));"
```

Le problème peut revenir au redémarrage suivant : refaites la vérification
après chaque redémarrage. Il peut aussi toucher les réutilisations : mêmes
requêtes en remplaçant `strukture_data` par `projekt_data`.

### Listes déroulantes vides dans le formulaire de réutilisation

**Ce que vous voyez** : « Type de réutilisation », « Échelle » ou « Public
cible » ne proposent aucune valeur ; « Accompagnement souhaité » ne propose que
« Aucun ».

**Pourquoi** : ces listes ne sont pas remplies à l'installation.

**Que faire** : définissez-les comme indiqué à
l'[étape 8 du guide d'installation](documentation/cookbook/roob-to-prod.md#étape-8--définir-les-listes-du-formulaire-de-réutilisation).

---

## Bases de données

### « database connection refused »

La base n'est pas démarrée, ou pas encore prête :

```bash
./scripts/compose.sh ps database
./scripts/compose.sh logs --tail=100 database
docker exec rudiplatform-database-1 pg_isready -U rudi
```

### « password authentication failed »

**Pourquoi** : les mots de passe de `.env` ne correspondent plus à ceux avec
lesquels la base a été créée. Les utilisateurs de la base ne sont créés qu'une
fois, au tout premier démarrage : si les secrets ont été régénérés ensuite (en
relançant `generate-passwords.sh`, ou `deploy.sh` en acceptant de régénérer),
la base garde les anciens.

**Que faire** : remettez les anciens secrets dans `.env` depuis votre
sauvegarde, puis :

```bash
./scripts/prepare-properties.sh
./scripts/compose.sh restart
```

Sans sauvegarde, il faut changer le mot de passe de chaque utilisateur
PostgreSQL concerné (`ALTER ROLE … PASSWORD '…'`) pour l'aligner sur `.env`.

### « relation does not exist »

**Pourquoi** : les tables d'un microservice n'ont pas été créées. Chaque
microservice crée ou met à jour ses tables à son démarrage.

```bash
./scripts/compose.sh logs acl | grep -i flyway        # erreurs de création des tables
./scripts/compose.sh restart acl kalim konsent kos projekt selfdata strukture
```

---

## Keystores et chiffrement

Les keystores sont décrits dans
[PRODUCTION-DEPLOYMENT.md](PRODUCTION-DEPLOYMENT.md#keystores). Retenez la règle
principale : les keystores HTTPS internes (`rudi-https-certificate.jks`) se
régénèrent sans risque, **les autres jamais** : les données qu'ils protègent
deviendraient illisibles.

### « keystore password was incorrect »

**Pourquoi** : le mot de passe de `.env` ne correspond pas à celui du keystore,
en général parce que les secrets ont été régénérés après la création des
keystores.

**Que faire** :

- si l'erreur concerne un keystore HTTPS interne, supprimez ces keystores et
  régénérez-les :

  ```bash
  find config/ -name "rudi-https-certificate.jks" -delete
  ./scripts/generate-ssl-keystores.sh
  ```

- si elle concerne un autre keystore (`rudi-jwt.jks`, `rudi-consent.jks`,
  `rudi-selfdata.jks`, `rudi-apigateway.jks`), remettez dans `.env` l'ancien mot
  de passe, depuis votre sauvegarde. Ne supprimez le keystore que si vous
  acceptez de perdre les données qu'il protège.

### Un microservice utilise sa clé de développement

**Ce que vous voyez** : konsent, selfdata ou apigateway fonctionnent, mais leurs
logs indiquent `No key entry found for alias`, ou vous constatez qu'ils
chiffrent avec la clé de démonstration incluse dans leur image (mot de passe
`rudi12345`).

**Pourquoi** : le keystore configuré est introuvable dans le conteneur. Ces
microservices utilisent alors, sans erreur, la clé de démonstration de leur
image, qui n'est pas secrète.

**Que faire** :

```bash
# Les keystores doivent être visibles dans les conteneurs
docker exec rudiplatform-konsent-1 ls -l /etc/rudi/config/rudi-consent.jks
docker exec rudiplatform-selfdata-1 ls -l /etc/rudi/config/rudi-selfdata.jks
ls -l config/apigateway/rudi-apigateway.jks

# Les créer s'ils manquent, puis redémarrer
./scripts/generate-ssl-keystores.sh
./scripts/prepare-properties.sh
./scripts/compose.sh restart konsent selfdata apigateway
```

Les données déjà chiffrées avec la clé de démonstration ne seront plus lisibles
avec le nouveau keystore.

### « unable to find valid certification path »

**Pourquoi** : un microservice refuse le certificat interne d'un autre. Les
modèles de configuration demandent d'accepter ces certificats internes
(`trust-all-certs=true`) : le réglage a été modifié dans un fichier généré.

```bash
grep "trust-all-certs" config/*/*.properties
./scripts/prepare-properties.sh      # rétablit les valeurs des modèles
./scripts/compose.sh restart
```

---

## Dataverse

### Les appels à l'API d'administration de Dataverse sont refusés

C'est voulu : pour la sécurité, `/api/admin` et `/api/builtin-users` ne
répondent qu'aux appels venant du conteneur de Dataverse. Passez par
`docker exec` :

```bash
docker exec rudiplatform-dataverse-1 curl -s http://localhost:8080/api/admin/settings
```

### Le schéma de recherche modifié n'est pas pris en compte

Le schéma de `config/solr/collection1/conf/` n'est copié qu'à la première
création de l'index. Voir
[Modifier le schéma de recherche](documentation/cookbook/configuration-dataverse.md#modifier-le-schéma-de-recherche).

### Messages sans gravité dans les logs de Dataverse

| Message | Explication |
|---------|-------------|
| `findRootDataverse … did not retrieve any entities` | Dataverse a été appelé avant d'être initialisé. Disparaît après `init-dataverse.sh` |
| `Jersey … should not consume any entity`, `contains empty path annotation` | Avertissements internes de Dataverse, sans effet |
| `Cannot start JMX connector … No subject alternative names present` | Outil d'administration de Payara, non utilisé |
| `Unable to write GOAWAY … Connection reset by peer` | Un navigateur a fermé la connexion |
| `GRIZZLY0013 … Unknown protocol` suivi de caractères illisibles | Une requête HTTPS est arrivée sur le port HTTP interne. Seul Traefik doit appeler Dataverse |

---

## Performances

### Les services sont très lents

```bash
free -h            # mémoire disponible
df -h              # espace disque
docker stats --no-stream   # consommation de chaque conteneur
```

La plateforme a besoin d'au moins 32 Go de RAM. Si un conteneur consomme toute
la mémoire, vous pouvez le limiter dans le fichier compose concerné
(`deploy.resources.limits.memory`).

---

## Repartir de zéro

Pour tout effacer et réinstaller une plateforme vide, voir
[Repartir de zéro](documentation/cookbook/data-persistence.md#repartir-de-zéro).

---

## Obtenir de l'aide

Avant de demander de l'aide, rassemblez un rapport de diagnostic :

```bash
set -a; source .env; set +a
{
  echo "## Système";       uname -a; docker --version; docker compose version; df -h; free -h
  echo "## Version";       grep -E "^(rudi_version|dataverse_version)=" .env
  echo "## Conteneurs";    docker ps -a --filter name=rudiplatform
  echo "## Erreurs";       ./scripts/compose.sh logs --tail=100 | grep -i error
  echo "## Accès publics"
  for h in rudi dataverse magnolia; do
    curl -s -o /dev/null -w "$h : %{http_code}\n" "https://$h.$base_dn"
  done
} > rudi-diagnostic-$(date +%Y%m%d-%H%M).txt 2>&1
```

Le rapport ne contient pas de mot de passe, mais relisez-le avant de le
partager. Puis :

1. cherchez dans les [tickets existants](https://github.com/rudi-platform/rudi-out-of-the-box/issues) ;
2. sinon, ouvrez un ticket en joignant le message d'erreur, le rapport et les
   étapes qui mènent au problème ;
3. pour les questions d'usage, utilisez les
   [discussions](https://github.com/orgs/rudi-platform/discussions).
