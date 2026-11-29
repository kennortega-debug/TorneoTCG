#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
WORKFLOW="$ROOT/.github/workflows/ci.yml"
AUDIT="$ROOT/scripts/audit-ci-policy.sh"
TMP="$(mktemp)"
trap 'rm -f "$TMP"' EXIT

bash "$AUDIT" "$WORKFLOW"
cp "$WORKFLOW" "$TMP"
sed -i "0,/exit-code: '1'/s//exit-code: '0'/" "$TMP"
if bash "$AUDIT" "$TMP"; then
  echo "::error::La auditoría aceptó una política Trivy debilitada."
  exit 1
fi
echo "Prueba negativa correcta: la auditoría rechazó la eliminación del bloqueo Trivy."
