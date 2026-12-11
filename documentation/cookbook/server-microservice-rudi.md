# Comment séparer le déploiement d'un microservice RUDI sur un autre serveur ?

_Cas d'usage_ : je veux faire tourner l'un des microservices de RUDI sur un
serveur dédié, par exemple pour répartir la charge.

L'exemple utilise `apigateway`, le microservice des téléchargements ; la
démarche est la même pour les autres. Dans ce document :

* *ROOB_RUDI* est le serveur qui fait tourner tous les autres services, et le
  Traefik qui reçoit les visiteurs ;
* *ROOB_APIGATEWAY* est le serveur dédié à `apigateway`.

> **Avant de commencer.** Cette organisation n'est pas prise en charge par
> `deploy.sh` ni par `scripts/compose.sh`, et demande une bonne pratique de
> Docker Compose, de Traefik et des réseaux. Les deux serveurs communiquent par
> un **réseau privé** ; les ports ouverts entre eux (registry, base de données,
> microservice) ne doivent jamais être accessibles depuis Internet. Les deux
> serveurs partagent le même fichier `.env`.

## 1. Installer le microservice sur *ROOB_APIGATEWAY*

Récupérez ROOB, puis copiez depuis *ROOB_RUDI* le `.env` et les keystores du
microservice : `config/apigateway/rudi-https-certificate.jks` et
`config/apigateway/rudi-apigateway.jks`. Ne les régénérez pas : les clés
d'accès aux fichiers déjà chiffrées deviendraient illisibles.

```bash
git clone https://github.com/rudi-platform/rudi-out-of-the-box.git
cd rudi-out-of-the-box
# copier ici .env et config/apigateway/*.jks depuis ROOB_RUDI
```

Dans `config/apigateway/apigateway.properties.template`, faites pointer le
microservice vers le registry et la base de *ROOB_RUDI*, et donnez-lui
l'adresse sous laquelle les autres microservices le joindront :

```properties
eureka.client.serviceURL.defaultZone=https://${EUREKA_USER}:${EUREKA_PASSWORD}@<ip_privée_ROOB_RUDI>:8761/eureka
eureka.instance.hostname=<ip_privée_ROOB_APIGATEWAY>
spring.datasource.url=jdbc:postgresql://<ip_privée_ROOB_RUDI>:5432/rudi
```

Dans `docker-compose-rudi.yml`, ne gardez que le service `apigateway`, et
publiez son port sur l'adresse privée (`ports: - "<ip_privée_ROOB_APIGATEWAY>:8443:8443"`).
Puis :

```bash
./scripts/prepare-properties.sh
docker compose -f docker-compose-rudi.yml --profile "*" up -d apigateway
```

## 2. Adapter *ROOB_RUDI*

**Publier le registry et la base sur le réseau privé.** Dans
`docker-compose-rudi.yml`, ajoutez `ports: - "<ip_privée_ROOB_RUDI>:8761:8761"`
au service `registry` et `ports: - "<ip_privée_ROOB_RUDI>:5432:5432"` au service
`database`, et retirez le service `apigateway`.

**Faire relayer les téléchargements.** Les visiteurs téléchargent par
`https://rudi.<domaine>/medias/…`, servi par le Traefik de *ROOB_RUDI*. Les
règles de `docker-compose-network.yml` ne visent que des conteneurs locaux :
supprimez-y le service `apigateway`, et décrivez la route dans un fichier.

1. Dans `traefik/traefik.yml.template`, activez le fournisseur de fichiers
   (section `providers`) :

   ```yaml
     file:
       directory: "/etc/traefik/dynamic"
       watch: true
   ```

   et dans `docker-compose-network.yml`, montez le répertoire dans le service
   `reverse-proxy` : `- ./traefik/dynamic:/etc/traefik/dynamic:ro`.

2. Créez `traefik/dynamic/apigateway.yml` (remplacez le domaine et l'adresse) :

   ```yaml
   http:
     routers:
       apigateway:
         rule: "Host(`rudi.mondomaine.fr`) && (PathPrefix(`/apigateway`) || PathPrefix(`/medias`))"
         entryPoints: [websecure]
         tls:
           certResolver: letsencrypt
         middlewares: [apigateway-rewritepath]
         service: apigateway
     middlewares:
       apigateway-rewritepath:
         replacePathRegex:
           regex: "^/medias/(.*)"
           replacement: "/apigateway/datasets/$1"
     services:
       apigateway:
         loadBalancer:
           servers:
             - url: "https://<ip_privée_ROOB_APIGATEWAY>:8443"
   ```

**Certificats internes.** Les microservices s'appellent en HTTPS avec un
certificat interne : il doit couvrir l'adresse de *ROOB_APIGATEWAY*. Placez un
certificat qui la contient dans `certs/fullchain.pem` et `certs/privkey.pem`
(voir [scripts/README.md](../../scripts/README.md#generate-ssl-keystoressh)),
puis relancez `./scripts/generate-ssl-keystores.sh` sur les deux serveurs.

Régénérez la configuration et redémarrez :

```bash
./scripts/prepare-properties.sh
./scripts/compose.sh up -d
```

Reportez ces modifications à chaque mise à jour (voir
[Mettre à jour avec une configuration personnalisée](./update-instance-advanced-config.md)).
