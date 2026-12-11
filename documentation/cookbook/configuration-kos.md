# Comment initialiser les vocabulaires KOS (thèmes et licences) ?

_Cas d'usage_ : je viens d'installer RUDI et je veux que le portail affiche
les thèmes et les licences des jeux de données.

## À quoi servent ces vocabulaires

Le microservice **KOS** gère les listes de référence (« vocabulaires
contrôlés ») du portail. Deux sont indispensables :

| Vocabulaire | Code | Contenu | Où il sert |
|-------------|------|---------|------------|
| Thèmes | `scheme-keyword` | 14 thèmes : économie, transport, santé, environnement, éducation, culture… | Tuiles de l'accueil, filtres du catalogue, fiche de chaque jeu de données |
| Licences | `scheme-licence` | CC0, CC-BY, ODbL, Licence ouverte Etalab, MIT, Apache… | Licence affichée sur chaque jeu de données |

Ils sont livrés avec RUDI mais pas chargés à l'installation. Tant qu'ils ne le
sont pas :

- l'accueil n'affiche pas les thèmes ;
- le catalogue n'a pas de filtre par thème ;
- le portail **refuse les jeux de données** envoyés par les nœuds producteurs,
  car leur thème et leur licence sont inconnus.

## Charger les vocabulaires

Avec le compte administrateur créé à
l'[étape 6 du guide d'installation](./roob-to-prod.md#étape-6--créer-le-premier-administrateur) :

```bash
./scripts/init-kos.sh --login admin@mondomaine.fr --password 'MotDePasse'
```

Le script télécharge les deux vocabulaires depuis le dépôt rudi-portal, dans
la version de RUDI de votre instance (`rudi_version` dans `.env`), et les
envoie à KOS. Ceux qui existent déjà sont ignorés : vous pouvez le relancer
sans risque.

Les identifiants peuvent aussi être passés par variables d'environnement
(`KOS_ADMIN_LOGIN`, `KOS_ADMIN_PASSWORD`), et la version avec `--version v3.5.1`.

<details>
<summary><strong>Faire la même chose avec l'API du portail</strong></summary>

```bash
set -a; source .env; set +a
TOKEN=$(curl -s -X POST "https://rudi.$base_dn/authenticate" \
  --data-urlencode "login=admin@mondomaine.fr" --data-urlencode 'password=MotDePasse' \
  | python3 -c "import sys,json; print(json.load(sys.stdin)['jwtToken'].replace('Bearer ',''))")
BASE="https://raw.githubusercontent.com/rudi-platform/rudi-portal/$rudi_version"
KOS_PATH="rudi-microservice/rudi-microservice-kos/rudi-microservice-kos-service/src/main/resources/skos"

for scheme in scheme-keyword scheme-licence; do
  curl -fsSL "$BASE/$KOS_PATH/$scheme.json" | \
    curl -X POST "https://rudi.$base_dn/kos/v1/skosSchemes" \
      -H "Authorization: Bearer $TOKEN" \
      -H "Content-Type: application/json" \
      -d @-
done
```

</details>

## Vérifier

L'API de KOS demande un jeton, même pour lire : on utilise celui que le portail
donne à tout visiteur.

```bash
R=https://rudi.mondomaine.fr
A=$(curl -s -X POST $R/anonymous | python3 -c "import sys,json; print(json.load(sys.stdin)['jwtToken'].replace('Bearer ',''))")

# Les deux vocabulaires sont présents
curl -s -H "Authorization: Bearer $A" "$R/kos/v1/skosSchemes" \
  | python3 -c "import sys,json; print([s['scheme_code'] for s in json.load(sys.stdin)['elements']])"

# 14 thèmes sont chargés
curl -s -H "Authorization: Bearer $A" "$R/kos/v1/skosConcepts?schemes=scheme-keyword&roles=theme" \
  | python3 -c "import sys,json; print(json.load(sys.stdin)['total'], 'thèmes')"
```

La section « Rechercher par thématique » de l'accueil n'affiche que les thèmes
qui ont au moins un jeu de données publié. Sur une installation neuve, elle
reste donc en chargement jusqu'à la publication du premier jeu de données
(anomalie connue de RUDI quand la liste est vide). Si elle reste en chargement
alors que des jeux de données sont publiés, voir
[TROUBLESHOOTING.md](../../TROUBLESHOOTING.md#laccueil-reste-en-chargement-sur-les-thématiques).

## Ajouter un thème

Vous pouvez compléter la liste des thèmes par l'API, avec un compte
administrateur (`TOKEN` obtenu comme ci-dessus). Par exemple, pour ajouter
« Intelligence artificielle » :

```bash
# UUID du vocabulaire des thèmes
SCHEME_UUID=$(curl -s -H "Authorization: Bearer $TOKEN" "https://rudi.<domaine>/kos/v1/skosSchemes" \
  | python3 -c "import sys,json; print(next(s['scheme_id'] for s in json.load(sys.stdin)['elements'] if s['scheme_code']=='scheme-keyword'))")

curl -X POST \
  "https://rudi.<domaine>/kos/v1/skosSchemes/$SCHEME_UUID/skosConcepts?asTopConcept=true" \
  -H "Authorization: Bearer $TOKEN" \
  -H "Content-Type: application/json" \
  -d '{
    "concept_code": "artificial-intelligence",
    "concept_role": "theme",
    "concept_icon": "assets/pictos/economy.svg",
    "pref_label": [
      {"lang": "fr", "text": "Intelligence artificielle"},
      {"lang": "en", "text": "Artificial intelligence"}
    ]
  }'
```

Le `concept_code` est la valeur que les nœuds producteurs envoient dans le
champ `theme` de leurs jeux de données.

Les vocabulaires sont enregistrés dans la base du portail
(`database-data/rudi/`) : ils sont sauvegardés avec elle.
