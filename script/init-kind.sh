#!/usr/bin/env bash

set -euo pipefail

ensure_binary() {
  local name="$1"
  local download_url="$2"
  local override="${3:-}"

  if [[ -n "$override" ]]; then
    if [[ ! -x "$override" ]]; then
      echo "Erro: caminho customizado para ${name} ('${override}') não é executável." >&2
      exit 1
    fi
    echo "$override"
    return
  fi

  if ! command -v "$name" >/dev/null 2>&1; then
    echo "Erro: ${name} não está instalado ou não está no PATH." >&2
    echo "Instale o ${name}: ${download_url}" >&2
    exit 1
  fi

  # command -v pode apontar para aliases ou funções; garantindo binário real
  local path
  path="$(type -P "$name" 2>/dev/null || true)"
  if [[ -z "$path" || ! -x "$path" ]]; then
    echo "Erro: ${name} encontrado, mas não é um binário executável acessível (obtido: '${path:-desconhecido}')." >&2
    echo "Garanta que o ${name} esteja instalado como binário e disponível no PATH." >&2
    exit 1
  fi

  echo "$path"
}

CLUSTER_NAME="${CLUSTER_NAME:-saas-course}"
KUBECONFIG_FILE="${KUBECONFIG_FILE:-"$(pwd)/${CLUSTER_NAME}.kubeconfig"}"

KIND_BIN="$(ensure_binary kind https://kind.sigs.k8s.io/docs/user/quick-start/#installation "${KIND_COMMAND:-}")"
KUBECTL_BIN="$(ensure_binary kubectl https://kubernetes.io/docs/tasks/tools/ "${KUBECTL_COMMAND:-}")"

if "$KIND_BIN" get clusters 2>/dev/null | grep -Fxq "$CLUSTER_NAME"; then
  echo "Cluster '${CLUSTER_NAME}' já existe. Pulando criação."
else
  echo "Criando cluster '${CLUSTER_NAME}'..."
  "$KIND_BIN" create cluster --name "$CLUSTER_NAME"
fi

echo "Gerando kubeconfig em '${KUBECONFIG_FILE}'..."
"$KIND_BIN" get kubeconfig --name "$CLUSTER_NAME" > "$KUBECONFIG_FILE"

echo "Cluster '${CLUSTER_NAME}' pronto. Para interagir com kubectl, execute 'export KUBECONFIG=${KUBECONFIG_FILE}'."
