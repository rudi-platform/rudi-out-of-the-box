# Comment configurer Dataverse et Solr pour RUDI ?

_Cas d'usage_ : je veux comprendre comment Dataverse est préparé pour RUDI,
le faire à la main, ou vérifier qu'il est bien configuré.

À l'installation, `deploy.sh` s'occupe de tout : vous n'avez à lire cette page
que pour comprendre, vérifier ou réparer.

## À quoi sert Dataverse dans RUDI

**Dataverse** est l'entrepôt des **métadonnées** du catalogue : quand un nœud
producteur publie un jeu de données, le portail (microservice kalim) en
enregistre la description dans Dataverse. Les fichiers eux-mêmes restent sur
le nœud (voir [Comment une donnée est-elle publiée sur le portail RUDI ?](./cycle-de-vie-donnees.md)).
**Solr** est le moteur de recherche de Dataverse.

Dataverse range ces descriptions dans trois **collections** :

| Collection | Contenu |
|------------|---------|
| `rudi_data` | Les jeux de données publiés |
| `rudi_archive` | Les jeux de données supprimés |
| `rudi_media_data` | Les images du portail : logos des organisations, images des réutilisations |

Les métadonnées propres à RUDI (thème, producteur, licence, conditions
d'accès…) sont décrites par un **bloc de métadonnées** `rudi`, défini dans le
fichier `rudi.tsv` du dépôt rudi-portal. Solr doit connaître ces champs : son
schéma, avec les champs `rudi_*`, est dans `config/solr/collection1/conf/`.

| Service | Image (officielle) |
|---------|--------------------|
| `dataverse` | `gdcc/dataverse:${dataverse_version}` |
| `solr` | `solr:9.8.0` |
| `dataverse-database` | `postgres:15.20-bookworm` |
| initialisation (lancée une fois) | `gdcc/configbaker:${dataverse_version}` |

L'interface de Dataverse est `https://dataverse.<domaine>`. Le compte
administrateur est `dataverseAdmin`, avec le mot de passe
`DATAVERSE_ADMIN_PASSWORD` de `.env`. Vous n'avez normalement pas besoin d'y
aller : tout passe par le portail.

---

## Initialiser Dataverse

Dataverse démarre (3 à 5 minutes) :

```bash
./scripts/compose.sh up -d dataverse-database solr dataverse
```

puis s'initialise, une seule fois :

```bash
./scripts/init-dataverse.sh
./scripts/prepare-properties.sh
```

`init-dataverse.sh` fait les cinq opérations décrites ci-dessous et saute
celles qui sont déjà faites : vous pouvez le relancer sans risque. Il écrit le
jeton d'accès de Dataverse (`DATAVERSE_API_TOKEN`) dans `.env`, et
`prepare-properties.sh` le transmet aux microservices.

<details>
<summary><strong>Faire la même chose à la main</strong></summary>

Pour des raisons de sécurité, l'API d'administration de Dataverse n'accepte
que les appels venant du conteneur lui-même : les commandes passent donc par
`docker exec`.

```bash
set -a; source .env; set +a
dv() { docker exec -i rudiplatform-dataverse-1 curl -s "$@"; }
```

**1. Installer la base de Dataverse.** Cette commande charge les blocs de
métadonnées standards, les rôles, la collection racine et les licences, et crée
l'administrateur `dataverseAdmin` avec le mot de passe de `.env` :

```bash
cat > /tmp/user-admin.json << EOF
{"firstName":"Dataverse","lastName":"Admin","userName":"dataverseAdmin","affiliation":"RUDI","position":"Admin","email":"$LETSENCRYPT_EMAIL"}
EOF

docker run --rm --network container:rudiplatform-dataverse-1 \
  -e DATAVERSE_URL=http://localhost:8080 \
  -e DV_PASSWORD="$DATAVERSE_ADMIN_PASSWORD" \
  -v /tmp/user-admin.json:/scripts/bootstrap/base/data/user-admin.json:ro \
  "gdcc/configbaker:${dataverse_version}" \
  sh -c 'cd /scripts/bootstrap/base && ./setup-all.sh -p="$DV_PASSWORD"'
```

La sortie contient le jeton d'accès : `"apiToken":"xxxxxxxx-xxxx-…"`.

**2. Transmettre le jeton aux microservices.**

```bash
sed -i "s/^DATAVERSE_API_TOKEN=.*/DATAVERSE_API_TOKEN=<jeton>/" .env
set -a; source .env; set +a
./scripts/prepare-properties.sh
```

**3. Charger le bloc de métadonnées `rudi`**, dans la version de RUDI utilisée :

```bash
curl -fsSL "https://raw.githubusercontent.com/rudi-platform/rudi-portal/${rudi_version}/rudi-facet/rudi-facet-kaccess/src/main/resources/metadata/rudi.tsv" \
  | dv -X POST -H "Content-type: text/tab-separated-values" --data-binary @- \
      http://localhost:8080/api/admin/datasetfield/load

dv http://localhost:8080/api/metadatablocks/rudi | head -c 200   # vérification
```

**4. Créer les collections.** La collection racine doit être publiée d'abord.
Chaque collection est ensuite créée, associée à ses blocs de métadonnées
(`citation` et `rudi` pour les jeux de données, `citation` seul pour les
images), puis publiée :

```bash
dv -X POST -H "X-Dataverse-key: $DATAVERSE_API_TOKEN" \
  http://localhost:8080/api/dataverses/:root/actions/:publish

for entry in 'rudi_data:RUDI Data:["citation","rudi"]' 'rudi_archive:RUDI Archive:["citation","rudi"]' 'rudi_media_data:RUDI Media:["citation"]'; do
  alias=${entry%%:*}; rest=${entry#*:}; name=${rest%%:*}; blocks=${rest#*:}

  dv -X POST -H "X-Dataverse-key: $DATAVERSE_API_TOKEN" -H "Content-type: application/json" \
    http://localhost:8080/api/dataverses/:root \
    -d "{\"alias\":\"$alias\",\"name\":\"$name\",\"dataverseType\":\"UNCATEGORIZED\",\"dataverseContacts\":[{\"contactEmail\":\"$LETSENCRYPT_EMAIL\"}]}"

  dv -X POST -H "X-Dataverse-key: $DATAVERSE_API_TOKEN" -H "Content-type: application/json" \
    http://localhost:8080/api/dataverses/$alias/metadatablocks -d "$blocks"

  dv -X POST -H "X-Dataverse-key: $DATAVERSE_API_TOKEN" \
    http://localhost:8080/api/dataverses/$alias/actions/:publish
done
```

**5. Configurer les facettes de recherche.** Le portail lit la liste des
thèmes et des producteurs dans les « facettes » de la recherche Dataverse, qui
ne renvoie que celles configurées sur la collection. Sans elles, la section
« Rechercher par thématique » de l'accueil reste en chargement :

```bash
dv -X POST -H "X-Dataverse-key: $DATAVERSE_API_TOKEN" -H "Content-type: application/json" \
  http://localhost:8080/api/dataverses/rudi_data/facets \
  -d '["rudi_theme","rudi_keywords","rudi_producer_organization_name","rudi_temporal_spread_start_date","rudi_temporal_spread_end_date","rudi_producer_organization_id"]'

dv -H "X-Dataverse-key: $DATAVERSE_API_TOKEN" http://localhost:8080/api/dataverses/rudi_data/facets   # vérification
```

</details>

---

## Vérifier que le portail parle à Dataverse

```bash
set -a; source .env; set +a

# Dataverse répond aux microservices
docker exec rudiplatform-kalim-1 curl -s http://dataverse:8080/api/info/version

# Le jeton d'accès est bien transmis (même valeur que DATAVERSE_API_TOKEN dans .env)
grep "dataverse.api.token" config/kalim/kalim.properties

# Les collections existent
for c in rudi_data rudi_archive rudi_media_data; do
  docker exec rudiplatform-dataverse-1 curl -s -o /dev/null -w "$c : %{http_code}\n" \
    http://localhost:8080/api/dataverses/$c
done
```

Les trois collections doivent répondre `200`.

## Où sont les données

| Sur le serveur | Contenu |
|----------------|---------|
| `database-data/dataverse/` | Base de Dataverse |
| `data/dataverse/dataverse-files/` | Images du portail |
| `data/solr/solr-data/` | Index de recherche (se reconstruit à partir de Dataverse) |
| `config/solr/collection1/` | Schéma de recherche de RUDI (dans le dépôt) |

## Modifier le schéma de recherche

Le schéma de `config/solr/collection1/conf/` n'est copié qu'à la première
création de l'index. Pour appliquer une modification sur une instance
existante, copiez les fichiers modifiés, redémarrez Solr, puis reconstruisez
l'index :

```bash
sudo cp config/solr/collection1/conf/* data/solr/solr-data/data/collection1/conf/
./scripts/compose.sh restart solr
docker exec rudiplatform-dataverse-1 curl -s http://localhost:8080/api/admin/index/clear
docker exec rudiplatform-dataverse-1 curl -s http://localhost:8080/api/admin/index
```

## Monter de version Dataverse

La version de Dataverse est fixée par `dataverse_version` dans `.env`, et suit
celle recommandée par RUDI : ne la changez que lorsqu'une
[note de version](../changelogs/) le demande, en suivant la
[procédure de mise à jour](./update-instance-general.md). Une nouvelle version
peut demander de mettre à jour le schéma de recherche ou le bloc `rudi`.
