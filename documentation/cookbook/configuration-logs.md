# Comment configurer les logs ?

_Cas d'usage_ : je veux consulter les logs de ma plateforme RUDI, les conserver
sur le serveur ou régler leur niveau de détail.

## Consulter les logs

Tous les services écrivent leurs logs sur la sortie de Docker : c'est le moyen
le plus simple de les lire.

```bash
./scripts/compose.sh logs --tail=200 kalim     # les 200 dernières lignes d'un service
./scripts/compose.sh logs -f acl               # suivre en direct (Ctrl+C pour sortir)
./scripts/compose.sh logs --since 1h | grep -i error   # erreurs de la dernière heure
docker compose -f docker-compose-producer.yml logs -f  # le nœud producteur
```

Les logs des microservices sont très verbeux : cherchez les lignes `ERROR` et
les lignes `Caused by` des traces d'erreur.

## Où sont les fichiers de logs

| Service | Fichiers |
|---------|----------|
| Microservices | Dans le conteneur, `/var/log/rudi/<service>/` : un fichier par jour. konsult et projekt les écrivent aussi sur le serveur, dans `/var/log/rudi/konsult` et `/var/log/rudi/projekt` |
| Traefik | Sur le serveur, `logs/traefik/` : `traefik.log` (fonctionnement, certificats) et `access.log` (requêtes reçues) |
| Magnolia | Dans le conteneur, `/usr/local/tomcat/webapps/ROOT/logs/` : un fichier par jour, supprimé après 240 jours |
| Dataverse, Solr, bases de données | Sortie de Docker uniquement |

Les fichiers écrits dans un conteneur sont perdus quand il est recréé (par
exemple à une mise à jour). Pour conserver ceux d'un autre microservice sur le
serveur, ajoutez dans `docker-compose-rudi.yml`, à la section `volumes` du
service, la même ligne que pour konsult :

```yaml
      - /var/log/rudi/<service>:/var/log/rudi/<service>
```

puis recréez le service : `./scripts/compose.sh up -d <service>`.

## Limiter la place occupée

Par défaut, Docker conserve sans limite la sortie des conteneurs. Pour la
plafonner sur tout le serveur, créez ou complétez `/etc/docker/daemon.json` :

```json
{
  "log-driver": "json-file",
  "log-opts": { "max-size": "50m", "max-file": "5" }
}
```

puis redémarrez Docker (`sudo systemctl restart docker`) et recréez les
conteneurs (`./scripts/compose.sh up -d --force-recreate`). Pensez aussi à
faire tourner les fichiers de `logs/traefik/` et de `/var/log/rudi/`, par
exemple avec `logrotate`.

## Régler le niveau de détail

Les microservices utilisent [Log4j](https://logging.apache.org/log4j/2.x/).
Chacun a son fichier de configuration, `config/<service>/log4j2.xml`, lu au
démarrage. Pour obtenir plus de détails sur un problème, passez le niveau
d'un journal de `info` à `debug`, puis redémarrez le service
(`./scripts/compose.sh restart <service>`). Pensez à revenir à `info` ensuite :
le niveau `debug` produit un volume de logs important.

La configuration des logs de Magnolia est dans `config/magnolia/default/log4j2.xml`.
Pour Dataverse, voir [la documentation de Dataverse](https://guides.dataverse.org/en/latest/container/dev-usage.html).
