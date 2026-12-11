# Mettre à jour une instance RUDI ROOB

_Cas d'usage_ : mon instance RUDI fonctionne et je veux passer à une version
plus récente.

Une mise à jour ne touche ni vos données (`database-data/`, `data/`) ni votre
configuration (`.env`, `.env.smtp`, keystores) : ces fichiers ne sont pas
versionnés, `git pull` ne les modifie pas. Les bases de données sont migrées
automatiquement au redémarrage des services.

Si vous avez modifié des fichiers du dépôt (modèles de configuration, fichiers
compose, `customization.json`…), lisez d'abord
[le cas avec une configuration personnalisée](./update-instance-advanced-config.md).

> **Instance installée avec une ancienne version de ROOB** (fichier `.env` et
> keystores livrés dans le dépôt, mots de passe de démonstration). Cette
> procédure ne s'applique pas : `git pull` supprimerait votre `.env` et vos
> keystores, qui ne sont plus versionnés. Avant toute chose, copiez `.env` et
> `config/*/*.jks` hors du dépôt. Le plus sûr est ensuite d'installer une
> nouvelle instance avec le [guide d'installation](./roob-to-prod.md) et d'y
> reporter vos contenus.

## 1. Préparer

1. Repérez votre version actuelle (`grep rudi_version .env`) et lisez, dans le
   tableau « Mettre à jour votre instance » du [README](../../README.md), les
   opérations de **chaque** version entre la vôtre et la nouvelle.
2. Faites une sauvegarde complète et vérifiez qu'elle est lisible :
   [Sauvegarder](./data-persistence.md#sauvegarder). Les migrations des bases
   ne sont pas réversibles : sans sauvegarde, pas de retour arrière possible.
3. Prévenez vos usagers : le portail est indisponible pendant la mise à jour
   (une quinzaine de minutes).

## 2. Mettre à jour

```bash
git pull origin main
```

Dans `.env`, mettez à jour `rudi_version` (et `dataverse_version` si la note de
version le demande). Comparez aussi `.env` avec `.env.example` : une nouvelle
version peut ajouter des variables facultatives.

```bash
diff <(grep -o '^[A-Za-z_]*=' .env.example | sort) <(grep -o '^[A-Za-z_]*=' .env | sort)
```

Régénérez la configuration, puis récupérez les nouvelles images et redémarrez :

```bash
./scripts/prepare-properties.sh

./scripts/compose.sh pull
./scripts/compose.sh build magnolia
./scripts/compose.sh up -d

docker compose -f docker-compose-producer.yml pull
docker compose -f docker-compose-producer.yml up -d
```

**Ne relancez ni `generate-passwords.sh` ni `deploy.sh`** : ils sont faits pour
une première installation, et régénérer les secrets rendrait vos données
illisibles.

## 3. Finir et vérifier

1. Appliquez les opérations propres à chaque version (étape 1).
2. Si la nouvelle version modifie le contenu de structure de Magnolia,
   connectez-vous à Magnolia en `superuser` et acceptez les tâches d'import
   proposées dans l'application **Tasks** (voir
   [Configurer Magnolia](./configuration-magnolia.md#mettre-à-jour-le-contenu-de-structure)).
3. Vérifiez que tout répond : `./scripts/compose.sh ps`, puis ouvrez le
   portail, connectez-vous et faites une recherche dans le catalogue.

En cas de problème, consultez les logs du service concerné
(`./scripts/compose.sh logs --tail=200 <service>`) et
[TROUBLESHOOTING.md](../../TROUBLESHOOTING.md).
