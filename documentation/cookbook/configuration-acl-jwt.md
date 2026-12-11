# Comment générer une clé privée persistée pour signer les JWT ?

_Cas d'usage_ : je veux comprendre comment sont signés les jetons de connexion
du portail, ou recréer la clé à la main.

## Pourquoi une clé persistée

Quand un usager se connecte, le microservice acl lui remet un **jeton de
connexion** (JWT), signé avec une clé privée. Les autres microservices
vérifient ce jeton auprès d'acl.

Si acl n'a pas de clé enregistrée, il en tire une au hasard à chaque démarrage.
Tous les jetons deviennent alors invalides à chaque redémarrage d'acl : les
usagers connectés voient des boutons disparaître ou des actions échouer
jusqu'à ce qu'ils se reconnectent. La clé est donc conservée dans un keystore,
`config/acl/rudi-jwt.jks`.

## Avec l'installation automatisée

Vous n'avez rien à faire :

- `generate-passwords.sh` génère le mot de passe du keystore
  (`JWT_KEYSTORE_PASSWORD` dans `.env`) ;
- `generate-ssl-keystores.sh` crée `config/acl/rudi-jwt.jks`, et ne l'écrase
  jamais s'il existe ;
- le modèle `config/acl/acl.properties.template` configure acl pour l'utiliser.

Sauvegardez ce keystore avec `.env` (voir
[Sauvegarder](./data-persistence.md#sauvegarder)).

## Créer le keystore à la main

Depuis le répertoire de ROOB, avec `keytool` (fourni avec le JDK Java) :

```bash
set -a; source .env; set +a
keytool -genkeypair \
  -alias rudi-jwt \
  -keyalg RSA \
  -keysize 2048 \
  -validity 3650 \
  -storetype PKCS12 \
  -keystore ./config/acl/rudi-jwt.jks \
  -storepass "$JWT_KEYSTORE_PASSWORD" \
  -keypass "$JWT_KEYSTORE_PASSWORD" \
  -dname "CN=RUDI JWT,O=RUDI Platform,C=FR"
chmod 600 ./config/acl/rudi-jwt.jks
```

acl attend un keystore au format PKCS12, avec le même mot de passe pour le
keystore et pour la clé. Le modèle `config/acl/acl.properties.template`
contient déjà la configuration correspondante (`config/acl/` est visible dans
le conteneur sous `/etc/rudi/config/`) :

```properties
security.jwt.keystore=/etc/rudi/config/rudi-jwt.jks
security.jwt.keystore.password=${JWT_KEYSTORE_PASSWORD}
security.jwt.keystore.alias=rudi-jwt
```

Régénérez la configuration et redémarrez acl :

```bash
./scripts/prepare-properties.sh
./scripts/compose.sh restart acl
```

Les usagers connectés doivent se reconnecter pour obtenir un jeton signé avec
la nouvelle clé.
