# Comment fonctionnent les réutilisations sur le portail RUDI ?

_Cas d'usage_ : j'administre le portail et je veux comprendre le parcours des
réutilisations, pour accompagner les usagers et traiter leurs demandes.

## Ce qu'est une réutilisation

Une **réutilisation** décrit ce qu'un usager fait des données du portail : une
application, une carte, une étude, un traitement… Elle indique son type, son
échelle, son public, et les jeux de données qu'elle utilise. Elle appartient à
une personne ou à une organisation, et peut associer des organisations
partenaires. Dans l'API, une réutilisation s'appelle un *projet*.

Déclarer une réutilisation sert à :

- la **faire connaître** dans le catalogue du portail ;
- demander l'**accès à des jeux de données restreints** ;
- demander de **nouvelles données** qui n'existent pas encore ;
- obtenir une **clé d'API** pour télécharger les données depuis une
  application.

Chaque étape donne lieu à une demande, traitée dans **« Mes notifications »**
et signalée par e-mail :

| Demande | Faite par | Traitée par |
|---------|-----------|-------------|
| Publication d'une réutilisation | Le porteur | Un animateur |
| Modification d'une réutilisation publiée | Le porteur | Un animateur |
| Partenariat | Le porteur | L'organisation partenaire |
| Accès à un jeu de données restreint | Le porteur | Un membre de l'organisation qui produit le jeu |
| Nouvelles données | Le porteur | Un animateur (prise en charge ou refus, puis clôture) |

## Ce qu'il faut avoir préparé

- Les **listes du formulaire** (type, échelle, public cible, accompagnement) :
  sans elles, les listes déroulantes sont vides. Voir
  l'[étape 8 du guide d'installation](./roob-to-prod.md#étape-8--définir-les-listes-du-formulaire-de-réutilisation).
- Au moins un **animateur** : voir
  [Disposer d'un animateur](./organisations-et-rattachement.md#étape-1--disposer-dun-animateur).
- L'**envoi des e-mails**, pour que chacun soit prévenu des demandes qui le
  concernent ([configuration-mail.md](./configuration-mail.md)).

---

## Déclarer et publier une réutilisation

1. L'usager, connecté, clique sur **« Déclarer une réutilisation »** et remplit
   le formulaire : description, jeux de données utilisés (ouverts ou
   restreints), organisations partenaires, image, et s'il le souhaite une
   demande de nouvelles données.
2. Il soumet sa déclaration : elle part chez les animateurs.
3. Un animateur l'accepte, et la réutilisation est publiée dans le catalogue ;
   ou la refuse avec un message, et l'usager peut corriger puis soumettre de
   nouveau.

Une organisation partenaire n'apparaît dans la réutilisation, avec ses
coordonnées, qu'après avoir accepté la demande de partenariat.

Une réutilisation **privée** n'apparaît pas dans le catalogue : seuls son
porteur, les animateurs et les producteurs des jeux qu'elle utilise la voient.

## Accéder à un jeu de données restreint

Un jeu de données **restreint** n'est téléchargeable que par les réutilisations
auxquelles l'organisation qui le produit a donné son accord.

1. Le porteur d'une réutilisation **publiée** y ajoute le jeu restreint, en
   précisant l'usage prévu et la date de fin d'accès souhaitée.
2. Un membre de l'organisation productrice accepte ou refuse, avec un
   commentaire, dans **« Mes notifications »**.
3. Le porteur voit la décision dans sa réutilisation.

Seuls les **membres** de l'organisation productrice reçoivent ces demandes.
Une organisation créée par un nœud producteur n'a pas de membre au départ :
ajoutez-en au moins un depuis la page de l'organisation avant de publier des
jeux restreints, sinon les demandes d'accès ne seront traitées par personne.

Les fichiers d'un jeu restreint sont chiffrés par le nœud producteur, et le
portail ne les déchiffre que pour les réutilisations autorisées (voir
[Comment une donnée est-elle publiée sur le portail RUDI ?](./cycle-de-vie-donnees.md#jeux-de-données-restreints)).

## Demander de nouvelles données

Depuis sa réutilisation, le porteur peut décrire des données dont il a besoin
et qui n'existent pas sur le portail. Un animateur prend la demande en charge
(par exemple en contactant un producteur) ou la refuse, puis la clôture.

## Modifier ou archiver une réutilisation

- **Modifier** une réutilisation publiée : **« Mon espace » > « Mes projets »**.
  La modification est publiée après validation par un animateur.
- **Archiver** : depuis la même page. La réutilisation disparaît du catalogue.
- Une réutilisation encore en brouillon peut être supprimée.

## Télécharger les données depuis une application

Une application qui utilise les données s'authentifie avec une **clé d'API**
de sa réutilisation :

1. Dans sa réutilisation, le porteur crée une clé (nom et date d'expiration ;
   son mot de passe lui est redemandé). Le secret de la clé (`client_secret`)
   n'est affiché qu'une fois : il doit le noter.
2. L'application obtient un jeton d'accès avec cette clé :

   ```bash
   TOKEN=$(curl -s -u "$CLIENT_ID:$CLIENT_SECRET" \
     -d grant_type=client_credentials \
     https://rudi.mondomaine.fr/oauth2/token \
     | python3 -c "import sys,json; print(json.load(sys.stdin)['access_token'])")
   ```

3. Puis télécharge les fichiers des jeux ouverts, et des jeux restreints dont
   l'accès a été accordé. L'adresse de téléchargement est indiquée sur la page
   du jeu de données :

   ```bash
   curl -H "Authorization: Bearer $TOKEN" -o donnees.csv \
     https://rudi.mondomaine.fr/medias/<identifiant_du_jeu>/<identifiant_du_fichier>/dwnl
   ```

---

## En cas de problème

| Symptôme | Cause probable | Que faire |
|----------|----------------|-----------|
| Listes déroulantes vides dans le formulaire | Les listes du formulaire n'ont pas été définies | [TROUBLESHOOTING.md](../../TROUBLESHOOTING.md#listes-déroulantes-vides-dans-le-formulaire-de-réutilisation) |
| Personne ne reçoit une demande | Pas d'animateur, ou pas de membre dans l'organisation productrice (jeu restreint) | [Organisations et rattachement](./organisations-et-rattachement.md) |
| La fenêtre de décision n'a pas de bouton de validation | Anomalie connue de RUDI | [TROUBLESHOOTING.md](../../TROUBLESHOOTING.md#la-fenêtre--accepter-la-demande--ne-propose-que--annuler-) |
| Téléchargement refusé (erreur 401 ou 403) | Jeton absent ou expiré, ou accès au jeu restreint non accordé | Sections ci-dessus |
