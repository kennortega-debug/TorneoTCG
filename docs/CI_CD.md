# Diseño del pipeline CI/CD

## Objetivo

Automatizar la integración y entrega del sistema TorneoTCG con controles verificables antes de ejecutar el despliegue simulado.

## Flujo

```text
Push / Pull Request
        |
        v
JUnit + Maven (5 módulos)
        |
        v
SonarQube Quality Gate
        |
        v
Docker Compose build
        |
        v
Trivy (HIGH / CRITICAL)
        |
        +---- PR o develop: validación y fin
        |
        +---- push main: despliegue simulado
                         |
                         v
                 Healthcheck Gateway
                         |
                         v
                 Logs y limpieza
```

## Políticas de calidad

- Todos los módulos compilan con Java 21, la misma versión declarada en Maven y utilizada por los Dockerfiles.
- La etapa de análisis depende de que todas las pruebas terminen correctamente.
- Un Quality Gate no aprobado impide construir y desplegar.
- Trivy devuelve código distinto de cero ante vulnerabilidades HIGH o CRITICAL no corregidas; eso bloquea el job posterior.
- El despliegue se ejecuta solo desde `main` y utiliza imágenes etiquetadas con el SHA completo del commit.

## Entorno cloud simulado

El runner Ubuntu de GitHub Actions funciona como entorno temporal. Docker Compose crea MySQL, Eureka, los tres microservicios de dominio y API Gateway en una red privada. El despliegue espera que los healthchecks estén correctos y valida el endpoint de salud del Gateway. Al terminar, se eliminan contenedores, red y volúmenes del entorno de prueba.

## Dependencias y seguridad

Dependabot mantiene actualizados los POM de los cinco módulos, las imágenes base de Docker y las acciones de GitHub. SonarQube analiza el código Java. Trivy escanea las imágenes construidas. Las contraseñas no se guardan en el repositorio: para la ejecución CI se genera una clave aleatoria de vida corta y para el entorno local se usa un archivo `.env` excluido por Git.

## Evidencias a revisar

- Pestaña **Actions**: ejecución de los jobs `Pruebas`, `Análisis estático SonarQube` y `Construcción, escaneo y despliegue Compose`.
- Artefactos `surefire-*`: resultados de JUnit/Surefire.
- Logs del job de despliegue: resultado de `docker compose ps` y healthcheck del Gateway.
- Pestaña **Insights / Dependency graph**: actualizaciones de Dependabot.
- SHA de la imagen: corresponde al commit desplegado.

 
## Observabilidad y métricas (EV3)

Docker Compose incorpora Prometheus, Grafana, Loki, Grafana Alloy, cAdvisor, Node Exporter y Pushgateway. Los cinco servicios Spring exponen Micrometer en `/actuator/prometheus`; Actuator debe permanecer accesible solo desde la red interna de monitoreo.

JaCoCo genera `target/site/jacoco/jacoco.xml` en cada módulo. GitHub Actions publica esos reportes como artefactos, los descarga en el job de integración y calcula `torneotcg_test_coverage_percent`. Tras el despliegue simulado publica también `torneotcg_deployment_duration_seconds` en Pushgateway. Prometheus recolecta ambas métricas y Grafana las presenta junto con CPU, memoria, disponibilidad, errores HTTP 5xx y logs consultados desde Loki.

Alloy utiliza la API local de Docker para descubrir contenedores y enviar sus logs a Loki. cAdvisor obtiene métricas por contenedor y Node Exporter aporta métricas del host (especialmente útil en Linux).

## Kubernetes y cumplimiento

Los manifiestos se encuentran en `k8s/`. Incluyen probes de readiness/liveness, límites de recursos, MySQL con PVC, servicio LoadBalancer para API Gateway y endpoints Prometheus. `k8s/observability/values.yaml` configura kube-prometheus-stack; `torneotcg-alerts.yaml` define alertas de disponibilidad y errores HTTP.

El workflow de AWS publica imágenes versionadas por SHA en Amazon ECR. La autenticación cloud se realiza mediante OIDC/IAM y los secretos de aplicación se inyectan desde GitHub Actions/Kubernetes; no se almacenan en el repositorio.


### Prueba de bloqueo de políticas

`scripts/audit-ci-policy.sh` comprueba que SonarQube espera el Quality Gate, que Trivy devuelve error ante vulnerabilidades HIGH/CRITICAL y que el job de construcción depende de los gates. `scripts/test-audit-ci-policy.sh` ejecuta la auditoría sobre el workflow real y luego sobre una copia deliberadamente debilitada; la segunda ejecución debe fallar. Así se verifica que una eliminación accidental del control no pase inadvertida. Además, las etapas de construcción y despliegue dependen de que las pruebas, SonarQube y la auditoría terminen correctamente.


## Despliegue cloud en AWS (EP3)

El despliegue real en Amazon EKS se ejecuta manualmente desde la rama `feature/ep3-observability` mediante el job `deploy-aws-eks`. Este job depende del pipeline de pruebas, SonarQube Quality Gate, auditoría de políticas, construcción Docker y escaneo Trivy. No se ejecuta en Pull Requests ni modifica `main`.

La autenticación utiliza GitHub Actions OIDC para asumir un rol IAM temporal. Se requieren las variables `AWS_REGION` y `EKS_CLUSTER_NAME`, y los secretos `AWS_ROLE_ARN`, `MYSQL_ROOT_PASSWORD` y `GRAFANA_ADMIN_PASSWORD`. No se almacenan access keys ni kubeconfig estáticos.

El job crea los repositorios ECR si no existen, construye y escanea las cinco imágenes y las publica con el SHA inmutable del commit. Después ejecuta `aws eks update-kubeconfig`, crea secretos Kubernetes, instala `kube-prometheus-stack` con Helm y aplica los manifiestos. Los nodos EKS necesitan permiso IAM de lectura ECR y el rol de GitHub Actions debe estar autorizado mediante EKS Access Entries.

El despliegue real requiere aprovisionar previamente el clúster EKS, nodos, red y proveedor OIDC/rol IAM. La ejecución manual del workflow no crea la infraestructura EKS y no demuestra un despliegue exitoso hasta que el job termine correctamente. Revisar `k8s/README.md` para el procedimiento y permisos.


## Controles EFT

- Cada Dockerfile ejecuta `mvn clean verify` en la etapa de construcción multi-stage; un test fallido detiene la creación de la imagen final.
- `dockerhub-release.yml` ejecuta build de las cinco imágenes y un despliegue de integración con pruebas de aceptación; la publicación SHA-tagged en Docker Hub depende de la aceptación.
- `security-scan.yml` ejecuta Gitleaks en pushes y PRs y Dependency Review en PRs.
- `scripts/acceptance-tests.sh` comprueba salud del API Gateway, registro de Eureka y lecturas GET a jugadores, recintos y torneos.
- Para EKS, el workflow instala Metrics Server, Istio y el add-on `amazon-cloudwatch-observability`; después aplica Gateway, VirtualService, mTLS y HPA.
- La protección de `main` y `develop` requiere un ruleset administrativo documentado en `docs/GITHUB_PROTECTION.md`; debe habilitarse y verificarse manualmente en GitHub Settings.
