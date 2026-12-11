# Comment déclarer une organisation productrice et la rattacher à un nœud ?

_Cas d'usage_ : mon nœud producteur est installé ; je veux qu'il publie des
jeux de données au nom de mon organisation.

## Pourquoi c'est nécessaire

Sur le portail, chaque jeu de données est publié **au nom d'une
organisation** (une collectivité, une entreprise, une association…). Le
portail refuse un jeu de données dont l'organisation est inconnue, ou qu'un
nœud n'est pas autorisé à représenter. Il faut donc :

1. que l'organisation existe sur le portail ;
2. qu'elle soit **rattachée** au nœud, c'est-à-dire que le nœud soit autorisé à
   publier en son nom.

Ces deux opérations sont des **demandes**, validées sur le portail par un
**animateur** (un compte qui a le rôle `MODERATOR`), dans
**« Mes notifications »**. Le même principe s'applique aux autres demandes
concernant les organisations :

| Demande | Faite par | Validée par |
|---------|-----------|-------------|
| Création d'une organisation | Le nœud (depuis son manager) ou un usager du portail | Un animateur |
| Rattachement d'une organisation à un nœud | Le nœud | Un animateur |
| Détachement | Le nœud | Un animateur |
| Modification d'une organisation (description, image, téléphone, e-mail) | Un administrateur de l'organisation | Un animateur |
| Archivage d'une organisation | Un administrateur de l'organisation | Un animateur |

Le portail prévient par e-mail les personnes qui ont une demande à traiter,
et les nœuds rattachés quand une organisation est modifiée.

---

## Étape 1 — Disposer d'un animateur

L'administrateur créé à
l'[étape 6 du guide d'installation](./roob-to-prod.md#étape-6--créer-le-premier-administrateur)
est déjà animateur. Pour confier ce rôle à une autre personne, qui doit d'abord
avoir créé son compte sur le portail (ici `animateur@mondomaine.fr`) :

```bash
docker exec rudiplatform-database-1 psql -U rudi -d rudi -c "
INSERT INTO acl_data.user_role (user_fk, role_fk)
SELECT u.id, r.id FROM acl_data.user_ u, acl_data.role r
WHERE u.login = 'animateur@mondomaine.fr' AND r.code = 'MODERATOR'
  AND NOT EXISTS (SELECT 1 FROM acl_data.user_role ur WHERE ur.user_fk = u.id AND ur.role_fk = r.id);"
```

La personne doit se déconnecter puis se reconnecter pour que le rôle soit pris
en compte.

## Étape 2 — Faire exister l'organisation sur le portail

### Depuis le nœud producteur (cas le plus courant)

1. Dans le manager du nœud (`https://<nœud>/manager/`), créez l'organisation.
   Le nœud envoie aussitôt au portail deux demandes : la création de
   l'organisation et son rattachement au nœud.
2. Sur le portail, en animateur : **« Mes notifications »**, ouvrez la demande
   « Traitement de la demande de déclaration d'organisation », puis
   **« Accepter la demande »**.
3. Acceptez de la même façon la demande de rattachement : l'organisation est
   alors prête, passez directement à
   l'[étape suivante](#publier-des-jeux-de-données).
4. Dans le manager, l'organisation apparaît « validée » et « rattachée ».

### Depuis le portail

Pour une organisation qui n'a pas encore de nœud, ou qui ne publie pas de
données mais porte des réutilisations :

1. Un usager connecté va dans **« Mon espace » > « Mes organisations »** et
   déclare l'organisation (nom, description, image).
2. Un animateur accepte la demande dans **« Mes notifications »**. L'usager
   devient administrateur de l'organisation.

> Si la fenêtre « Accepter la demande » ne propose que « Annuler », c'est une
> anomalie connue de RUDI : voir
> [TROUBLESHOOTING.md](../../TROUBLESHOOTING.md#la-fenêtre--accepter-la-demande--ne-propose-que--annuler-).

## Étape 3 — Rattacher l'organisation au nœud

Cette étape ne concerne que les organisations créées depuis le portail : pour
celles créées par le nœud, le rattachement a été demandé à l'étape 2.

1. Dans le manager du nœud, ajoutez un producteur de données : recherchez
   l'organisation publiée sur le portail (par son nom ou son identifiant) et
   sélectionnez-la.
2. Sur le portail, un animateur accepte la demande de rattachement.

## Publier des jeux de données

Une fois l'organisation validée et rattachée, le nœud peut publier des jeux de
données en son nom : voir
[Publier un premier jeu de données de test](./cycle-de-vie-donnees.md#publier-un-premier-jeu-de-données-de-test).

---

## Gérer les organisations au quotidien

| Pour… | Où |
|-------|----|
| Ajouter ou retirer un membre, le nommer administrateur ou éditeur de l'organisation | Page de l'organisation, onglet d'administration (administrateurs de l'organisation) |
| Modifier la description, l'image ou les contacts | Page de l'organisation ; publié après validation par un animateur |
| Archiver l'organisation | **« Mes organisations »**. Ses membres sont retirés ; ses réutilisations restent visibles ou sont archivées |
| Ne plus publier par un nœud | Manager du nœud (détachement), puis validation par un animateur |

Les membres d'une organisation reçoivent aussi les demandes d'accès à ses jeux
de données restreints (voir [Réutilisations](./reutilisations.md#accéder-à-un-jeu-de-données-restreint)).
Une organisation créée par un nœud n'a pas de membre au départ : ajoutez-en au
moins un.

### Types d'adresses

Les adresses des organisations (contact, siège…) sont qualifiées par un
« type d'adresse ». Cette liste est vide à l'installation et le portail n'a pas
d'écran pour la remplir : ajoutez les types dont vous avez besoin par l'API,
avec un compte administrateur. Chaque type a une nature (`type`) parmi
`POSTAL`, `PHONE`, `EMAIL` et `WEBSITE` :

```bash
set -a; source .env; set +a
TOKEN=$(curl -s -X POST "https://rudi.$base_dn/authenticate" \
  --data-urlencode "login=admin@mondomaine.fr" --data-urlencode 'password=MotDePasse' \
  | python3 -c "import sys,json; print(json.load(sys.stdin)['jwtToken'].replace('Bearer ',''))")

curl -s -X POST "https://rudi.$base_dn/strukture/v1/addressRoles" \
  -H "Authorization: Bearer $TOKEN" -H "Content-Type: application/json" \
  -d '{"code": "contact", "label": "Contact", "type": "EMAIL", "order": 1, "openingDate": "2026-01-01T00:00:00"}'
```

---

## En cas de problème

| Symptôme | Cause probable | Que faire |
|----------|----------------|-----------|
| Aucune demande dans « Mes notifications » | Le compte n'a pas le rôle d'animateur | [Étape 1](#étape-1--disposer-dun-animateur) |
| « Accepter la demande » ne propose que « Annuler » | Anomalie connue de RUDI | [TROUBLESHOOTING.md](../../TROUBLESHOOTING.md#la-fenêtre--accepter-la-demande--ne-propose-que--annuler-) |
| Dans le manager, la recherche d'organisation échoue (erreur 401) | Le nœud n'arrive pas à s'authentifier auprès du portail | [Nœud producteur](./configuration-producer-node.md#pourquoi-déclarer-le-nœud-avant-de-le-démarrer) |
| Le rapport de publication d'un jeu de données indique l'erreur `ERR-113` | L'organisation est inconnue du portail ou pas rattachée au nœud | Étapes 2 et 3 |
