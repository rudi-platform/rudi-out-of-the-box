# Comment modifier le contenu du sitemap de mon instance RUDI ROOB ?

_Cas d'usage_ : je veux que les moteurs de recherche trouvent les pages de mon
portail, et choisir lesquelles leur sont signalées.

## Ce qui est fait automatiquement

Le **sitemap** est la liste des pages du portail proposée aux moteurs de
recherche. Le microservice konsult le génère lui-même, deux fois par jour (à
1 h et à 13 h), à partir des contenus publiés : jeux de données, réutilisations
publiques, pages Magnolia et quelques pages fixes. Il est servi à l'adresse
`https://rudi.<domaine>/konsult/v1/sitemap/sitemap`.

Le fichier `https://rudi.<domaine>/robots.txt` indique cette adresse aux moteurs
de recherche. Il est généré par `prepare-properties.sh` à partir de
`config/konsult/robots.txt.template`, avec votre domaine : vous n'avez rien à
faire.

## Générer le sitemap tout de suite

Après l'installation, ou après avoir publié beaucoup de contenus, vous pouvez
déclencher la génération sans attendre, avec un compte administrateur :

```bash
set -a; source .env; set +a
TOKEN=$(curl -s -X POST "https://rudi.$base_dn/authenticate" \
  --data-urlencode "login=admin@mondomaine.fr" --data-urlencode 'password=MotDePasse' \
  | python3 -c "import sys,json; print(json.load(sys.stdin)['jwtToken'].replace('Bearer ',''))")

curl -s -X POST -H "Authorization: Bearer $TOKEN" "https://rudi.$base_dn/konsult/v1/sitemap"
curl -s "https://rudi.$base_dn/konsult/v1/sitemap/sitemap" | head -20   # vérification
```

## Choisir les pages du sitemap

Le contenu du sitemap est décrit par un fichier `sitemap.json`. Pour remplacer
celui fourni par RUDI, créez `data/konsult/sitemap/sitemap.json` sur le
serveur :

```json
{
	"maxUrlCount": 50000,
	"maxUrlSize": 2048,
	"staticSitemapEntries": {
		"urlList": [
			{ "location": "/home", "isRelative": true },
			{ "location": "/catalogue", "isRelative": true },
			{ "location": "/projets", "isRelative": true },
			{ "location": "/organization", "isRelative": true },
			{ "location": "/login", "isRelative": true }
		]
	},
	"sitemapEntries": [
		{ "type": "CMS" },
		{ "type": "DATASETS" },
		{ "type": "ORGANIZATIONS" },
		{ "type": "PROJECTS" }
	]
}
```

- `staticSitemapEntries.urlList` : les pages fixes, relatives à l'adresse du
  portail ;
- `sitemapEntries` : les familles de pages générées à partir des contenus :
  - `CMS` : les pages rédigées dans Magnolia ;
  - `DATASETS` : les jeux de données publiés ;
  - `ORGANIZATIONS` : les organisations (pas encore pris en charge par RUDI) ;
  - `PROJECTS` : les réutilisations publiques.

Retirez une famille pour ne pas la signaler aux moteurs de recherche.
Redémarrez ensuite konsult, puis régénérez le sitemap (section précédente) :

```bash
./scripts/compose.sh restart konsult
```
