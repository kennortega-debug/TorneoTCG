#!/usr/bin/env bash
set -euo pipefail

WORKFLOW_FILE="${1:-.github/workflows/ci.yml}"
fail() { echo "::error::$1"; exit 1; }
require() {
  local pattern="$1"
  local message="$2"
  grep -Eq "$pattern" "$WORKFLOW_FILE" || fail "$message"
}

[[ -f "$WORKFLOW_FILE" ]] || fail "No se encontró el workflow: $WORKFLOW_FILE"
require 'qualitygate\.wait=true' "Falta esperar el resultado del SonarQube Quality Gate."
TRIVY_GATES="$(grep -Fc "exit-code: '1'" "$WORKFLOW_FILE" || true)"
[[ "$TRIVY_GATES" -ge 5 ]] || fail "Los cinco escaneos Trivy deben bloquear vulnerabilidades HIGH/CRITICAL."
require 'severity: HIGH,CRITICAL' "Trivy debe revisar vulnerabilidades HIGH y CRITICAL."
require 'needs: \[tests, security, policy-audit\]' "El job de construcción debe depender de pruebas, seguridad y auditoría."
require "needs\.security\.result == 'success'" "Un fallo de seguridad no debe permitir continuar el pipeline."
require 'scripts/test-audit-ci-policy\.sh' "El workflow debe ejecutar la prueba negativa de la auditoría."

echo "Auditoría CI/CD correcta: Quality Gate, Trivy y dependencias obligatorias están configurados."
