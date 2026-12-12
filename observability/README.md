# Observabilidad TorneoTCG

La pila local incorpora Prometheus, Grafana, Loki y Grafana Alloy. cAdvisor y Node Exporter publican métricas de recursos; Spring Boot Actuator expone métricas Micrometer en `/actuator/prometheus`.

## Acceso local

- Grafana: http://localhost:3000
- Prometheus: http://localhost:9090
- Loki: http://localhost:3100/ready
- Pushgateway: http://localhost:9091

Credenciales iniciales de Grafana: usuario `admin`; contraseña definida en `GRAFANA_ADMIN_PASSWORD` dentro de `.env`.

## Métricas y logs

- Disponibilidad: `up` y healthchecks de los cinco microservicios.
- CPU/memoria: cAdvisor y Node Exporter.
- Errores HTTP: `http_server_requests_seconds_count{status=~"5.."}`.
- Cobertura y duración de despliegue: métricas publicadas por el workflow mediante Pushgateway.
- Logs: Alloy descubre los contenedores Docker y envía sus logs a Loki.

El dashboard `TorneoTCG - Observabilidad` se provisiona automáticamente en Grafana.

## Seguridad

Esta configuración está pensada para desarrollo y demostración. No publicar Prometheus, Loki, Pushgateway ni los endpoints Actuator directamente en Internet. En producción se deben habilitar autenticación, TLS, retención y almacenamiento persistente adecuado.
