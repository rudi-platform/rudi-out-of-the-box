# Magnolia CMS — Image RUDI

Cette image Docker, construite sur le serveur à l'installation, contient :

- **Magnolia Community** `6.2.40`, sur `tomcat:9-jdk11-temurin` (téléchargé au
  build depuis le dépôt public de Magnolia) ;
- **le module RUDI** (`modules-rudi/`) : les types de contenu (actualités,
  pages légales, valeurs du projet), les modèles de page et les points d'accès
  que le portail interroge. Il suit le module `rudi-tools-cms-magnolia` de
  [rudi-portal](https://github.com/rudi-platform/rudi-portal) ;
- **le contenu de structure** (`content/structure/`) : catégories, pages de
  rendu, rôles et groupes d'édition, importés au premier démarrage (voir
  [configuration-magnolia.md](../../documentation/cookbook/configuration-magnolia.md)) ;
- le **pilote JDBC PostgreSQL** `42.2.18`.

## Construire l'image

```bash
./scripts/compose.sh build magnolia
```

## Monter de version Magnolia

Modifiez `ARG MAGNOLIA_VERSION` dans le `Dockerfile`, après avoir vérifié que la
version existe sur le
[dépôt de Magnolia](https://nexus.magnolia-cms.com/service/rest/repository/browse/magnolia.public.releases/info/magnolia/bundle/magnolia-community-webapp/) :

```dockerfile
ARG MAGNOLIA_VERSION=6.2.40
```

Testez ensuite la nouvelle image sur une instance de test, avec une copie des
données : une montée de version de Magnolia peut migrer sa base.

## Liens utiles

- [Documentation headless de Magnolia](https://docs.magnolia-cms.com/headless/index.html)
- [Dépôts publics de Magnolia](https://git.magnolia-cms.com/repos?visibility=public)
