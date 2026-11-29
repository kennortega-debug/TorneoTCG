# Despliegue Kubernetes TorneoTCG

Los manifiestos despliegan MySQL con volumen persistente, Eureka, los tres microservicios de dominio y API Gateway. Los pods Spring exponen Actuator Prometheus y tienen probes de readiness/liveness y límites de CPU/memoria.

## Requisitos

- Clúster Kubernetes accesible mediante kubectl (por ejemplo, AKS, EKS o GKE).
- Permiso para descargar las imágenes GHCR del repositorio.
- En GitHub Actions: secretos `KUBE_CONFIG`, `MYSQL_ROOT_PASSWORD`, `GRAFANA_ADMIN_PASSWORD`, `GHCR_PULL_USERNAME` y `GHCR_PULL_TOKEN`.
- Helm 3.
- Secretos creados fuera del repositorio.

## Preparar secretos

No guardar credenciales en YAML ni en Git. Crear los secretos en el clúster:

```bash
kubectl create namespace torneotcg
kubectl -n torneotcg create secret generic torneotcg-secrets \
  --from-literal=mysql-root-password='CAMBIAR_POR_UNA_CLAVE_SEGURA'

kubectl create namespace monitoring
kubectl -n monitoring create secret generic torneotcg-grafana \
  --from-literal=admin-user=admin \
  --from-literal=admin-password='CAMBIAR_POR_UNA_CLAVE_SEGURA'
```

El workflow crea `ghcr-pull-secret` automáticamente usando `GHCR_PULL_USERNAME` y `GHCR_PULL_TOKEN` (token con permiso `read:packages`). Los cinco Deployments referencian ese secreto. No se cambia automáticamente la visibilidad de los paquetes.

## Instalar monitoreo

```bash
helm repo add prometheus-community https://prometheus-community.github.io/helm-charts
helm repo update
helm upgrade --install kube-prometheus-stack prometheus-community/kube-prometheus-stack \
  --namespace monitoring --create-namespace \
  -f k8s/observability/values.yaml
```

Aplicar alertas y servicios:

```bash
kubectl apply -f k8s/torneotcg.yaml
kubectl apply -f k8s/observability/torneotcg-alerts.yaml
```

El Service de API Gateway usa LoadBalancer; el proveedor cloud asignará una IP o hostname público. Configurar TLS e Ingress antes de exponerlo en producción.

## Imágenes

Las imágenes se publican en GHCR con tags SHA por el pipeline. Para actualizar a un commit concreto:

```bash
kubectl -n torneotcg set image deployment/api-gateway api-gateway=ghcr.io/kennortega-debug/torneotcg-api-gateway:COMMIT_SHA
kubectl -n torneotcg set image deployment/eureka-server eureka-server=ghcr.io/kennortega-debug/torneotcg-eureka-server:COMMIT_SHA
kubectl -n torneotcg set image deployment/jugador-service jugador-service=ghcr.io/kennortega-debug/torneotcg-jugador-service:COMMIT_SHA
kubectl -n torneotcg set image deployment/recinto-service recinto-service=ghcr.io/kennortega-debug/torneotcg-recinto-service:COMMIT_SHA
kubectl -n torneotcg set image deployment/torneos-service torneos-service=ghcr.io/kennortega-debug/torneotcg-torneos-service:COMMIT_SHA
kubectl -n torneotcg rollout status deployment --timeout=5m
```

El workflow solo realizará el despliegue remoto cuando estén configurados los cinco secretos indicados en Requisitos. La ejecución de la EV3 no debe confundirse con el despliegue local/efímero de Docker Compose.
