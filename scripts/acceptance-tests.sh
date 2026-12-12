#!/usr/bin/env bash
set -euo pipefail
BASE_URL="${BASE_URL:-http://localhost:8080}"
EUREKA_URL="${EUREKA_URL:-http://localhost:8761}"
check_http() {
  local name="$1" url="$2" expected="${3:-200}" code
  code="$(curl --silent --show-error --output /tmp/torneotcg-acceptance-body --write-out '%{http_code}' --max-time 15 "$url")"
  if [[ " $expected " != *" $code "* ]]; then
    echo "::error::$name devolvió HTTP $code; se esperaba uno de: $expected"
    cat /tmp/torneotcg-acceptance-body || true
    exit 1
  fi
  echo "OK $name (HTTP $code)"
}
check_http "API Gateway health" "$BASE_URL/actuator/health"
check_http "Eureka registry" "$EUREKA_URL/eureka/apps"
for resource in jugadores recintos torneos; do
  check_http "GET /api/v1/$resource" "$BASE_URL/api/v1/$resource" "200 204"
done
registry="$(curl -fsS --max-time 15 "$EUREKA_URL/eureka/apps" -H "Accept: application/json")"
for app in JUGADOR-SERVICE RECINTO-SERVICE TORNEOS-SERVICE API-GATEWAY; do
  grep -q "$app" <<<"$registry" || { echo "::error::Eureka no registra $app"; exit 1; }
done
echo "Pruebas de aceptación aprobadas: salud, registro y consultas GET funcionales."
