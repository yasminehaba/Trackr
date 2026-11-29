#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/.."

if [[ "$(kubectl config current-context)" != "minikube" ]]; then
    echo "Error: expected Minikube context."
    exit 1
fi

if ! kubectl -n monitoring get secret grafana-admin >/dev/null 2>&1; then
    echo "Error: grafana-admin Secret is missing."
    exit 1
fi

helm repo add prometheus-community \
    https://prometheus-community.github.io/helm-charts

helm repo update

helm upgrade --install monitoring \
    prometheus-community/kube-prometheus-stack \
    --kube-context minikube \
    --version 94.2.2 \
    --namespace monitoring \
    -f monitoring/values-local.yaml \
    --wait \
    --timeout 10m

kubectl get pods -n monitoring

echo "Monitoring deployment completed."
