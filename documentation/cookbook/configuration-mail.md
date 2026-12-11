# Comment configurer l'envoi de mails ?

_Cas d'usage_ : je veux que mon portail envoie ses e-mails (activation des
comptes, mot de passe oublié, demandes à traiter) par mon serveur SMTP.

Sans e-mails, un nouvel usager ne reçoit pas le lien qui active son compte :
il ne peut pas se connecter. Un serveur SMTP est donc indispensable à une
instance ouverte au public.

## Ce qu'il vous faut

Les paramètres de votre serveur SMTP, fournis par votre hébergeur de messagerie
ou votre service d'envoi :

- l'hôte et le port (le plus souvent 587, avec STARTTLS) ;
- un identifiant et un mot de passe ;
- l'adresse d'expédition, que ce compte doit avoir le droit d'utiliser (par
  exemple `nepasrepondre@mondomaine.fr`).

## Configurer le serveur SMTP

Les paramètres sont dans le fichier `.env.smtp`, qui n'est pas versionné :

```bash
cp .env.smtp.example .env.smtp
nano .env.smtp
```

```
SMTP_HOST=smtp.mondomaine.fr
SMTP_PORT=587
SMTP_AUTH=true
SMTP_STARTTLS=true
SMTP_USERNAME=rudi@mondomaine.fr
SMTP_PASSWORD=…
SMTP_FROM=nepasrepondre@mondomaine.fr
```

À l'installation, créez ce fichier avant de lancer `deploy.sh`
([étape 3 du guide d'installation](./roob-to-prod.md#étape-3--configurer-lenvoi-des-e-mails)).
Sur une instance déjà installée, appliquez-le puis redémarrez les services qui
envoient des e-mails :

```bash
./scripts/prepare-properties.sh
./scripts/compose.sh restart acl kalim projekt selfdata strukture
```

Pour vérifier, demandez un nouveau mot de passe sur la page de connexion du
portail : l'e-mail doit arriver dans la minute. Sinon, voir
[Les e-mails ne partent pas](../../TROUBLESHOOTING.md#les-e-mails-ne-partent-pas).

## Tester sans serveur SMTP : MailHog

Sans `.env.smtp`, les e-mails sont envoyés à
[MailHog](https://github.com/mailhog/MailHog), qui les garde sans les
transmettre. C'est pratique pour essayer la plateforme, mais **pas pour une
instance publique** : les usagers ne reçoivent rien.

`deploy.sh` et `./scripts/compose.sh` démarrent MailHog automatiquement tant
que `.env.smtp` est absent. Son interface web n'est accessible que depuis le
serveur ; consultez-la par un tunnel SSH :

```bash
# depuis votre poste
ssh -L 8025:127.0.0.1:8025 utilisateur@mon-serveur
# puis ouvrir http://localhost:8025 dans votre navigateur
```

Quand vous passez à un vrai serveur SMTP, créez `.env.smtp`
([ci-dessus](#configurer-le-serveur-smtp)), puis arrêtez MailHog :

```bash
docker rm -f rudiplatform-mailhog-1
```

## Pour aller plus loin : les propriétés générées

Les microservices qui envoient des e-mails sont acl, kalim, projekt, selfdata
et strukture. `prepare-properties.sh` reporte les valeurs de `.env.smtp` dans
leurs fichiers de configuration (`config/<service>/<service>.properties`), à
partir des modèles `config/<service>/<service>.properties.template`. Si vous
avez besoin d'un réglage supplémentaire, modifiez le modèle : le fichier
généré est réécrit à chaque exécution du script.

| Propriété | Variable de `.env.smtp` | Rôle |
|-----------|-------------------------|------|
| `mail.smtp.host` | `SMTP_HOST` | Hôte du serveur SMTP |
| `mail.smtp.port` | `SMTP_PORT` | Port |
| `mail.smtp.auth` | `SMTP_AUTH` | Authentification (`true` ou `false`) |
| `mail.smtp.user` | `SMTP_USERNAME` | Identifiant |
| `mail.smtp.password` | `SMTP_PASSWORD` | Mot de passe |
| `mail.smtp.starttls.enable` | `SMTP_STARTTLS` | Chiffrement STARTTLS (`true` ou `false`) |
| `mail.from` | `SMTP_FROM` | Adresse d'expédition |
| `mail.debug` | — | `true` pour journaliser les échanges avec le serveur SMTP (diagnostic) |
