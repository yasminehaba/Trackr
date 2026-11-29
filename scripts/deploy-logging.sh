#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/.."

if [[ "$(kubectl config current-context)" != "minikube" ]]; then
    echo "Error: expected Minikube context."
    exit 1
fi

helm repo add grafana \
    https://grafana.github.io/helm-charts

helm repo update

echo "Deploying Loki..."

helm upgrade --install loki grafana/loki \
    --version 7.7.0 \
    --namespace monitoring \
    --create-namespace \
    -f monitoring/loki/values-local.yaml \
    --wait --atomic --timeout 10m

echo "Deploying Grafana Alloy..."

helm upgrade --install alloy grafana/alloy \
    --version 1.16.0 \
    --namespace monitoring \
    -f monitoring/alloy/values-local.yaml \
    --wait --atomic --timeout 5m

echo "Provisioning Loki datasource..."

kubectl apply -f monitoring/loki/datasource.yaml

kubectl get pods -n monitoring

echo "Logging stack deployed successfully."
