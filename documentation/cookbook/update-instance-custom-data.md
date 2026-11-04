# Mettre à jour une instance RUDI ROOB - Conserver ses données

_Cas d'usage_ : mon instance contient des comptes, des organisations, des jeux
de données, des réutilisations ou des articles, et je veux les conserver en
passant à une version plus récente.

Vous n'avez rien de particulier à faire : les données sont conservées par
défaut. Elles sont stockées dans des répertoires du serveur (`database-data/`,
`data/`) qu'une mise à jour ne supprime pas, et les bases sont migrées
automatiquement. Suivez la procédure de
[mise à jour](./update-instance-general.md).

Trois règles protègent vos données :

1. **Sauvegardez avant chaque mise à jour**, bases, fichiers et secrets
   compris, et vérifiez que la sauvegarde est lisible
   ([Sauvegarder](./data-persistence.md#sauvegarder)). Les migrations ne sont
   pas réversibles.
2. **Ne régénérez jamais les secrets ni les keystores** : ne relancez pas
   `generate-passwords.sh` ni `deploy.sh`. Les données chiffrées deviendraient
   illisibles et les services ne pourraient plus ouvrir leurs bases.
3. **Ne supprimez pas** `database-data/` ni `data/`.
