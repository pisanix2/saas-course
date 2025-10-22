# Kustomize layout

This repository keeps all Kubernetes manifests under `kustomize/` so that modules can be added without reshaping the tree. The current state installs the `kube-prometheus-stack` Helm chart on top of the `monitoring` namespace.

## Structure

- `base/` – shared cluster primitives (`namespaces/` today, more later).
- `modules/` – feature-oriented packages. Each module exposes a `kustomization.yaml` and optional Helm values; add new modules alongside `monitoring/prometheus-stack`.
- `environments/` – overlays that compose the base and selected modules. Start new environments by copying `environments/dev`.

## Usage

1. Ensure the cluster is available (`./script/init-kind.sh`).
2. Run `kustomize build kustomize/environments/dev | kubectl apply -f -` to install the Prometheus stack.
3. Adjust `values.yaml` under `modules/monitoring/prometheus-stack/` for chart customisations.

Add new modules under `modules/` and list them inside the relevant overlay in `environments/`.
