# Despliegue Kubernetes TorneoTCG en Amazon EKS

Este proyecto despliega MySQL con volumen persistente, Eureka, los tres microservicios de dominio y API Gateway en Amazon EKS. Prometheus Operator/Grafana se instala con Helm.

## Requisitos AWS

- Cuenta AWS con permisos para crear/administrar EKS, ECR, IAM, VPC y recursos asociados.
- Clúster EKS ya creado y con nodos administrados (o capacidad de cómputo equivalente).
- El rol IAM de los nodos EKS debe incluir `AmazonEC2ContainerRegistryReadOnly` para descargar imágenes privadas de ECR. También debe existir una StorageClass predeterminada con EBS CSI para el PVC de MySQL.
- El rol IAM asumido por GitHub Actions debe estar autorizado en el clúster mediante un EKS Access Entry, con permisos Kubernetes suficientes para el namespace `torneotcg` y `monitoring`. Para el primer laboratorio puede asignarse temporalmente `AmazonEKSClusterAdminPolicy`; después conviene reducir privilegios.
- Helm 3, kubectl y AWS CLI (el workflow instala/configura lo necesario en el runner).

## Configuración GitHub Actions

En **Settings → Secrets and variables → Actions** configurar:

**Variables**
- `AWS_REGION`: región AWS donde se creó EKS, por ejemplo `us-east-1`.
- `EKS_CLUSTER_NAME`: nombre exacto del clúster.

**Secrets**
- `AWS_ROLE_ARN`: ARN del rol IAM que GitHub Actions asumirá mediante OIDC.
- `MYSQL_ROOT_PASSWORD`: contraseña robusta de MySQL.
- `GRAFANA_ADMIN_PASSWORD`: contraseña robusta de Grafana.

No se deben crear ni almacenar `AWS_ACCESS_KEY_ID`, `AWS_SECRET_ACCESS_KEY` ni kubeconfig estáticos en GitHub. La autenticación del pipeline utiliza tokens OIDC temporales.

### Relación de confianza OIDC

Crear un proveedor de identidad IAM con:
- URL: `https://token.actions.githubusercontent.com`
- Audience: `sts.amazonaws.com`

En la política de confianza del rol restringir `sub` a:
```text
repo:kennortega-debug/TorneoTCG:ref:refs/heads/feature/ep3-observability
```
y `aud` a `sts.amazonaws.com`. No usar comodines que permitan asumir el rol desde cualquier repositorio o rama.

El rol requiere, como mínimo, una política IAM limitada con:
- `ecr:DescribeRepositories`, `ecr:CreateRepository`, `ecr:GetAuthorizationToken`, `ecr:BatchCheckLayerAvailability`, `ecr:InitiateLayerUpload`, `ecr:UploadLayerPart`, `ecr:CompleteLayerUpload`, `ecr:PutImage`.
- `eks:DescribeCluster` para el clúster objetivo.
- La autorización Kubernetes se configura por separado mediante EKS Access Entries.

## Ejecutar el despliegue

1. Crear el clúster EKS y sus nodos en AWS. Verificar costos de control plane, EC2, volúmenes, balanceadores, NAT Gateway y transferencia.
2. Crear el proveedor OIDC y el rol IAM con la política de confianza anterior.
3. Agregar el rol al clúster EKS mediante **EKS → Access entries** y asignar permisos Kubernetes.
4. Configurar las dos variables y tres secretos en GitHub.
5. Abrir **Actions → CI/CD - TorneoTCG → Run workflow**.
6. Seleccionar la rama `feature/ep3-observability` y ejecutar manualmente.
7. El workflow ejecuta pruebas, SonarQube, auditoría de políticas y escaneo Trivy antes de asumir el rol AWS.
8. El pipeline crea los repositorios ECR si no existen, publica cinco imágenes con tag inmutable SHA, actualiza kubeconfig con AWS CLI, instala kube-prometheus-stack y aplica los manifiestos.

El despliegue remoto está limitado deliberadamente a la ejecución manual desde `feature/ep3-observability`. No se ejecuta desde PR ni desde `main`.

## Manifiestos e imágenes

`k8s/torneotcg.yaml` utiliza variables sustituidas por `envsubst` durante el workflow:
- `AWS_ACCOUNT_ID`
- `AWS_REGION`
- `GITHUB_SHA`

Los cinco Deployments utilizan imágenes ECR versionadas por SHA. Los nodos EKS descargan imágenes usando su rol IAM; no se necesita `imagePullSecret` de GHCR.

## Persistencia, exposición y monitoreo

- MySQL utiliza StatefulSet y PVC de 10 GiB. Verificar que exista una StorageClass predeterminada compatible con EBS CSI.
- API Gateway utiliza un Service tipo LoadBalancer; AWS aprovisionará un balanceador y generará costos.
- Prometheus/Grafana se instala en el namespace `monitoring`; las alertas se aplican desde `k8s/observability/torneotcg-alerts.yaml`.
- Antes de usarlo en producción, configurar TLS, dominio, políticas de red, copias de seguridad, cifrado y controles de acceso. No exponer dashboards, Prometheus o Actuator públicamente.

## Diagnóstico

```bash
aws eks update-kubeconfig --region <AWS_REGION> --name <EKS_CLUSTER_NAME>
kubectl get nodes
kubectl -n torneotcg get pods,services,pvc
kubectl -n monitoring get pods
kubectl -n torneotcg describe pod <POD>
kubectl -n torneotcg logs deployment/<MICROSERVICIO>
```

La existencia de los manifiestos y del workflow no significa que el clúster cloud esté creado ni que el despliegue se haya completado. La evidencia de despliegue real será una ejecución exitosa del job **Despliegue real en Amazon EKS** y los recursos Running/Ready en el clúster.

## Service mesh, autoscaling y CloudWatch

Después de instalar el clúster y configurar permisos IAM, el workflow instala Istio, Metrics Server y el add-on administrado de CloudWatch Observability. Los manifiestos de Istio están en `k8s/istio/`: namespace con inyección, Gateway, VirtualService, PeerAuthentication mTLS y HPA. Revisión manual:

```bash
kubectl get pods -n torneotcg
kubectl get gateway,virtualservice,peerauthentication,hpa -n torneotcg
kubectl get pods -n amazon-cloudwatch
istioctl proxy-status
istioctl analyze -n torneotcg
```

Agregar `CLOUDWATCH_AGENT_ROLE_ARN` como GitHub Secret. El rol debe confiar en `pods.eks.amazonaws.com` y tener `CloudWatchAgentServerPolicy`; el workflow asocia ese rol al service account `cloudwatch-agent` mediante EKS Pod Identity. El rol OIDC de GitHub (`AWS_ROLE_ARN`) también debe tener permisos para instalar/actualizar los add-ons de EKS, gestionar ECR y aplicar los recursos Kubernetes. Limitar esos permisos en producción.
