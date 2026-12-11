# Comment personnaliser le nom de mon instance RUDI ROOB ?

_Cas d'usage_ : je veux que le portail et ses e-mails portent le nom de mon
instance plutôt que « RUDI ».

## Le nom affiché par le portail et dans les e-mails

Il se règle dans `.env` :

```
RUDI_TEAM_NAME=Données du Territoire
RUDI_PROJECT_NAME=Données du Territoire
```

- `RUDI_TEAM_NAME` : le nom de l'équipe qui signe les e-mails (« L'équipe
  Données du Territoire ») ;
- `RUDI_PROJECT_NAME` : le nom de la plateforme, repris dans l'objet des
  e-mails et par le portail.

Les accents sont acceptés : `prepare-properties.sh` les convertit pour les
microservices. Appliquez puis redémarrez :

```bash
./scripts/prepare-properties.sh
./scripts/compose.sh restart
```

Pour les liens des e-mails, réglez aussi `RUDI_CONTACT_URL` (page ou adresse de
contact) et `RUDI_PRIVACY_POLICY_URL` (politique de confidentialité) : voir
l'[étape 2 du guide d'installation](./roob-to-prod.md#étape-2--configurer-linstance).

## Les textes de la page d'accueil

Les titres et textes de la page d'accueil sont dans
`config/konsult/customization.json`. Le fichier livré parle de « Rudi out of
Box » : remplacez ces occurrences par le nom de votre instance, puis
redémarrez konsult (`./scripts/compose.sh restart konsult`).

Ce fichier contient bien d'autres réglages (logo, images, chiffres clés,
pied de page) : voir
[Comment personnaliser la page d'accueil ?](./configuration-welcome-page.md).
Comme il fait partie du dépôt, reportez vos modifications à chaque mise à jour
(voir [Mettre à jour avec une configuration personnalisée](./update-instance-advanced-config.md)).
