# Mettre à jour une instance RUDI ROOB - Configuration personnalisée

_Cas d'usage_ : j'ai modifié des fichiers du dépôt (modèles
`config/*/*.template`, `traefik/traefik.yml.template`, fichiers
`docker-compose-*.yml`, `config/konsult/customization.json`…) et je veux
conserver ces modifications en passant à une version plus récente.

## Où faire vos modifications

Les fichiers `config/*/*.properties` et `traefik/traefik.yml` sont **générés** :
`prepare-properties.sh` les réécrit à chaque exécution, à partir des modèles
(`*.template`). Une modification faite directement dans ces fichiers est donc
perdue. Modifiez toujours le modèle, puis relancez le script.

## Mettre à jour en gardant vos modifications

1. Repérez les fichiers du dépôt que vous avez modifiés :

   ```bash
   git status
   git diff
   ```

2. Mettez vos modifications de côté, récupérez la nouvelle version, puis
   réappliquez-les :

   ```bash
   git stash
   git pull origin main
   git stash pop
   ```

   Si la nouvelle version modifie les mêmes lignes que vous, Git signale un
   conflit et marque les passages concernés (`<<<<<<<`, `=======`,
   `>>>>>>>`) dans les fichiers. Choisissez la bonne version de chaque
   passage, supprimez les marques, puis `git add <fichier>`.

   Pour des modifications durables, une branche locale est plus confortable :
   créez-la une fois (`git switch -c mon-instance`, puis `git commit -a`), et à
   chaque mise à jour lancez `git fetch origin && git merge origin/main`.

3. Suivez ensuite la [procédure de mise à jour](./update-instance-general.md#2-mettre-à-jour)
   à partir de `.env`.
