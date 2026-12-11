# Comment déployer et déclarer un nœud producteur RUDI ?

_Cas d'usage_ : je veux installer un nœud producteur et le relier à mon portail,
pour qu'une organisation puisse y publier ses jeux de données.

## Ce qu'est un nœud producteur

Le nœud producteur est l'outil des organisations qui publient des données.
Elles y décrivent leurs jeux de données, y déposent les fichiers, puis les
publient : le nœud envoie alors les descriptions (métadonnées) au portail, et
garde les fichiers. Quand un usager télécharge un fichier sur le portail,
celui-ci va le chercher sur le nœud.

ROOB installe un nœud sur le même serveur que le portail, derrière le même
Traefik (`docker-compose-producer.yml`). Il comprend quatre services :

| Service | Adresse | Rôle |
|---------|---------|------|
| `producer-manager` | `https://<nœud>/manager/` | L'interface d'administration du nœud, où l'on décrit et publie les jeux de données |
| `producer-catalog` | `https://<nœud>/catalog` | Les métadonnées, lues par le portail |
| `producer-storage` | `https://<nœud>/storage` | Les fichiers des jeux de données |
| `producer-db` | — | La base MongoDB du nœud |

Tous partagent le répertoire `data/producer`.

### Pourquoi déclarer le nœud avant de le démarrer

Le portail n'accepte que les nœuds qu'il connaît. Déclarer un nœud crée trois
éléments sur le portail :

1. un **fournisseur**, qui représente l'entité qui opère le nœud ;
2. le **nœud** lui-même, avec son adresse ;
3. un **compte technique** de type `ROBOT` (rôle `PROVIDER`), avec lequel le
   nœud s'authentifie auprès du portail.

Le nœud a besoin de ce compte pour démarrer. Son identifiant (*login*) est
l'**UUID du nœud** : c'est ainsi que le portail sait de quel nœud vient chaque
publication. Ses identifiants sont enregistrés dans `.env`
(`PRODUCER_NODE_UUID`, `PRODUCER_PASSWORD`, `PRODUCER_PASSWORD_B64`) et
transmis au nœud par `docker-compose-producer.yml`. Si vous les modifiez,
recréez le catalog : `docker compose -f docker-compose-producer.yml up -d producer-catalog`.

## Prérequis

