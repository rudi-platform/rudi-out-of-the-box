#!/bin/bash
# compose.sh - docker compose avec les fichiers de la plateforme RUDI
#
# Ajoute toujours les mêmes fichiers compose (portail, Dataverse, Magnolia,
# routage Traefik), plus MailHog quand aucun serveur SMTP n'est configuré
# (.env.smtp absent), et active tous les profils. Les arguments sont passés
# tels quels à docker compose.
#
# Exemples :
#   ./scripts/compose.sh ps
#   ./scripts/compose.sh up -d
#   ./scripts/compose.sh logs -f kalim
#   ./scripts/compose.sh restart acl
#
# Le nœud producteur a son propre fichier : docker compose -f docker-compose-producer.yml ...

set -e

cd "$(dirname "${BASH_SOURCE[0]}")/.."

FILES=(
  -f docker-compose-magnolia.yml
  -f docker-compose-rudi.yml
  -f docker-compose-dataverse.yml
  -f docker-compose-network.yml
)

if [ ! -f ".env.smtp" ]; then
  FILES+=(-f docker-compose-mailhog.yml)
fi

exec docker compose "${FILES[@]}" --profile "*" "$@"
