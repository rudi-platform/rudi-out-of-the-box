<br>
<p align="center">
  <a href="https://rudi.rennesmetropole.fr/">
  <img src="https://blog.rudi.bzh/wp-content/uploads/2020/11/logo_bleu_orange.svg" width=100px alt="Rudi logo" />  </a>
</p>

<h2 align="center">Rudi Out of the Box 📦</h2>
<p align="center">La version dockerisée de la plateforme Rudi, pour héberger votre propre portail de données territoriales.</p>

<p align="center"><a href="https://rudi.rennesmetropole.fr/">🌐 Instance de Rennes Métropole</a> · <a href="https://doc.rudi.fr/">📚 Documentation</a> ·  <a href="https://blog.rudi.bzh/">📰 Blog</a> ·  <a href="https://rudi.fr/yeswiki">🔎 Wiki</a> </p>

## Ce que contient ce dépôt

RUDI Out of the Box (ROOB) déploie avec Docker Compose l'ensemble de la
plateforme Rudi :

- le **portail** et ses microservices (catalogue, organisations, réutilisations,
  consentements, accès aux données) ;
- **Dataverse** et **Solr**, qui indexent les métadonnées des jeux de données ;
- **Magnolia**, le CMS des actualités et des pages éditoriales ;
- un **nœud producteur**, qui publie les jeux de données de votre organisation ;
- **Traefik**, qui expose le tout en HTTPS avec des certificats Let's Encrypt.

L'installation part de bases vides et génère des secrets propres à votre
instance : aucun mot de passe par défaut n'est livré.

## Installer Rudi 🚀

Il vous faut un serveur Linux (8 cœurs, 32 Go de RAM, 500 Go de disque
recommandés) avec Docker, les ports 80 et 443 ouverts, et un nom de domaine dont
vous pouvez gérer les entrées DNS.

Suivez le guide d'installation :
**[Comment installer RUDI sur mon serveur ?](./documentation/cookbook/roob-to-prod.md)**

En résumé, l'installation technique tient en quelques commandes :

```bash
git clone https://github.com/rudi-platform/rudi-out-of-the-box.git
cd rudi-out-of-the-box
cp .env.example .env            # votre domaine et une adresse de contact
cp .env.smtp.example .env.smtp  # votre serveur d'e-mails
./scripts/deploy.sh
```

Le guide vous accompagne ensuite pour la mise en service : sécuriser Magnolia,
créer le premier administrateur, charger les référentiels, installer le nœud
producteur et publier un premier jeu de données.

> Le guide vise un serveur accessible depuis Internet. Un fonctionnement
> entièrement local (`localhost`) n'est pas couvert : le nœud producteur et le
> portail doivent pouvoir se joindre par leurs adresses publiques.

## Structure du projet

```
├── config/          Configuration des services (modèles *.template versionnés, fichiers générés ignorés)
├── documentation/   Guides (cookbook/) et notes de montée de version (changelogs/)
├── image/magnolia/  Image Magnolia de RUDI (module RUDI et contenu de structure)
├── scripts/         Scripts d'installation et d'initialisation
├── traefik/         Configuration de Traefik
├── docker-compose-*.yml
└── .env.example     Modèle de configuration de l'instance
```

Les données (`data/`, `database-data/`) et les secrets (`.env`, keystores) sont
créés sur le serveur et ne sont jamais versionnés.

## Documentation 📚

### Installer et exploiter

