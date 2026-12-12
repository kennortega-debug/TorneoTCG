# Gobernanza y protección del repositorio

Configurar en GitHub Settings → Rules → Rulesets (o Branches → Branch protection rules) reglas activas para `main` y `develop`:

- Require a pull request before merging.
- Require 1 approval; el autor no puede aprobar su propio PR.
- Dismiss stale approvals when new commits are pushed.
- Require conversation resolution.
- Require status checks: auditoría CI/CD, SonarQube, secret scanning, dependency review y pruebas de contenedores.
- Require branches to be up to date before merging.
- Block force pushes and deletions.
- Restringir push directo y exigir PR.
- Crear Environment `production` con reviewers requeridos y protección de despliegue.

La protección es una configuración administrativa de GitHub: documentarla no la activa. Confirmar que el ruleset esté activo (no en modo Evaluate) y guardar captura de evidencia.

## Branching

- `main`: producción; cambios solo por PR aprobado.
- `develop`: integración; CI obligatorio en cada push.
- `feature/*`: nuevas funcionalidades; PR hacia develop.
- `hotfix/*`: correcciones urgentes; PR hacia main y sincronización posterior con develop.
