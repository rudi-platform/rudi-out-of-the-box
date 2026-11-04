# Comment configurer Magnolia CMS pour RUDI ?

_Cas d'usage_ : RUDI est installé et je veux que mon équipe puisse publier les
actualités, les pages légales (conditions d'utilisation, FAQ…) et les « valeurs
du projet » affichées sur le portail.

## Ce que fait Magnolia dans RUDI

Magnolia est le CMS du portail : les textes éditoriaux s'écrivent dans son
interface, `https://magnolia.<domaine>/.magnolia/admincentral`, puis le portail
les affiche. Le portail ne fait que lire : il récupère les contenus publiés
(par l'API de Magnolia et des pages de rendu HTML) sans se connecter.

Pour qu'un contenu apparaisse au bon endroit du portail, il doit être rangé
dans la bonne **catégorie** :

| Contenu | Application Magnolia | Catégorie | Où il apparaît sur le portail |
|---------|----------------------|-----------|-------------------------------|
| Actualités | **News** | `/rudi/news/a-la-une` | Section actualités de l'accueil |
| Conditions d'utilisation | **Terms** | `/rudi/terms/cgu` | Pied de page, inscription |
| Mentions légales, politique de confidentialité, droits d'auteur | **Terms** | `/rudi/terms/legal-mention`, `privacy-policy`, `copyrights` | Pied de page |
| Foire aux questions | **Terms** | `/rudi/terms/faq` | Pied de page |
| Valeurs du projet | **Project Values** | `/rudi/projectvalues/main` | Section « valeurs » de l'accueil |
| Bouton « Publier ses données » | **Project Values** | `/rudi/projectvalues/datasets-button` | Catalogue des jeux de données |

Les images se déposent dans l'application **Assets**, dossier `/rudi`.

## Ce qui est installé automatiquement

Au premier démarrage, Magnolia importe le **contenu de structure** de RUDI,
livré dans l'image (`image/magnolia/content/structure/`) :

- les catégories du tableau ci-dessus ;
- les pages de rendu que le portail appelle pour afficher les contenus ;
- les dossiers `/rudi` des applications News, Terms et Project Values, vides ;
- les rôles et groupes d'édition (voir [étape 3](#étape-3--créer-les-comptes-éditoriaux)) ;
- les droits de lecture anonyme dont le portail a besoin.

Aucun contenu éditorial ni compte utilisateur n'est installé : c'est à vous de
les créer.

---

## Étape 1 — Changer le mot de passe superuser

Magnolia démarre avec un compte `superuser` dont le mot de passe est
`superuser`. Tant qu'il n'est pas changé, n'importe qui peut prendre la main
sur les contenus du portail : changez-le dès que Magnolia répond.

1. Connectez-vous à `https://magnolia.<domaine>/.magnolia/admincentral` avec
   `superuser` / `superuser`.
2. **Security** → **Users** → `system` → `superuser`.
3. Saisissez le nouveau mot de passe dans **Password**, puis **Save**.

## Étape 2 — Vérifier le contenu de structure

Ces commandes interrogent Magnolia comme le fait le portail, sans
authentification :

```bash
# Les catégories /rudi/… doivent apparaître
curl -s https://magnolia.<domaine>/.rest/delivery/categories/v1 | python3 -m json.tool | grep '"@path"'

# Une page de rendu doit répondre 200
curl -s -o /dev/null -w '%{http_code}\n' https://magnolia.<domaine>/rudi/rudi-terms/one-term-title.html
```

Si ce n'est pas le cas, regardez dans l'application **Tasks** si des imports
attendent d'être acceptés, et dans les logs :

```bash
./scripts/compose.sh logs magnolia | grep -i -E "content-importer|bootstrap|import" | tail -20
```

## Étape 3 — Créer les comptes éditoriaux

Créez un compte par personne qui rédigera des contenus :

1. **Security** → **Users** → **Add user**.
2. Renseignez l'identifiant, le nom, l'adresse e-mail et le mot de passe.
3. Onglet **Groups** : ajoutez `editor`. Ce groupe peut tout éditer :
   actualités, pages légales, valeurs du projet et images.
4. **Save**.

Pour un accès plus restreint, n'ajoutez pas de groupe. Dans l'onglet **Roles**,
ajoutez `back_office_connexion` (accès à l'interface) et seulement les rôles
voulus :

| Rôle | Permet d'éditer |
|------|-----------------|
| `news_editor` | Les actualités |
| `terms_editor` | Les pages légales et la FAQ |
| `projectvalues_editor` | Les valeurs du projet et le bouton du catalogue |
| `Imaging-editor` | Les images |

## Étape 4 — Rédiger et publier les contenus

1. Dans l'application voulue (**News**, **Terms** ou **Project Values**),
   ouvrez le dossier `/rudi` et ajoutez un contenu.
2. Rédigez-le, et choisissez sa catégorie dans le tableau
   [du début](#ce-que-fait-magnolia-dans-rudi).
3. **Publiez-le** (action **Publish**) : un contenu non publié n'apparaît pas
   sur le portail.

Avant d'ouvrir le portail au public, rédigez au minimum les conditions
d'utilisation, les mentions légales et la politique de confidentialité.

Pour vérifier qu'un contenu est bien servi :

```bash
curl -s https://magnolia.<domaine>/.rest/delivery/terms/v1 | python3 -m json.tool | head -30
```

(remplacez `terms` par `news` ou `projectvalues` selon le cas)

## Étape 5 — Sauvegarder la clé d'activation

Au premier démarrage, Magnolia crée une paire de clés dans
`config/magnolia/default/magnolia-activation-keypair.properties`. Ce fichier
contient une clé privée : sauvegardez-le avec vos autres secrets (voir
[Sauvegarder](./data-persistence.md#sauvegarder)). Il n'est pas versionné.

---

## Où sont les données de Magnolia

Les contenus sont répartis entre deux emplacements :

- la base PostgreSQL (`database-data/magnolia/`) : textes, catégories,
  comptes, configuration ;
- `data/magnolia/repository/` : les images et autres fichiers.

Sauvegardez et restaurez toujours les deux ensemble : une base sans ses
fichiers affiche des images cassées.

## Mettre à jour le contenu de structure

Le contenu de structure fait partie de l'image `rudiplatform/magnolia`. Une
nouvelle version de ROOB peut le compléter (la v3.4.3 a ajouté la catégorie
FAQ, la v3.5.1 celle du bouton du catalogue). Après la mise à jour, l'image
reconstruite et Magnolia redémarré :

1. connectez-vous en `superuser` ;
2. ouvrez l'application **Tasks** ;
3. acceptez les tâches d'import proposées.

Magnolia ne remplace jamais d'office un contenu existant : vos modifications
faites dans l'interface sont conservées.

## L'image Docker de Magnolia

L'image est construite sur le serveur à partir de `image/magnolia/` (voir
[image/magnolia/README.md](../../image/magnolia/README.md)). Pour la
reconstruire après une modification :

```bash
./scripts/compose.sh build magnolia
./scripts/compose.sh up -d magnolia
```
