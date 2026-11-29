#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/.."

if [[ "$(kubectl config current-context)" != "minikube" ]]; then
    echo "Error: expected Minikube context."
    exit 1
fi

DASHBOARD="monitoring/dashboards/trackr-overview.json"

python3 -m json.tool "$DASHBOARD" >/dev/null

kubectl create configmap trackr-overview-dashboard \
    --namespace monitoring \
    --from-file="$DASHBOARD" \
    --dry-run=client -o yaml \
    | kubectl label --local -f - \
        grafana_dashboard=1 \
        --overwrite -o yaml \
    | kubectl apply -f -

echo "Trackr dashboard deployed successfully."

kubectl apply -f monitoring/alerts/trackr-alerts.yaml

echo "Trackr alerting rules deployed successfully."
