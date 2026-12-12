#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
WORKFLOW_FILE="${1:-$ROOT/.github/workflows/ci.yml}"
fail() { echo "::error::$1"; exit 1; }
require_fixed() {
  local text="$1" message="$2"
  grep -Fq -- "$text" "$WORKFLOW_FILE" || fail "$message"
}
[[ -f "$WORKFLOW_FILE" ]] || fail "No se encontró el workflow: $WORKFLOW_FILE"
require_fixed 'qualitygate.wait=true' "Falta esperar el resultado del SonarQube Quality Gate."
TRIVY_GATES="$(grep -Fc "exit-code: '1'" "$WORKFLOW_FILE" || true)"
[[ "$TRIVY_GATES" -ge 5 ]] || fail "Los cinco escaneos Trivy deben bloquear vulnerabilidades HIGH/CRITICAL."
require_fixed 'severity: HIGH,CRITICAL' "Trivy debe revisar vulnerabilidades HIGH y CRITICAL."
require_fixed 'needs: [tests, security, policy-audit]' "El job de construcción debe depender de pruebas, seguridad y auditoría."
require_fixed "needs.security.result == 'success'" "Un fallo de seguridad no debe permitir continuar el pipeline."
require_fixed 'scripts/test-audit-ci-policy.sh' "El workflow debe ejecutar la prueba negativa de la auditoría."
require_fixed 'bash scripts/acceptance-tests.sh' "El pipeline debe bloquear el despliegue si falla aceptación."
for service in api-gateway eureka-server jugador-service recinto-service torneos-service; do
  grep -Eq 'mvn[[:space:]].*clean[[:space:]]+verify' "$ROOT/$service/Dockerfile" || fail "El Dockerfile de $service no ejecuta pruebas en el contenedor de build."
done
[[ -f "$ROOT/.github/workflows/dockerhub-release.yml" ]] || fail "Falta el workflow de publicación Docker Hub."
[[ -f "$ROOT/.github/workflows/security-scan.yml" ]] || fail "Falta el workflow de escaneo de secretos y dependencias."
[[ -f "$ROOT/k8s/istio/gateway.yaml" && -f "$ROOT/k8s/istio/security.yaml" ]] || fail "Falta configuración de Istio."
[[ -f "$ROOT/docs/ISTIO_CLOUDWATCH.md" ]] || fail "Falta documentación de CloudWatch."
echo "Auditoría CI/CD correcta: quality gate, Trivy, Docker tests, acceptance, seguridad, Istio y CloudWatch documentados."
