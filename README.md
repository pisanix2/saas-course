# Projeto SaaS Course

Ambiente de demonstração que sobe um cluster **kind** e aplica módulos via **Kustomize + Helm** para observar uma aplicação exemplo (HotROD) com métricas, logs e traces.

## Pré-requisitos

Instale e deixe disponíveis no `PATH`:

- Docker em execução
- [kind](https://kind.sigs.k8s.io/) (>= v0.23)
- [kubectl](https://kubernetes.io/docs/tasks/tools/)
- [kustomize](https://kubectl.docs.kubernetes.io/installation/kustomize/) (>= v5)
- [helm](https://helm.sh/docs/intro/install/) (>= v3)

> Observação: use os binários oficiais. Aliases ou funções de shell não são detectados pelo script de inicialização.

## Passo a passo rápido

1. **Criar/validar cluster**
   ```bash
   ./script/init-kind.sh
   ```
   O script verifica dependências, cria (ou reaproveita) o cluster `saas-course` e gera o arquivo `saas-course.kubeconfig`.

2. **Aplicar os módulos**
   ```bash
   kustomize build --enable-helm --helm-command "$(command -v helm)" kustomize/environments/dev \
     | kubectl apply --server-side --force-conflicts -f - --kubeconfig=saas-course.kubeconfig
   ```
   > Se aparecer algum aviso sobre CRDs ausentes, execute o comando novamente após alguns segundos.

3. **Verificar namespaces principais**
   ```bash
   kubectl get pods -n monitoring
   kubectl get pods -n observability
   kubectl get pods -n logging
   kubectl get pods -n hotrod
   ```

## Comandos úteis

- Prometheus: `kubectl port-forward svc/prometheus-stack-prometheus 9090 -n monitoring --kubeconfig=saas-course.kubeconfig`
- Grafana: `kubectl port-forward svc/prometheus-stack-grafana 3000:80 -n monitoring --kubeconfig=saas-course.kubeconfig`
- Jaeger: `kubectl port-forward svc/jaeger 16686 -n observability --kubeconfig=saas-course.kubeconfig`
- HotROD: `kubectl port-forward svc/hotrod 8080 -n hotrod --kubeconfig=saas-course.kubeconfig`

## Módulos principais

| Caminho | Descrição resumida |
| --- | --- |
| `script/init-kind.sh` | Cria o cluster kind, checa dependências e gera o kubeconfig. |
| `kustomize/environments/dev/` | Overlay que aplica labels padrão e referencia todos os módulos. |
| `kustomize/modules/monitoring/prometheus-stack/` | Chart `kube-prometheus-stack` com Prometheus + Grafana (+ datasources Loki). |
| `kustomize/modules/apps/hotrod/` | Aplicação exemplo (HotROD) com Service, PodMonitor e variáveis Jaeger/Loki configuradas. |
| `kustomize/modules/observability/jaeger/` | Jaeger all-in-one com endpoints HTTP/GRPC/OTLP, ServiceMonitor e NetworkPolicy. |
| `kustomize/modules/logging/loki/` | Loki + Promtail (via chart `grafana/loki-stack`) para centralizar logs. |
| `kustomize/modules/external-secrets/` | Instala o operador External Secrets e cria integrações de exemplo com o AWS Secrets Manager. |

> Para adicionar novos componentes, crie um diretório em `kustomize/modules/` e referencie-o no overlay desejado (ex.: `environments/dev`).

## Observabilidade

### Métricas
- **Prometheus**: `kubectl port-forward svc/prometheus-stack-prometheus 9090 -n monitoring`
- **Grafana**: `kubectl port-forward svc/prometheus-stack-grafana 3000:80 -n monitoring`  
  Credenciais padrão: `admin` / `admin` (ajuste em `kustomize/modules/monitoring/prometheus-stack/kustomization.yaml`).
- Exemplos de consultas:
  - Nós: `{__name__=~"node_.+"}`
  - HotROD: `{namespace="hotrod"}`
  - Jaeger: `{job="jaeger-all-in-one"}`
- **Alerta HotROD**: o arquivo `kustomize/modules/monitoring/prometheus-stack/hotrod-alert.yaml` cria um `PrometheusRule` chamado `HotrodDeploymentDown`. Ele dispara se a implantação `hotrod` ficar sem réplicas disponíveis por mais de 2 minutos (checado via métrica `kube_deployment_status_replicas_available`). O alerta aparece na UI do Prometheus e pode ser integrado ao Alertmanager conforme necessário.

### Logs
- **Loki**: `kubectl port-forward svc/loki-stack 3100 -n logging`
  ```bash
  curl -G -s "http://localhost:3100/loki/api/v1/query" \
    --data-urlencode 'query={namespace="hotrod"}'
  ```
- **Promtail**: DaemonSet (verifique com `kubectl get pods -n logging -l app=promtail`).
- **Grafana Explore**: selecione o datasource “Loki” e filtre por `{namespace="hotrod"}` ou `{namespace="observability"}`.

### Segredos (AWS Secrets Manager)
- O módulo `external-secrets` instala o operador [External Secrets](https://external-secrets.io/) e cria um `ClusterSecretStore` (`aws-sm`) apontando para o **AWS Secrets Manager** (`us-east-1` por padrão).
- Antes de aplicar o overlay, crie o segredo com as credenciais AWS (substitua pelos seus valores):
  ```bash
  kubectl create secret generic aws-credentials \
    -n external-secrets \
    --from-literal=access-key-id=AKIA... \
    --from-literal=secret-access-key=xxxxxxxxxxxxxxxxxxxx
  ```
- Ajuste a região no arquivo `kustomize/modules/external-secrets/aws-clustersecretstore.yaml` caso necessário.
- O arquivo `kustomize/modules/external-secrets/hotrod-externalsecret.yaml` sincroniza a chave `hotrod/demo` do Secrets Manager (propriedade `password`) para o namespace `hotrod`, criando o segredo `hotrod-demo-secret`. Exemplo de uso:
  ```bash
  aws secretsmanager create-secret \
    --name hotrod/demo \
    --secret-string '{"password":"super-safe"}'

  kubectl get secret hotrod-demo-secret -n hotrod -o yaml
  ```

### Traces
- Jaeger UI: `kubectl port-forward svc/jaeger 16686 -n observability`
- Gere tráfego no HotROD (`kubectl port-forward svc/hotrod 8080 -n hotrod`) para popular os spans. Serviços como `frontend`, `driver` e `route` devem aparecer nas buscas do Jaeger.

## Dicas finais
- Use `kubectl describe` e `kubectl logs` nos namespaces acima para checar saúde dos pods.
- Caso utilize outro nome de cluster, exporte `CLUSTER_NAME` antes de rodar o script (`CLUSTER_NAME=meu-ambiente ./script/init-kind.sh`).
- Sempre aplique mudanças via `kustomize build --enable-helm ...` para garantir consistência entre charts e overlay.