- [Comment installer RUDI sur mon serveur ?](./documentation/cookbook/roob-to-prod.md)
- [Comment l'installation est organisée : architecture, secrets, checklist de sécurité](./PRODUCTION-DEPLOYMENT.md)
- [Scripts d'installation](./scripts/README.md)
- [Identifiants de connexion](./documentation/identifiants.md)
- [Comment faire persister et sauvegarder mes données ?](./documentation/cookbook/data-persistence.md)
- [Dépannage](./TROUBLESHOOTING.md)

### Faire vivre la plateforme

- [Comment une donnée est-elle publiée sur le portail RUDI ?](./documentation/cookbook/cycle-de-vie-donnees.md)
- [Comment déployer et déclarer un nœud producteur RUDI ?](./documentation/cookbook/configuration-producer-node.md)
- [Comment déclarer une organisation productrice et la rattacher à un nœud ?](./documentation/cookbook/organisations-et-rattachement.md)
- [Comment fonctionnent les réutilisations sur le portail RUDI ?](./documentation/cookbook/reutilisations.md)

### Configurer les services

- [Comment configurer l'envoi de mails ?](./documentation/cookbook/configuration-mail.md)
- [Comment configurer Magnolia CMS pour RUDI ?](./documentation/cookbook/configuration-magnolia.md)
- [Comment configurer Dataverse et Solr pour RUDI ?](./documentation/cookbook/configuration-dataverse.md)
- [Comment initialiser les vocabulaires KOS (thèmes et licences) ?](./documentation/cookbook/configuration-kos.md)
- [Comment générer une clé privée persistée pour signer les JWT ?](./documentation/cookbook/configuration-acl-jwt.md)
- [Comment utiliser mon propre certificat SSL avec Traefik ?](./documentation/cookbook/treafik-certificat-ssl.md)
- [Comment passer de Traefik à Apache ?](./documentation/cookbook/treafik-to-apache.md)
- [Comment configurer les logs ?](./documentation/cookbook/configuration-logs.md)
- [Comment mettre en place un SSO ?](./documentation/cookbook/configuration-sso.md)

### Personnaliser le portail

- [Comment personnaliser le nom de mon instance RUDI ROOB ?](./documentation/cookbook/configuration-usage-name.md)
- [Comment personnaliser la page d'accueil de mon instance RUDI ROOB ?](./documentation/cookbook/configuration-welcome-page.md)
- [Comment modifier le contenu du sitemap de mon instance RUDI ROOB ?](./documentation/cookbook/configuration-sitemap.md)
- [Comment charger un script javascript personnalisé dans mon instance RUDI ROOB ?](./documentation/cookbook/configuration-custom-js.md)

### Répartir la plateforme sur plusieurs serveurs

- [Comment séparer le déploiement de Dataverse sur un autre serveur ?](./documentation/cookbook/server-dataverse.md)
- [Comment séparer le déploiement d'un des microservices RUDI sur un autre serveur ?](./documentation/cookbook/server-microservice-rudi.md)
- [Comment utiliser un serveur de base de données séparé ?](./documentation/cookbook/server-database.md)

## Mettre à jour votre instance RUDI ROOB

Vous avez déjà déployé votre instance RUDI ROOB avec une version plus ancienne
et vous souhaitez la mettre à jour. Choisissez la procédure selon votre cas :

* le [cas général](./documentation/cookbook/update-instance-general.md) ;
* le [cas avec des données à conserver](./documentation/cookbook/update-instance-custom-data.md) (utilisateurs, réutilisations, jeux de données, articles Magnolia…) ;
* le [cas avec des modifications de configuration avancées](./documentation/cookbook/update-instance-advanced-config.md), lorsque vous avez modifié des modèles de configuration.

Selon les versions, des étapes supplémentaires peuvent être nécessaires :
dérouler successivement les instructions de chaque version.

| Version | Opérations nécessaires | Notes de version |
|---------|------------------------|------------------|
| v3.3.4  | Pas d'opération spécifique | [Notes de version v3.3.4](https://github.com/rudi-platform/rudi-portal/releases/tag/v3.3.4) |
| v3.3.5  | Pas d'opération spécifique | [Notes de version v3.3.5](https://github.com/rudi-platform/rudi-portal/releases/tag/v3.3.5) |
| v3.3.6  | Pas d'opération spécifique | [Notes de version v3.3.6](https://github.com/rudi-platform/rudi-portal/releases/tag/v3.3.6) |
| v3.3.7  | Pas d'opération spécifique | [Notes de version v3.3.7](https://github.com/rudi-platform/rudi-portal/releases/tag/v3.3.7) |
| v3.3.8  | Pas d'opération spécifique | [Notes de version v3.3.8](https://github.com/rudi-platform/rudi-portal/releases/tag/v3.3.8) |
| v3.3.9  | [Opérations pour la v3.3.9](./documentation/changelogs/v3.3.9.md) | [Notes de version v3.3.9](https://github.com/rudi-platform/rudi-portal/releases/tag/v3.3.9) |
| v3.3.13 | [Opérations pour la v3.3.13](./documentation/changelogs/v3.3.13.md) | [v3.3.10](https://github.com/rudi-platform/rudi-portal/releases/tag/v3.3.10), [v3.3.12](https://github.com/rudi-platform/rudi-portal/releases/tag/v3.3.12), [v3.3.13](https://github.com/rudi-platform/rudi-portal/releases/tag/v3.3.13) |
| v3.4.3  | [Opérations pour la v3.4.3](./documentation/changelogs/v3.4.3.md) | [v3.4.0](https://github.com/rudi-platform/rudi-portal/releases/tag/v3.4.0), [v3.4.1](https://github.com/rudi-platform/rudi-portal/releases/tag/v3.4.1), [v3.4.2](https://github.com/rudi-platform/rudi-portal/releases/tag/v3.4.2), [v3.4.3](https://github.com/rudi-platform/rudi-portal/releases/tag/v3.4.3) |
| v3.5.1  | [Opérations pour la v3.5.1](./documentation/changelogs/v3.5.1.md) | [v3.5.1](https://github.com/rudi-platform/rudi-portal/releases/tag/v3.5.1) (pré-version) |

## L'écosystème Rudi (les autres dépôts de code)

Le portail Rudi n'est qu'une partie de l'écosystème de la plateforme Rudi. Pour
l'utiliser pleinement, référez-vous aux autres dépôts de code de l'organisation :

### [Le Portail Rudi ✨](https://github.com/rudi-platform/rudi-portal)

La partie grand public de la plateforme Rudi.

### Nœud Producteur RUDI

Un ensemble d'outils pour les producteurs de données comprenant :

#### [Node Manager 👀](https://github.com/rudi-platform/rudi-node-manager)

Gérez les accès et les interactions avec vos données.

#### [Node Storage 💽](https://github.com/rudi-platform/rudi-node-storage)

Stockez et organisez vos données en toute sécurité.

#### [Node Catalog 🗂️](https://github.com/rudi-platform/rudi-node-catalog)

Décrivez et indexez vos jeux de données pour les rendre facilement trouvables.

## Contribuer à Rudi

Nous accueillons et encourageons les contributions de la communauté. Voici comment vous pouvez participer :
- 🛣️ [Feuille de route](https://github.com/orgs/rudi-platform/projects/2)
- 🐞 Pour les bugs :
  - Version "out of the box" : [créez une issue ici](https://github.com/rudi-platform/rudi-out-of-the-box/issues)
  - Composants spécifiques : rendez-vous sur la section "Issues" du dépôt concerné
- ✨ Pour les contributions de code, direction les dépôts des différents composants. Plus d'informations sur les différentes manières de contribuer sur notre page [Contribuer](https://github.com/rudi-platform/.github/blob/main/CONTRIBUTING.md)
- 🗣️ [Participer aux discussions](https://github.com/orgs/rudi-platform/discussions)
