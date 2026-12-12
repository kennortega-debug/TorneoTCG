#!/usr/bin/env bash
set -euo pipefail

BASE_URL="${BASE_URL:-http://localhost:8080}"
EUREKA_URL="${EUREKA_URL:-http://localhost:8761}"
EUREKA_WAIT_SECONDS="${EUREKA_WAIT_SECONDS:-120}"
EUREKA_POLL_INTERVAL="${EUREKA_POLL_INTERVAL:-3}"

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

wait_for_eureka_app() {
  local app="$1" elapsed=0 registry=""
  echo "Esperando registro de $app en Eureka (máximo ${EUREKA_WAIT_SECONDS}s)..."
  while (( elapsed < EUREKA_WAIT_SECONDS )); do
    registry="$(curl --silent --show-error --max-time 10 \
      "$EUREKA_URL/eureka/apps" -H "Accept: application/json" 2>/dev/null || true)"
    if grep -Eiq "\"name\"[[:space:]]*:[[:space:]]*\"$app\"" <<<"$registry"; then
      echo "OK Eureka registra $app después de ${elapsed}s"
      return 0
    fi
    sleep "$EUREKA_POLL_INTERVAL"
    elapsed=$((elapsed + EUREKA_POLL_INTERVAL))
  done

  echo "::error::Eureka no registró $app dentro de ${EUREKA_WAIT_SECONDS}s."
  echo "Registro recibido:"
  if command -v jq >/dev/null 2>&1 && [[ -n "$registry" ]]; then
    jq -r '.applications.application[]?.name // empty' <<<"$registry" || true
  else
    printf '%s\n' "$registry"
  fi
  return 1
}

check_http "API Gateway health" "$BASE_URL/actuator/health"
check_http "Eureka registry" "$EUREKA_URL/eureka/apps"
for resource in jugadores recintos torneos; do
  check_http "GET /api/v1/$resource" "$BASE_URL/api/v1/$resource" "200 204"
done

for app in JUGADOR-SERVICE RECINTO-SERVICE TORNEOS-SERVICE API-GATEWAY; do
  wait_for_eureka_app "$app"
done

echo "Pruebas de aceptación aprobadas: salud, registro de servicios y consultas GET funcionales."
