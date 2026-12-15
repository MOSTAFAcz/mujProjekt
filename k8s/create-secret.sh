#!/usr/bin/env bash
# Vytvoří / přepíše Secret `mujprojekt-env` z lokálního .env.
# Secret vždy vzniká z .env, nikdy z manifestu, aby se tajemství
# nedostala do Gitu. Spusť z kořene repozitáře.
#
#   KUBECONFIG=~/.kube/config-sspu ./k8s/create-secret.sh [.env]
set -euo pipefail

ENV_FILE="${1:-.env}"
NAMESPACE="${NAMESPACE:-mujprojekt}"
HOST="${HOST:-mujprojekt.kube.sspu-opava.cz}"

[[ -f "$ENV_FILE" ]] || { echo "Chybí $ENV_FILE" >&2; exit 1; }

# Načtení .env (bez komentářů a prázdných řádků)
# shellcheck disable=SC1090
set -a; source "$ENV_FILE"; set +a

# V klastru nechci vývojové chování ani lokální SMTP — to vše se přepíše níže.
unset FASTAPI_ENV
# .env má DATABASE_URL směřující na docker-compose host `db` s lokálním heslem;
# v klastru je to stejně Service `db`, takže ho sestavím z POSTGRES_PASSWORD.
DATABASE_URL="postgresql://postgres:${POSTGRES_PASSWORD}@db:5432/app"
FRONTEND_HOST="https://${HOST}"

# Připravený soubor.pair hodnot, které Secret skutečně obsahuje
tmp="$(mktemp)"
trap 'rm -f "$tmp"' EXIT
printf '%s\n' \
  "DATABASE_URL=${DATABASE_URL}" \
  "FRONTEND_HOST=${FRONTEND_HOST}" \
  "PROJECT_NAME=${PROJECT_NAME:-}" \
  "SECRET_KEY=${SECRET_KEY:-}" \
  "FIRST_SUPERUSER=${FIRST_SUPERUSER:-}" \
  "FIRST_SUPERUSER_PASSWORD=${FIRST_SUPERUSER_PASSWORD:-}" \
  "POSTGRES_PASSWORD=${POSTGRES_PASSWORD:-}" \
  "SMTP_HOST=${SMTP_HOST:-}" \
  "SMTP_PORT=${SMTP_PORT:-}" \
  "SMTP_TLS=${SMTP_TLS:-}" \
  "EMAILS_FROM_EMAIL=${EMAILS_FROM_EMAIL:-}" \
  > "$tmp"

kubectl create secret generic mujprojekt-env \
  --namespace "$NAMESPACE" \
  --from-env-file="$tmp" \
  --dry-run=client -o yaml | kubectl apply -f -

echo "Secret mujprojekt-env v namespace $NAMESPACE je aktuální."
