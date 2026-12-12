# Service mesh y observabilidad AWS

## Istio

La malla se instala en EKS:

```bash
istioctl install --set profile=default -y
kubectl apply -f k8s/istio/namespace-labels.yaml
kubectl rollout restart deployment -n torneotcg
kubectl apply -f k8s/istio/
kubectl get pods -n torneotcg
kubectl get gateway,virtualservice,peerauthentication,hpa -n torneotcg
```

Los recursos implementan sidecars, Istio Gateway, VirtualService y mTLS estricto. Los HPA escalan API Gateway y Torneos entre 2 y 5 réplicas según CPU; requieren Metrics Server. Para producción, reemplazar el host comodín por DNS real y habilitar TLS.

Validación: `istioctl proxy-status` y `istioctl analyze -n torneotcg`.

## AWS CloudWatch Container Insights en EKS

Se utiliza el complemento administrado `amazon-cloudwatch-observability`, que instala CloudWatch Agent y Fluent Bit. Requiere EKS Pod Identity Agent y un rol IAM asociado al service account `cloudwatch-agent` en `amazon-cloudwatch`, con `CloudWatchAgentServerPolicy`. Si se habilita Application Signals, adjuntar también `AWSXrayWriteOnlyAccess`.

```bash
aws eks create-addon --cluster-name "$EKS_CLUSTER_NAME" \
  --addon-name amazon-cloudwatch-observability \
  --pod-identity-associations "serviceAccount=cloudwatch-agent,roleArn=$CLOUDWATCH_AGENT_ROLE_ARN"
aws eks describe-addon --cluster-name "$EKS_CLUSTER_NAME" \
  --addon-name amazon-cloudwatch-observability --query 'addon.status'
kubectl get pods -n amazon-cloudwatch
```

Revisar CloudWatch → Container Insights → EKS Clusters para CPU, memoria, red, pods y logs. La ingesta genera cargos AWS; revisar precios y retención.

## Secretos y variables

- Secret `DOCKERHUB_USERNAME` y `DOCKERHUB_TOKEN` para publicar imágenes.
- Variables `AWS_REGION`, `EKS_CLUSTER_NAME`.
- Secret `AWS_ROLE_ARN` para GitHub OIDC con permisos ECR/EKS acotados.
- Secret `CLOUDWATCH_AGENT_ROLE_ARN` para Pod Identity del agente.
- Secretos de base de datos y Grafana descritos en `k8s/README.md`.

Nunca guardar credenciales, tokens ni kubeconfig en Git.
## Métricas Istio en Prometheus

`k8s/istio/telemetry.yaml` define PodMonitor para los sidecars Envoy del namespace `torneotcg` y para el Ingress Gateway en `istio-system`. El chart kube-prometheus-stack está configurado para descubrir PodMonitors; comprobar en Prometheus → Status → Targets que aparezcan `istio-sidecars` e `istio-ingressgateway` y en Grafana consultar métricas `istio_requests_total`.