- Le portail est installé et vous avez un compte administrateur
  ([étape 6 du guide d'installation](./roob-to-prod.md#étape-6--créer-le-premier-administrateur)).
- Le nom `producteur.<domaine>` (ou celui de votre choix) pointe vers le serveur.
- Le répertoire `data/producer` existe et appartient à l'utilisateur 5001, sous
  lequel tourne le nœud (`deploy.sh` le prépare) :

  ```bash
  mkdir -p data/producer && sudo chown -R 5001:5001 data/producer
  ```

---

## Étape 1 — Déclarer le nœud sur le portail

```bash
./scripts/deploy-producer.sh \
  --domain producteur.mondomaine.fr \
  --login admin@mondomaine.fr \
  --password 'MonMotDePasse!' \
  --label "Mon organisation"
```

- `--domain` : le nom public du nœud ;
- `--login`, `--password` : votre compte administrateur du portail. Mettez le
  mot de passe entre guillemets **simples**, sinon le shell interprète certains
  caractères comme `!` ;
- `--label` : le nom du fournisseur, tel qu'il apparaîtra dans l'administration
  du portail.

Le script crée le fournisseur, le nœud et son compte technique, écrit les
identifiants dans `.env` et crée le fichier `config/producer/manager.env` (voir
l'étape 3). S'il échoue en cours de route, il supprime ce qu'il a créé.

Chaque exécution déclare un **nouveau** nœud : ne le relancez pas pour un nœud
déjà déclaré.

<details>
<summary><strong>Faire la même chose avec l'API du portail</strong></summary>

S'authentifier avec un compte administrateur :

```bash
RUDI_URL="https://rudi.mondomaine.fr"
NOW=$(date -u +%Y-%m-%dT%H:%M:%SZ)

TOKEN=$(curl -sf -X POST "$RUDI_URL/authenticate" \
  --data-urlencode 'login=admin@mondomaine.fr' \
  --data-urlencode 'password=MonMotDePasse!' \
  | python3 -c "import sys,json; print(json.load(sys.stdin)['jwtToken'].replace('Bearer ',''))")
```

Créer le fournisseur (le portail choisit son UUID, qu'on lit dans la réponse) :

```bash
PROVIDER_UUID=$(curl -sf -X POST "$RUDI_URL/strukture/v1/providers" \
  -H "Authorization: Bearer $TOKEN" -H "Content-Type: application/json" \
  -d "{\"code\": \"mon-organisation\", \"label\": \"Mon organisation\", \"openingDate\": \"$NOW\"}" \
  | python3 -c "import sys,json; print(json.load(sys.stdin)['uuid'])")
```

Déclarer le nœud. Son adresse est celle de l'API du catalog, `/catalog/v1` :

```bash
NODE_UUID=$(curl -sf -X POST "$RUDI_URL/strukture/v1/providers/$PROVIDER_UUID/nodes" \
  -H "Authorization: Bearer $TOKEN" -H "Content-Type: application/json" \
  -d "{\"version\": \"v1\", \"url\": \"https://producteur.mondomaine.fr/catalog/v1\",
       \"openingDate\": \"$NOW\", \"notifiable\": true, \"harvestable\": true}" \
  | python3 -c "import sys,json; print(json.load(sys.stdin)['uuid'])")
```

Créer le compte technique, dont le login est l'UUID du nœud (l'UUID du rôle
`PROVIDER` est le même sur toutes les installations) :

```bash
ROBOT_PASSWORD=$(openssl rand -base64 32 | tr -d "=+/" | cut -c1-32)

curl -sf -X POST "$RUDI_URL/acl/v1/users" \
  -H "Authorization: Bearer $TOKEN" -H "Content-Type: application/json" \
  -d "{\"login\": \"$NODE_UUID\", \"password\": \"$ROBOT_PASSWORD\",
       \"lastname\": \"Mon organisation\", \"firstname\": \"Nœud producteur\",
       \"company\": \"Mon organisation\", \"type\": \"ROBOT\",
       \"roles\": [{\"uuid\": \"af8cbc17-b7e0-43c1-92e2-f42a1d18e103\", \"code\": \"PROVIDER\"}]}"
```

Enregistrer les identifiants dans `.env` et préparer le fichier du manager :

```bash
cat >> .env << EOF
PRODUCER_DOMAIN=producteur.mondomaine.fr
PRODUCER_PROVIDER_UUID=$PROVIDER_UUID
PRODUCER_NODE_UUID=$NODE_UUID
PRODUCER_PASSWORD=$ROBOT_PASSWORD
PRODUCER_PASSWORD_B64=$(echo -n "$ROBOT_PASSWORD" | base64 -w 0)
EOF

mkdir -p config/producer
touch config/producer/manager.env && chmod 600 config/producer/manager.env
```

</details>

## Étape 2 — Démarrer le nœud

```bash
docker compose -f docker-compose-producer.yml up -d
```

Les variables `rudinode_image` et `rudinode_version` de `.env` choisissent
l'image du nœud.

## Étape 3 — Définir vos identifiants du manager

Au premier démarrage, le manager crée un super-administrateur dont le mot de
passe est le même pour toutes les installations du nœud. Remplacez-le par vos
propres identifiants : le manager les chiffre lui-même, puis on les lui
transmet par le fichier `config/producer/manager.env`.

```bash
# 1. Faire chiffrer identifiant et mot de passe par le manager
SU=$(curl -s --json '{"usr": "admin", "pwd": "MonMotDePasse!"}' \
  https://producteur.mondomaine.fr/manager/api/open/hash-credentials)

# 2. Les enregistrer pour le manager (fichier non versionné)
echo "SU=$SU" > config/producer/manager.env

# 3. Redémarrer le manager pour qu'il les applique
docker compose -f docker-compose-producer.yml up -d producer-manager
```

Gardez ce fichier : le manager réapplique ces identifiants à chaque démarrage.

## Étape 4 — Vérifier

```bash
# Le catalog répond (liste vide au début)
curl -s https://producteur.mondomaine.fr/catalog/v1/resources | head -c 200

# Le manager répond (doit afficher "test")
curl -s https://producteur.mondomaine.fr/manager/api/open/test
```

Connectez-vous ensuite au manager, `https://producteur.mondomaine.fr/manager/`,
avec les identifiants de l'étape 3.

**Étape suivante** : le nœud ne peut publier qu'au nom d'une organisation
connue du portail. Voir
[Comment déclarer une organisation productrice et la rattacher à un nœud ?](./organisations-et-rattachement.md).

---

## Opérations courantes

Les commandes suivantes utilisent `RUDI_URL`, `TOKEN` (voir la section manuelle
de l'étape 1) et les UUID de `.env` :

```bash
set -a; source .env; set +a
PROVIDER_UUID=$PRODUCER_PROVIDER_UUID; NODE_UUID=$PRODUCER_NODE_UUID
```

**Voir les nœuds déclarés pour ce fournisseur :**

```bash
curl -sf -H "Authorization: Bearer $TOKEN" \
  "$RUDI_URL/strukture/v1/providers/$PROVIDER_UUID/nodes" | python3 -m json.tool
```

**Changer l'adresse du nœud** (après un changement de nom de domaine) :

```bash
curl -sf -X PATCH "$RUDI_URL/strukture/v1/providers/$PROVIDER_UUID/nodes/$NODE_UUID" \
  -H "Authorization: Bearer $TOKEN" -H "Content-Type: application/json" \
  -d '{"url": "https://nouvelle-adresse.fr/catalog/v1"}'
```

**Supprimer un fournisseur** et ses nœuds :

```bash
curl -sf -X DELETE -H "Authorization: Bearer $TOKEN" \
  "$RUDI_URL/strukture/v1/providers/$PROVIDER_UUID"
```

**Consulter les logs du nœud :**

```bash
docker compose -f docker-compose-producer.yml logs -f
```
